require "./garnet-localization/icu"
require "./garnet-localization/format"
require "./garnet-localization/pseudo"
require "./garnet-localization/catalog_io"

# Base class for every error raised by Garnet shards.
#
# Each shard raises its own `Error` subclass (for example
# `Garnet::Physics::Error`), so `rescue Garnet::Error` catches any engine
# failure. `ArgumentError` stays reserved for invalid arguments. Shards that
# do not depend on one another each reopen this class with this same
# declaration, so whichever loads first defines it.
class Garnet::Error < Exception
end

module Garnet::Localization
  # Base class for errors specific to `garnet-localization`.
  #
  # Lookups follow Crystal's conventions: a missing message or named argument
  # raises `KeyError` and an invalid catalog raises `ArgumentError`.
  class Error < Garnet::Error
  end

  # Immutable translation catalogs with locale fallback, ICU MessageFormat
  # (`plural`, `select`), JSON / `.po` loading, and pseudo-localization.
  class Messages
    PSEUDO_LOCALE = "pseudo"

    @catalogs = {} of String => Hash(String, String)
    @fallback : String
    property? pseudo : Bool

    def initialize(fallback : String, catalogs : Hash(String, Hash(String, String)),
                   *, @pseudo : Bool = false)
      @fallback = normalize(fallback)
      catalogs.each do |locale, values|
        key = normalize(locale)
        raise ArgumentError.new("Duplicate locale #{locale}") if @catalogs.has_key?(key)
        @catalogs[key] = values.dup
      end
      raise ArgumentError.new("Missing fallback catalog #{@fallback}") unless @catalogs.has_key?(@fallback)
    end

    # Loads `locales/<tag>.json` and/or `locales/<tag>.po` files from *directory*.
    def self.from_directory(fallback : String, directory : String | Path) : self
      catalogs = {} of String => Hash(String, String)
      Dir.each_child(directory) do |entry|
        full = File.join(directory.to_s, entry)
        next unless File.file?(full)
        if entry.ends_with?(".json")
          tag = entry.rchop(".json")
          catalogs[tag] = CatalogIO.parse_json(File.read(full))
        elsif entry.ends_with?(".po")
          tag = entry.rchop(".po")
          catalogs[tag] = CatalogIO.parse_po(File.read(full))
        end
      end
      new(fallback, catalogs)
    end

    # Loads catalogs from a map of `{locale_tag => source}` where each source
    # responds to `#open(&block)` (such as `Garnet::Content::Source`).
    def self.from_sources(fallback : String, sources : Hash(String, T)) : self forall T
      catalogs = {} of String => Hash(String, String)
      sources.each do |tag, source|
        text = source.open(&.gets_to_end)
        trimmed = text.lstrip
        catalogs[tag] = trimmed.starts_with?('{') ? CatalogIO.parse_json(text) : CatalogIO.parse_po(text)
      end
      new(fallback, catalogs)
    end

    def locales : Array(String)
      @catalogs.keys.sort!
    end

    def entries(locale : String) : Hash(String, String)
      (@catalogs[normalize(locale)]? || raise KeyError.new("Unknown locale #{locale}")).dup
    end

    def format(locale : String, key : String, arguments : Hash(String, String) = {} of String => String) : String
      norm = normalize(locale)
      use_pseudo = @pseudo || norm == PSEUDO_LOCALE
      effective = use_pseudo ? @fallback : norm
      pattern = lookup(effective, key) || lookup(@fallback, key) || raise KeyError.new("Missing message #{key}")
      rendered = ICU.format(pattern, effective, arguments)
      use_pseudo ? Pseudo.transform(rendered) : rendered
    end

    private def lookup(locale : String, key : String) : String?
      loop do
        if value = @catalogs[locale]?.try(&.[key]?)
          return value
        end
        separator = locale.rindex('-') || return
        locale = locale.byte_slice(0, separator)
      end
    end

    private def normalize(locale : String) : String
      normalized = locale.downcase.gsub('_', '-')
      unless normalized.matches?(/\A[a-z0-9]+(?:-[a-z0-9]+)*\z/)
        raise ArgumentError.new("Invalid locale #{locale}")
      end
      normalized
    end
  end
end
