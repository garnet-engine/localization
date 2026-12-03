module Garnet::Localization
  # Pseudo-localization helper that replaces ASCII characters with accented
  # Latin equivalents, preserves `{placeholders}` and `<markup>` tags, pads
  # length by ~30% to expose UI clipping, and wraps output in `[!! ... !!]`.
  module Pseudo
    ACCENTS = {
      'a' => 'á', 'b' => 'ƀ', 'c' => 'ç', 'd' => 'đ', 'e' => 'é', 'f' => 'ƒ',
      'g' => 'ğ', 'h' => 'ĥ', 'i' => 'î', 'j' => 'ĵ', 'k' => 'ķ', 'l' => 'ľ',
      'm' => 'ɱ', 'n' => 'ñ', 'o' => 'ô', 'p' => 'þ', 'q' => 'ǫ', 'r' => 'ŕ',
      's' => 'š', 't' => 'ţ', 'u' => 'û', 'v' => 'ṽ', 'w' => 'ŵ', 'x' => 'ẋ',
      'y' => 'ý', 'z' => 'ž',
      'A' => 'Á', 'B' => 'Ɓ', 'C' => 'Ç', 'D' => 'Đ', 'E' => 'É', 'F' => 'Ƒ',
      'G' => 'Ğ', 'H' => 'Ĥ', 'I' => 'Î', 'J' => 'Ĵ', 'K' => 'Ķ', 'L' => 'Ľ',
      'M' => 'Ṁ', 'N' => 'Ñ', 'O' => 'Ô', 'P' => 'Þ', 'Q' => 'Ǫ', 'R' => 'Ŕ',
      'S' => 'Š', 'T' => 'Ţ', 'U' => 'Û', 'V' => 'Ṽ', 'W' => 'Ŵ', 'X' => 'Ẋ',
      'Y' => 'Ý', 'Z' => 'Ž',
    }

    def self.transform(text : String) : String
      io = IO::Memory.new
      io << "[!! "
      transform_body(text, io)
      pad_len = {(text.size * 0.3).ceil.to_i, 1}.max
      io << ' ' << ("~" * pad_len) << " !!]"
      io.to_s
    end

    private def self.transform_body(text : String, io : IO::Memory) : Nil
      brace_depth = 0
      in_tag = false
      text.each_char do |char|
        brace_depth, in_tag, passthrough = track_delimiters(char, brace_depth, in_tag)
        io << (passthrough ? char : (ACCENTS[char]? || char))
      end
    end

    private def self.track_delimiters(char : Char, brace_depth : Int32, in_tag : Bool) : Tuple(Int32, Bool, Bool)
      return {brace_depth + 1, in_tag, true} if char == '{'
      return {brace_depth - 1, in_tag, true} if char == '}' && brace_depth > 0
      return {brace_depth, true, true} if char == '<' && brace_depth == 0
      return {brace_depth, false, true} if char == '>' && in_tag
      {brace_depth, in_tag, brace_depth > 0 || in_tag}
    end
  end

  def self.pseudo(text : String) : String
    Pseudo.transform(text)
  end
end
