require "test_helper"

module Harbor
  class Boat
    def call = :sailed
  end
end

module Pier
  class Raft
    def call = :floated
  end
end

# A texts file with a narration: section gives the top-level namespace a
# narrate method, with no narration on: line.
Storytelling.tell(Harbor::Boat) do
  texts "fixtures/narration_default.en.yml"
  story_for :call
end

Storytelling.tell(Pier::Raft) { story_for :call }

class NarrationDefaultTest < Minitest::Test
  def test_a_narration_section_defines_narrate_on_the_top_module
    narration = Harbor.narrate { Harbor::Boat.new.call }

    assert_equal 1, narration.stories.size
    assert_match(/\nBoats: 1\.\z/, narration.to_s)
  end

  def test_without_the_section_nothing_is_defined
    refute_respond_to Pier, :narrate
  end
end
