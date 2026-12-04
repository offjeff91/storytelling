require "test_helper"

class ChronicleTest < Minitest::Test
  Packed = Data.define(:boxes)
  START = Time.utc(2026, 12, 4, 10)

  # A subclass with its own field and steps, as an app would write one.
  class Delivery < Storytelling::Chronicle
    attr_reader :address

    def initialize(address:, **chronicle)
      super(**chronicle)
      @address = address
    end

    def to_h = {address:, **super}

    def self.fields_from_h(hash) = {address: hash[:address]}

    def self.step_from_h(step) = Packed.new(**step)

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
end
