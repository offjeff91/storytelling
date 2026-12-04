require "test_helper"

# convention_test.en.yml, next to this file, holds the texts: tell finds
# it by the script's own file name, with no texts call.
class ConventionTest < Minitest::Test
  Outcome = Data.define(:status, :note)
  Box = Data.define(:label)
  Packed = Data.define(:kind, :boxes)

  class Job
    def call
      pack(2)
      pack(0)
      Outcome.new(status: :slow, note: "x" * 300)
    end

    def pack(count) = Packed.new(kind: count.zero? ? :empty : :full, boxes: Array.new(count) { |i| Box.new(label: "B#{i}") })
  end

  Storytelling.tell(Job) do
    record "ConventionTest::Packing" do
      def grams = 1234

      def lost = nil

      def boxes = total(:boxes)
    end
    story :call
    step :pack, by: :kind
    outcome by: :status
    total :boxes, from: :pack, by: ->(packed) { packed.boxes.size }
    narration on: ConventionTest
  end

  def test_step_lines_come_from_the_file_by_a_member_with_dotted_values
    job = Job.new
    job.call
    lines = job.chronicle.story.lines(chomp: true)

    assert_match(/\A1\. Packed B0, B1 \(\d+ ms\), given 2\.\z/, lines[3])
    assert_equal "2. Nothing to pack.", lines[4]
  end

  def test_the_texts_file_named_like_the_script_is_read_and_filled
    job = Job.new
    job.call

    assert_match(/\ASlow \(\d+ ms\): x{200}\.\.\. /, job.chronicle.story)
  end

  def test_header_lines_come_from_the_file_with_counts_and_optional_parts
    job = Job.new
    job.call
    header = job.chronicle.story.lines(chomp: true).first(2)

    assert_match(/\ASlow \(\d+ ms\): x+\.\.\. after 2 packs, 1,234 grams\z/, header[0])
    assert_equal "Nothing lost.", header[1]
  end

  def test_the_narration_texts_come_from_the_file
    narration = ConventionTest.narrate { 2.times { Job.new.call } }

    assert_match(/\AIn all: jobs: 2, \d+ ms, boxes: 4\.\z/, narration.to_s.lines.last)
    assert_equal "No jobs.", ConventionTest.narrate {}.to_s
  end
end
