require "test_helper"

class NarratorTest < Minitest::Test
  # A subject that writes down what it hears.
  class Record
    attr_reader :heard

    def initialize = @heard = []

    def finished(value, at:) = heard << [:finished, value, at]

    def failed(error, at:) = heard << [:failed, error.message, at]
  end

  class Checkout
    include Storytelling::Narrator

    NOW = Time.utc(2026, 12, 4, 10)

    attr_reader :record

    def initialize = @record = Record.new

    def call(&work) = narrate(record, clock: -> { NOW }, &work)

    # The mistake narrate guards against: leaving the block with return.
    def call_with_return
      narrate(record) { return :early }
    end
  end

  def test_returns_the_blocks_value_and_tells_the_subject_it_finished
    checkout = Checkout.new

    assert_equal :shipped, checkout.call { :shipped }
    assert_equal [[:finished, :shipped, Checkout::NOW]], checkout.record.heard
  end

  def test_tells_the_subject_it_failed_and_raises_again
    checkout = Checkout.new

    assert_raises(IOError) { checkout.call { raise IOError, "card declined" } }
    assert_equal [[:failed, "card declined", Checkout::NOW]], checkout.record.heard
  end

  def test_publishes_the_subject_when_it_finishes_or_fails
    ok = Checkout.new
    failing = Checkout.new

    heard = Storytelling.listen do
      ok.call { :shipped }
      assert_raises(IOError) { failing.call { raise IOError } }
    end

    assert_equal [ok.record, failing.record], heard
  end

  def test_a_return_inside_the_block_raises_unfinished
    checkout = Checkout.new

    error = assert_raises(Storytelling::Narrator::Unfinished) { checkout.call_with_return }
    assert_match(/return or break/, error.message)
    assert_empty checkout.record.heard
  end

  def test_timed_returns_the_value_and_the_seconds_it_took
    times = [Checkout::NOW, Checkout::NOW + 0.25]
    value, duration = Checkout.new.send(:timed, clock: -> { times.shift }) { :paid }

    assert_equal [:paid, 0.25], [value, duration]
  end

  def test_narrate_and_timed_are_private
    refute_respond_to Checkout.new, :narrate
    refute_respond_to Checkout.new, :timed
  end
end
