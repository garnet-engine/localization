module Garnet::Localization
  # Locale-aware number and date formatters.
  module Format
    MONTHS_EN = %w[January February March April May June July August September October November December]
    MONTHS_FR = %w[janvier février mars avril mai juin juillet août septembre octobre novembre décembre]
    MONTHS_DE = %w[Januar Februar März April Mai Juni Juli August September Oktober November Dezember]

    # Formats *value* using locale-appropriate grouping and decimal separators.
    def self.number(value : Int32 | Int64 | Float32 | Float64, locale : String = "en",
                    decimals : Int32? = nil) : String
      group_sep, dec_sep = separators(locale)
      neg = value < 0
      abs_val = value.to_f64.abs
      formatted = decimals ? sprintf("%.#{decimals}f", abs_val) : format_unfixed(value, abs_val)
      int_part, frac_part = split_decimal(formatted)
      grouped = insert_grouping(int_part, group_sep)
      sign = neg ? "-" : ""
      frac_part ? "#{sign}#{grouped}#{dec_sep}#{frac_part}" : "#{sign}#{grouped}"
    end

    # Formats *time* according to *locale* and *style* (`:short`, `:medium`, `:long`).
    def self.date(time : Time, locale : String = "en", style : Symbol = :medium) : String
      norm = locale.downcase.gsub('_', '-')
      lang = norm.split('-').first
      case style
      when :short  then format_short_date(time, norm, lang)
      when :long   then format_long_date(time, lang)
      when :medium then format_medium_date(time, lang)
      else              raise ArgumentError.new("Unknown date style #{style}")
      end
    end

    private def self.separators(locale : String) : Tuple(String, String)
      lang = locale.downcase.split(/[-_]/).first
      case lang
      when "fr", "ru", "uk", "pl", "sv", "fi" then {" ", ","}
      when "de", "es", "it", "pt", "nl", "tr" then {".", ","}
      else                                         {",", "."}
      end
    end

    private def self.format_unfixed(original : Int32 | Int64 | Float32 | Float64, abs_val : Float64) : String
      original.is_a?(Int) ? original.abs.to_s : abs_val.to_s
    end

    private def self.split_decimal(text : String) : Tuple(String, String?)
      if dot = text.index('.')
        {text[0, dot], text[(dot + 1)..]}
      else
        {text, nil}
      end
    end

    private def self.insert_grouping(digits : String, sep : String) : String
      return digits if digits.size <= 3
      out = IO::Memory.new
      rem = digits.size % 3
      out << digits[0, rem] if rem > 0
      idx = rem
      while idx < digits.size
        out << sep if idx > 0
        out << digits[idx, 3]
        idx += 3
      end
      out.to_s
    end

    private def self.format_short_date(time : Time, norm : String, lang : String) : String
      y, m, d = time.year, time.month, time.day
      if norm == "en-us" || norm == "en"
        sprintf("%02d/%02d/%04d", m, d, y)
      elsif lang == "ja" || lang == "zh" || lang == "ko"
        sprintf("%04d/%02d/%02d", y, m, d)
      elsif lang == "de" || lang == "ru"
        sprintf("%02d.%02d.%04d", d, m, y)
      else
        sprintf("%02d/%02d/%04d", d, m, y)
      end
    end

    private def self.format_medium_date(time : Time, lang : String) : String
      y, m, d = time.year, time.month, time.day
      case lang
      when "fr" then "#{d} #{MONTHS_FR[m - 1][0, 3]}. #{y}"
      when "de" then "#{d}. #{MONTHS_DE[m - 1][0, 3]}. #{y}"
      when "ja" then "#{y}年#{m}月#{d}日"
      else           "#{MONTHS_EN[m - 1][0, 3]} #{d}, #{y}"
      end
    end

    private def self.format_long_date(time : Time, lang : String) : String
      y, m, d = time.year, time.month, time.day
      case lang
      when "fr" then "#{d} #{MONTHS_FR[m - 1]} #{y}"
      when "de" then "#{d}. #{MONTHS_DE[m - 1]} #{y}"
      when "ja" then "#{y}年#{m}月#{d}日"
      else           "#{MONTHS_EN[m - 1]} #{d}, #{y}"
      end
    end
  end
end
