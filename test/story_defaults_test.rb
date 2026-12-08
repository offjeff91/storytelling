require "test_helper"

# What story :call finds by itself: the reader, the clock and the fields.
class StoryDefaultsTest < Minitest::Test
  class Ferry
    def initialize(cars) = @cars = cars

    def call = :crossed

    private

    def clock = -> { Time.at(0) }
  end

  Storytelling.tell Ferry do
    record "StoryDefaultsTest::FerryTrip" do
      fields cars: -> { @cars.size }, captain: "Ana"
    end
    story :call
  end

  def test_the_reader_is_named_like_the_record
    ferry = Ferry.new(%w[a b])
    ferry.call

    assert_instance_of FerryTrip, ferry.ferry_trip
  end

  def test_the_clock_method_of_the_class_is_the_clock
    ferry = Ferry.new([])
    ferry.call

    assert_equal Time.at(0), ferry.ferry_trip.started_at
  end

  def test_fields_with_a_lambda_are_read_inside_the_object
    ferry = Ferry.new(%w[a b])
    ferry.call

    assert_equal [2, "Ana"], [ferry.ferry_trip.cars, ferry.ferry_trip.captain]
  end
end

class SayTest < Minitest::Test
  Reply = Data.define(:mood)
  Done = Data.define(:status)

  class Chat
    def call
      greet
      Done.new(status: :ok)
    end

    def greet = Reply.new(mood: :happy)
  end

  Storytelling.tell Chat do
    tell_story_of :call, say: :status do
      say :mood, from: :greet
    end
    texts "say_test.en.yml"
  end

  def test_story_say_and_say_from_pick_the_outcome_and_step_lines_by_a_member
    chat = Chat.new
    chat.call

    assert_equal "Told: Fine.\n\n1. Smiled.", chat.story
  end
end

# A script with no record: fields, story, settings by the class.
class UnnamedTest < Minitest::Test
  class Kettle
    def initialize(cups)
      @cups = cups
      @color = "red"
    end

    def call = boil

    def kind = :steel

    def boil = :boiled
  end

  Storytelling.tell Kettle do
    fields :kind, :color, cups: -> { @cups }
    tell_story_of :call do
      step :boil
    end
  end

  def teardown = Storytelling.configure(Kettle)

  def test_the_story_is_text_with_the_chronicle_behind_it
    kettle = Kettle.new(3)
    kettle.call

    assert_kind_of String, kettle.story
    assert_match(/\ATold: ok in .*\n\n1\. /, kettle.story)
    assert_equal 3, kettle.story.told.cups
    refute_respond_to kettle, :told
  end

  def test_a_field_by_name_reads_the_method_or_the_instance_variable
    kettle = Kettle.new(3)
    kettle.call

    assert_equal [:steel, "red"], [kettle.story.told.kind, kettle.story.told.color]
  end

  def test_settings_are_configured_by_the_class_told
    Storytelling.configure(Kettle, fee: 2)

    assert_equal 2, Kettle::Told.settings[:fee]
  end

  def test_a_narration_gives_the_stories_as_text
    narration = Storytelling::Narration.narrate { Kettle.new(1).call }

    assert_equal [narration.subjects.first.story], narration.stories
  end
end

# The whole story in one block: story_for, header, tell.
class StoryForTest < Minitest::Test
  Weight = Data.define(:kg)
  Load = Data.define(:kind, :weight)
  Trip = Data.define(:status)

  class Truck
    def initialize(driver) = @driver = driver

    def call
      2.times { carry }
      Trip.new(status: :late)
    end

    def carry = Load.new(kind: :boxes, weight: Weight.new(kg: 5))
  end

  Storytelling.tell Truck do
    story_for :call do
      keep :driver, :plate, :total

      tell :kind, from: :carry

      tell { total_of carry: :weight }
    end
  end

  def test_the_block_declares_the_header_fields_the_steps_and_the_totals
    truck = Truck.new("Ana")
    truck.call
    told = truck.story.told

    assert_equal ["Ana", Weight.new(kg: 10), 2], [told.driver, told.weight, told.steps.size]
  end

  def test_kept_values_are_copied_and_a_missing_one_is_nil
    truck = Truck.new("Ana")
    truck.call

    assert_equal ["Ana", nil], [truck.story.told.driver, truck.story.told.plate]
    assert_equal "Ana", StoryForTest::Truck::Told.from_h(truck.story.told.to_h).driver
  end

  def test_without_say_the_status_comes_from_the_value
    truck = Truck.new("Ana")
    truck.call

    assert_equal :late, truck.story.told.status
  end
end

# Names in the texts file that the script does not have are warned about.
class TextProblemsTest < Minitest::Test
  class Oven
    def call = bake

    def bake = :done
  end

  def test_a_header_or_outcome_section_the_script_does_not_say_is_told
    script = Storytelling::Script.new(Oven)
    script.instance_variable_set(:@texts, {"call" => {"header" => ["Oven"], "ending by status" => {"ok" => "Baked."}, "fry" => "Fried."}})
    script.story_for(:call) {}

    _, warned = capture_io { script.apply }

    assert_match(/call\.header: in the texts file but no header line/, warned)
    assert_match(/call\.ending by status: in the texts file but no ending line/, warned)
    assert_match(/call\.fry: in the texts file/, warned)
  end

  def test_unknown_steps_calls_and_methods_are_told_at_load
    script = Storytelling::Script.new(Oven)
    script.instance_variable_set(:@texts, {
      "header" => ["%{calls.bake} %{calls.fry} %{chronicle.weight} %{total}"],
      "steps" => {"bake" => "Baked.", "boil" => "Boiled."}
    })
    script.story_for(:call) { tell :itself, from: :bake }

    _, warned = capture_io { script.apply }

    assert_match(/steps\.boil in the texts file/, warned)
    assert_match(/%\{calls\.fry\}: no step fry/, warned)
    assert_match(/%\{chronicle\.weight\}: the story has no weight/, warned)
    refute_match(/calls\.bake/, warned)
  end
end

class ExplainTest < Minitest::Test
  Receipt = Data.define(:status)

  class Till
    def call = Receipt.new(status: :ok)

    def ring = :ring
  end

  Storytelling.tell Till do
    tell_story_of :call do
      step :ring
    end
  end

  def test_tells_what_the_story_keeps_its_steps_and_where_its_words_are
    text = Storytelling.explain(StoryForTest::Truck)

    assert_includes text, "StoryForTest::Truck#call is told as a story"
    assert_includes text, "driver (from StoryForTest::Truck#driver or @driver)"
    assert_includes text, "carry, told by its value's kind"
    assert_includes text, "Totals: weight."
  end

  def test_tells_a_small_script_in_full
    expected = <<~TEXT.chomp
      ExplainTest::Till#call is told as a story, read with ExplainTest::Till#story.
      Kept with it: nothing more.
      Steps: ring: steps.ring.
      Ends: outcome.<status> of what call returns; its error when it raises.
      Texts: none, a default story.
    TEXT

    assert_equal expected, Storytelling.explain(Till)
  end
end

# A texts file laid out like the script: call:, carry:, narration:.
class ByMethodTest < Minitest::Test
  class Van
    def initialize(driver) = @driver = driver

    def call
      2.times { carry }
      StoryForTest::Trip.new(status: :late)
    end

    def carry = StoryForTest::Load.new(kind: :boxes, weight: StoryForTest::Weight.new(kg: 5))
  end

  Storytelling.tell Van do
    story_for :call, keep: [:driver], header: true, footer: true do
      ending by: :status
      step :carry, by: :kind
      total_of carry: :weight
    end
    texts "by_method.en.yml"
  end

  def test_the_narration_reads_its_last_line
    assert_equal "Trips: 1.", ByMethodTest.narrate { Van.new("Ana").call }.to_s.lines.last
  end

  def test_the_texts_are_found_under_the_method_and_the_member
    van = Van.new("Ana")
    van.call

    assert_equal "Driver: Ana\nLate.\n\n1. Carried boxes (5 kg).\n2. Carried boxes (5 kg).\n\nCarried: 10 kg.", van.story
  end
end
