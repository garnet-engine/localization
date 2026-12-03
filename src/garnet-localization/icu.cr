module Garnet::Localization
  # CLDR cardinal plural category resolver across major language families.
  module PluralRules
    def self.category(locale : String, count : Float64) : String
      lang = locale.downcase.split(/[-_]/).first
      n = count.abs
      i = n.to_i64
      is_int = (n - i.to_f64).abs < 1e-9
      case lang
      when "ja", "zh", "ko", "vi", "th" then "other"
      when "fr", "pt"                   then french_rule(i)
      when "ru", "uk", "sr", "hr"       then slavic_rule(i, is_int)
      when "pl"                         then polish_rule(i, is_int)
      when "ar"                         then arabic_rule(n, i, is_int)
      else                                   germanic_rule(i, is_int)
      end
    end

    private def self.germanic_rule(i : Int64, is_int : Bool) : String
      is_int && i == 1 ? "one" : "other"
    end

    private def self.french_rule(i : Int64) : String
      (i == 0 || i == 1) ? "one" : "other"
    end

    private def self.slavic_rule(i : Int64, is_int : Bool) : String
      return "other" unless is_int
      mod10 = i % 10
      mod100 = i % 100
      return "one" if mod10 == 1 && mod100 != 11
      return "few" if (2..4).includes?(mod10) && !(12..14).includes?(mod100)
      "many"
    end

    private def self.polish_rule(i : Int64, is_int : Bool) : String
      return "other" unless is_int
      return "one" if i == 1
      mod10 = i % 10
      mod100 = i % 100
      return "few" if (2..4).includes?(mod10) && !(12..14).includes?(mod100)
      "many"
    end

    private def self.arabic_rule(n : Float64, i : Int64, is_int : Bool) : String
      return "other" unless is_int
      return "zero" if i == 0
      return "one" if i == 1
      return "two" if i == 2
      mod100 = i % 100
      return "few" if (3..10).includes?(mod100)
      return "many" if (11..99).includes?(mod100)
      "other"
    end
  end

  # ICU MessageFormat subset evaluator supporting simple `{arg}`,
  # `{count, plural, =0 {none} one {# item} other {# items}}`, and
  # `{role, select, admin {Admin} other {User}}` including nested blocks.
  module ICU
    def self.format(pattern : String, locale : String,
                    arguments : Hash(String, String) = {} of String => String,
                    plural_value : String? = nil) : String
      io = IO::Memory.new
      idx = 0
      while idx < pattern.bytesize
        byte = pattern.byte_at(idx)
        if byte == '#'.ord && plural_value
          io << plural_value
          idx += 1
        elsif byte == '{'.ord
          close = find_matching_brace(pattern, idx)
          expr = pattern.byte_slice(idx + 1, close - idx - 1)
          io << evaluate_expr(expr, locale, arguments)
          idx = close + 1
        else
          io.write_byte(byte)
          idx += 1
        end
      end
      io.to_s
    end

    private def self.evaluate_expr(expr : String, locale : String,
                                   arguments : Hash(String, String)) : String
      parts = split_top_level(expr, ',', limit: 3)
      name = parts[0].strip
      raw_value = arguments[name]
      return raw_value if parts.size == 1
      kind = parts[1].strip
      body = parts[2]? || raise ArgumentError.new("Missing ICU format body for #{name}")
      case kind
      when "plural" then evaluate_plural(raw_value, body, locale, arguments)
      when "select" then evaluate_select(raw_value, body, locale, arguments)
      else               raise ArgumentError.new("Unsupported ICU format kind '#{kind}'")
      end
    end

    private def self.evaluate_plural(raw_value : String, body : String, locale : String,
                                     arguments : Hash(String, String)) : String
      num = raw_value.to_f64? || raise ArgumentError.new("Plural argument must be numeric, got '#{raw_value}'")
      options = parse_options(body)
      exact_key = (num - num.to_i64.to_f64).abs < 1e-9 ? "=#{num.to_i64}" : "=#{num}"
      chosen = options[exact_key]? ||
               options[PluralRules.category(locale, num)]? ||
               options["other"]? ||
               raise ArgumentError.new("ICU plural missing 'other' branch")
      format(chosen, locale, arguments, plural_value: raw_value)
    end

    private def self.evaluate_select(raw_value : String, body : String, locale : String,
                                     arguments : Hash(String, String)) : String
      options = parse_options(body)
      chosen = options[raw_value]? ||
               options["other"]? ||
               raise ArgumentError.new("ICU select missing 'other' branch")
      format(chosen, locale, arguments)
    end

    private def self.parse_options(body : String) : Hash(String, String)
      options = {} of String => String
      idx = 0
      while idx < body.bytesize
        idx = skip_spaces(body, idx)
        break if idx >= body.bytesize
        brace = body.byte_index('{'.ord, idx) || raise ArgumentError.new("Expected '{' in ICU options")
        key = body.byte_slice(idx, brace - idx).strip
        close = find_matching_brace(body, brace)
        options[key] = body.byte_slice(brace + 1, close - brace - 1)
        idx = close + 1
      end
      options
    end

    private def self.skip_spaces(str : String, idx : Int32) : Int32
      while idx < str.bytesize && str.byte_at(idx).unsafe_chr.whitespace?
        idx += 1
      end
      idx
    end

    private def self.split_top_level(str : String, sep : Char, limit : Int32) : Array(String)
      parts = [] of String
      depth = 0
      start = 0
      str.each_byte.with_index do |byte, idx|
        if byte == '{'.ord
          depth += 1
        elsif byte == '}'.ord
          depth -= 1
        elsif byte == sep.ord && depth == 0 && parts.size < limit - 1
          parts << str.byte_slice(start, idx - start)
          start = idx + 1
        end
      end
      parts << str.byte_slice(start, str.bytesize - start)
      parts
    end

    private def self.find_matching_brace(str : String, open_idx : Int32) : Int32
      depth = 0
      idx = open_idx
      while idx < str.bytesize
        byte = str.byte_at(idx)
        if byte == '{'.ord
          depth += 1
        elsif byte == '}'.ord
          depth -= 1
          return idx if depth == 0
        end
        idx += 1
      end
      raise ArgumentError.new("Unmatched '{' in ICU message pattern")
    end
  end
end
