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

  # Immutable translation catalogs. Callers own the active locale and its signal.
  class Messages
    @catalogs = {} of String => Hash(String, String)
    @fallback : String

    def initialize(fallback : String, catalogs : Hash(String, Hash(String, String)))
      @fallback = normalize(fallback)
      catalogs.each do |locale, values|
        key = normalize(locale)
        raise ArgumentError.new("Duplicate locale #{locale}") if @catalogs.has_key?(key)
        @catalogs[key] = values.dup
      end
      raise ArgumentError.new("Missing fallback catalog #{@fallback}") unless @catalogs.has_key?(@fallback)
    end

    def format(locale : String, key : String, arguments : Hash(String, String) = {} of String => String) : String
      value = lookup(normalize(locale), key) || lookup(@fallback, key) || raise KeyError.new("Missing message #{key}")
      value.gsub(/\{([a-zA-Z_][a-zA-Z_0-9]*)\}/) { |_, match| arguments[match[1]] }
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
