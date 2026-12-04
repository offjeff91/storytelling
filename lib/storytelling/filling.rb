require "json"

module Storytelling
  # Fills a text from a texts file, like a Rails locale, with values:
  #
  #   fill("Took %{took}[, cost $%{cost}].", {took: "2 s", cost: nil})
  #   # => "Took 2 s."
  #
  # Included where texts are told: Script::Telling and a script's Narration.
  module Filling
    include Format

    # Puts values into the %{name} parts of text. A dotted name reads
    # further in: through arrays, hashes, any object's methods, and a
    # lambda, which is called with the name. An array is shown joined by
    # commas, a hash as JSON, an integer with commas, a float rounded to six
    # places, and a string cut to MAX_TEXT characters. A part in [brackets]
    # is left out when any value in it is nil, zero or empty.
    def fill(text, values)
      text.gsub(/\[([^\[\]]*)\]/) { |part| blank_in?(part, values) ? "" : part[1..-2] }
        .gsub(/%\{([\w.]+)\}/) { shown(look_up(Regexp.last_match(1), values, text)) }
    end

    private

    def look_up(path, values, text)
      first, *rest = path.split(".")
      found = values.fetch(first.to_sym) { raise KeyError, "no value for %{#{first}} in #{text.inspect}" }
      rest.reduce(found) { |item, name| item.nil? ? nil : dig(item, name) }
    end

    def blank_in?(part, values)
      part.scan(/%\{([\w.]+)\}/).flatten.any? do |path|
        found = look_up(path, values, part)
        found.nil? || found == 0 || (found.respond_to?(:empty?) && found.empty?)
      end
    end

    def dig(item, name)
      case item
      when Array then item.map { |each| dig(each, name) }
      when Hash then item[name.to_sym]
      when Proc then item.call(name.to_sym)
      else item.public_send(name)
      end
    end

    def shown(item)
      case item
      when Array then item.map { |each| shown(each) }.join(", ")
      when Hash then JSON.generate(item)
      when Integer then number(item)
      when Float then item.round(6).to_s
      when String then cut(item)
      else item.to_s
      end
    end
  end
end
