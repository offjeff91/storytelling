require "test_helper"

class ChronicleTest < Minitest::Test
  Packed = Data.define(:boxes)
  START = Time.utc(2026, 12, 4, 10)

  # A subclass with its own field and steps, as an app would write one.
  class Delivery < Storytelling::Chronicle
    fields :address, boxes: 1

    private

    def status_of(value) = (value == :delivered) ? :ok : :late
  end

  def delivery = Delivery.new(address: "Main St", started_at: START)

  def test_starts_running_with_no_steps
    chronicle = Storytelling::Chronicle.new(started_at: START)

    assert_empty chronicle.steps
    assert_nil chronicle.status
    assert_nil chronicle.duration
    refute chronicle.ok?
  end

  def test_finished_is_ok_by_default_and_knows_its_duration
    chronicle = Storytelling::Chronicle.new(started_at: START)

    chronicle.finished(:anything, at: START + 1.5)

    assert chronicle.ok?
    assert_equal 1.5, chronicle.duration
  end

  def test_a_subclass_reads_the_status_from_the_value
    late = delivery
    late.finished(:stuck, at: START + 1)

    assert_equal :late, late.status
    refute late.ok?
  end

  def test_failed_keeps_the_error_class_and_message
    chronicle = Storytelling::Chronicle.new(started_at: START)

    chronicle.failed(IOError.new("disk full"), at: START + 1)

    assert_equal :error, chronicle.status
    assert_equal "IOError: disk full", chronicle.error
  end

  def test_to_h_and_from_h_go_both_ways_with_the_subclass_fields_and_steps
    original = delivery
    original.steps << Packed.new(boxes: 2)
    original.finished(:delivered, at: START + 60)

    hash = JSON.parse(JSON.generate(original.to_h), symbolize_names: true)
    copy = Delivery.from_h(hash)

    assert_equal "Main St", copy.address
    assert_equal [Packed.new(boxes: 2)], copy.steps
    assert_equal [:ok, START, START + 60], [copy.status, copy.started_at, copy.finished_at]
  end

  def test_it_is_the_subject_narrate_expects
    checkout = Class.new do
      include Storytelling::Narrator

      def call(chronicle) = narrate(chronicle, clock: -> { START + 2 }) { :done }
    end
    chronicle = Storytelling::Chronicle.new(started_at: START)

    heard = Storytelling.listen { checkout.new.call(chronicle) }

    assert_equal [chronicle], heard
    assert_equal 2, chronicle.duration
  end

  def test_without_a_story_of_its_own_it_tells_the_default_one
    chronicle = Storytelling::Chronicle.new(started_at: START)
    chronicle.steps << Storytelling::Call.new(name: :pay, args: [42], value: :paid, duration: 0.9)
    chronicle.steps << Packed.new(boxes: 2)
    chronicle.finished(:done, at: START + 1.2)

    assert_equal <<~STORY.chomp, chronicle.story
      Chronicle: ok in 1.2 s, 2 steps.
      Most of the time (75%) went to pay.

      1. pay(42) took 900 ms: :paid
      2. Packed
    STORY
  end

  def test_the_default_story_tells_a_failure_and_a_run_in_progress
    failed = Storytelling::Chronicle.new(started_at: START)
    failed.failed(IOError.new("disk full"), at: START + 0.5)
    running = Storytelling::Chronicle.new(started_at: START)

    assert_equal "Chronicle: failed in 500 ms: IOError: disk full", failed.story.lines.first.chomp
    assert_equal "Chronicle: still running, 0 steps so far.", running.story.lines.first.chomp
  end

  def test_a_call_goes_through_json_with_its_values
    call = Storytelling::Call.new(name: :pay, args: [Packed.new(boxes: 1)], value: :paid, duration: 0.1)
    json = JSON.parse(JSON.generate(Storytelling::Plain.dump(call)), symbolize_names: true)

    assert_equal call, Storytelling::Plain.load(json)
  end

  def test_fields_have_defaults_readers_and_checks
    assert_equal ["Main St", 1], [delivery.address, delivery.boxes]
    assert_equal 3, Delivery.new(address: "x", boxes: 3, started_at: START).boxes
    assert_raises(ArgumentError) { Delivery.new(started_at: START) }
    assert_raises(ArgumentError) { Delivery.new(address: "x", colour: "red", started_at: START) }
  end

  def test_calls_of_one_method_in_a_row_share_a_line
    chronicle = Storytelling::Chronicle.new(started_at: START)
    %w[Post Air Sea].each { |carrier| chronicle.steps << Storytelling::Call.new(name: :ship, args: [carrier], value: :ok, duration: 0.1) }
    chronicle.steps << Storytelling::Call.new(name: :pay, args: [1], value: :paid, duration: 0.1)
    chronicle.finished(:done, at: START + 1)

    assert_equal <<~STORY.chomp, chronicle.story
      Chronicle: ok in 1.0 s, 4 steps.

      1. ship called 3 times, with "Post", "Air" and "Sea", 300 ms in all.
      2. pay(1) took 100 ms: :paid
    STORY
  end
end
