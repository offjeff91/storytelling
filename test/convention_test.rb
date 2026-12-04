require "test_helper"

# convention_test.en.yml, next to this file, holds the texts: tell finds
# it by the script's own file name, with no texts call.
class ConventionTest < Minitest::Test
  Outcome = Data.define(:status, :note)

  class Job
    def call = Outcome.new(status: :slow, note: "x" * 300)
  end

  Storytelling.tell(Job) do
    story :call
    outcome by: :status
  end

  def test_the_texts_file_named_like_the_script_is_read_and_filled
    job = Job.new
    job.call

    assert_match(/\ATold: Slow \(\d+ ms\): x{200}\.\.\.\n/, job.chronicle.story)
  end
end
