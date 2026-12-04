module Storytelling
  # Everything told inside a block, and the block's value:
  #
  #   narration = Storytelling.narrate { Checkout.new(order).call }
  #   puts narration     # the story of each subject published in the block
  #   narration.value    # what the block returned
  #
  # only: keeps the subjects of one class. A subclass can add a closing
  # line (summary) and say what it reads when nothing was told
  # (nothing_told); narrate on the subclass returns one of its own.
  class Narration
    include Format

    attr_reader :subjects, :value

    # Takes the summary and the nothing-told text from a texts file's
    # narration: section. The summary can use %{count}, %{took} (all the
    # durations) and %{total.<name>}, the sum of that value over the
    # subjects (see total).
    def self.told_with(texts)
      include Filling

      define_method(:summary) do
        fill(texts["summary"], {count: subjects.size, took: seconds(duration), total: ->(name) { total(name) }}) if texts["summary"]
      end
      define_method(:nothing_told) { texts["nothing"] || super() }
      private :summary, :nothing_told
    end

    def self.narrate(only: nil)
      value = nil
      heard = Storytelling.listen { value = yield }
      new(only ? heard.grep(only) : heard, value:)
    end

    def initialize(subjects, value: nil)
      @subjects = subjects
      @value = value
    end

    def to_s
      return nothing_told if subjects.empty?
      [*subjects.map(&:story), summary].compact.join("\n\n")
    end

    # Each subject's story, as text (Told).
    def stories = subjects.map { |subject| Told.new(subject) }

    # Seconds of every subject that knows its duration.
    def duration
      subjects.sum { |subject| subject.respond_to?(:duration) ? subject.duration.to_f : 0 }
    end

    # The sum of one value over the subjects, with +, skipping nils: usage
    # objects add up as well as numbers. nil when no subject has one.
    def total(name)
      subjects.filter_map { |subject| subject.public_send(name) }.reduce { |sum, value| Storytelling.add(sum, value) }
    end

    private

    # A last paragraph after the stories: by default, how many and how long.
    # A subclass adds its own totals, or returns nil for none.
    def summary
      "In total: #{subjects.size} stories, #{seconds(duration)}." if subjects.size > 1
    end

    def nothing_told = "Nothing was told."
  end
end
