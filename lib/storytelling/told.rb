module Storytelling
  # A told story: the text, as a String, of one chronicle. told is the
  # chronicle behind it, for what the text does not say.
  #
  #   puts checkout.story
  #   checkout.story.told.amount
  class Told < String
    attr_reader :told

    def initialize(told)
      super(told.story)
      @told = told
    end
  end
end
