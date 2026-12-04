module Storytelling
  # How numbers, times and texts read in a story. Include it to call these
  # as private methods, or call them on the module: Format.seconds(0.5).
  module Format
    MAX_TEXT = 200

    module_function

    # Text in double quotes, cut to MAX_TEXT characters.
    def quote(text)
      %("#{cut(text)}")
    end

    def cut(text, max = MAX_TEXT)
      (text.length > max) ? "#{text[0, max]}..." : text
    end

    # Milliseconds under a second, seconds with one decimal from there.
    def seconds(value)
      (value < 1) ? "#{(value * 1000).round} ms" : format("%.1f s", value)
    end

    # An integer with commas: 1335 reads 1,335.
    def number(value)
      value.to_s.reverse.scan(/\d{1,3}/).join(",").reverse
    end

    def plural(count, word)
      "#{count} #{word}#{"s" unless count == 1}"
    end

    # Items as a sentence would list them: "rent, groceries and pets".
    def list(items, last: "and")
      items = items.map(&:to_s)
      return items.first.to_s if items.size < 2
      "#{items[0..-2].join(", ")} #{last} #{items.last}"
    end

    # The word with "a" or "an", by its first sound as spelled: a step, an
    # error, an hour, a user. A guess from letters, right for most words.
    def article(word)
      an = word.match?(/\A(?:[aeio]|u(?!s|n[io]|r[aeiou])|h(?:our|onest|onor))/i)
      "#{an ? "an" : "a"} #{word}"
    end

    # 1st, 2nd, 3rd, 4th, 11th, 12th, 13th, 21st.
    def ordinal(number)
      suffix = (11..13).cover?(number % 100) ? "th" : {1 => "st", 2 => "nd", 3 => "rd"}.fetch(number % 10, "th")
      "#{number}#{suffix}"
    end

    # How long ago time was, in the largest whole unit: "just now",
    # "3 minutes ago", "yesterday", "2 weeks ago".
    def ago(time, now: Time.now)
      elapsed = now - time
      return "just now" if elapsed < 60
      return "yesterday" if elapsed.between?(86_400, 172_799)
      unit, size = [["week", 604_800], ["day", 86_400], ["hour", 3600], ["minute", 60]].find { |_, length| elapsed >= length }
      "#{plural((elapsed / size).floor, unit)} ago"
    end
  end
end
