require "json"

module Garnet::Localization
  # JSON (`locales/<tag>.json`) and GNU gettext `.po` catalog import/export.
  module CatalogIO
    # Parses a JSON catalog (flat or arbitrarily nested objects flattened with `.`).
    def self.parse_json(content : String) : Hash(String, String)
      root = JSON.parse(content).as_h? || raise ArgumentError.new("Locale JSON must be an object")
      result = {} of String => String
      flatten_json(root, "", result)
      result
    end

    # Parses a GNU gettext `.po` file into `{msgid => msgstr}` entries.
    # Skips the empty header `msgid ""` and falls back to `msgid` when `msgstr` is empty.
    def self.parse_po(content : String) : Hash(String, String)
      result = {} of String => String
      msgid = nil.as(IO::Memory?)
      msgstr = nil.as(IO::Memory?)
      target = nil.as(IO::Memory?)

      flush = -> do
        if id_buf = msgid
          key = id_buf.to_s
          val = msgstr.try(&.to_s) || ""
          result[key] = val.empty? ? key : val unless key.empty?
        end
        msgid = nil
        msgstr = nil
        target = nil
      end

      content.each_line do |raw|
        line = raw.strip
        next if line.empty? || line.starts_with?('#')
        if line.starts_with?("msgid ")
          flush.call
          buf = IO::Memory.new
          msgid = buf
          target = buf
          append_po_quoted(line[6..].strip, buf)
        elsif line.starts_with?("msgstr ")
          buf = IO::Memory.new
          msgstr = buf
          target = buf
          append_po_quoted(line[7..].strip, buf)
        elsif line.starts_with?('"') && (buf = target)
          append_po_quoted(line, buf)
        end
      end
      flush.call
      result
    end

    # Serializes `{key => value}` entries as a GNU gettext `.po` catalog.
    def self.to_po(entries : Hash(String, String), locale : String = "en") : String
      io = IO::Memory.new
      io << %(msgid ""\nmsgstr ""\n"Language: #{locale}\\n"\n"Content-Type: text/plain; charset=UTF-8\\n"\n\n)
      entries.keys.sort!.each do |key|
        io << "msgid " << escape_po(key) << '\n'
        io << "msgstr " << escape_po(entries[key]) << "\n\n"
      end
      io.to_s
    end

    private def self.flatten_json(obj : Hash(String, JSON::Any), prefix : String,
                                  out_map : Hash(String, String)) : Nil
      obj.each do |key, value|
        full = prefix.empty? ? key : "#{prefix}.#{key}"
        if nested = value.as_h?
          flatten_json(nested, full, out_map)
        elsif str = value.as_s?
          out_map[full] = str
        else
          raise ArgumentError.new("Locale value for '#{full}' must be a string or object")
        end
      end
    end

    private def self.append_po_quoted(token : String, io : IO::Memory) : Nil
      return unless token.size >= 2 && token.starts_with?('"') && token.ends_with?('"')
      inner = token[1...-1]
      idx = 0
      while idx < inner.bytesize
        byte = inner.byte_at(idx)
        if byte == '\\'.ord && idx + 1 < inner.bytesize
          nxt = inner.byte_at(idx + 1).unsafe_chr
          io << unescape_char(nxt)
          idx += 2
        else
          io.write_byte(byte)
          idx += 1
        end
      end
    end

    private def self.unescape_char(ch : Char) : Char
      case ch
      when 'n'  then '\n'
      when 'r'  then '\r'
      when 't'  then '\t'
      when '"'  then '"'
      when '\\' then '\\'
      else           ch
      end
    end

    private def self.escape_po(text : String) : String
      escaped = text.gsub("\\", "\\\\").gsub("\"", "\\\"").gsub("\n", "\\n").gsub("\t", "\\t")
      %("#{escaped}")
    end
  end
end
