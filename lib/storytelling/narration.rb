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
    attr_reader :subjects, :value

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

    private

    # A last paragraph after the stories, or nil for none.
    def summary = nil

    def nothing_told = "Nothing was told."
  end
end
