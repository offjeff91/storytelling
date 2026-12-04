require "test_helper"

class NarratedTest < Minitest::Test
  START = Time.utc(2026, 12, 4, 10)
  Paid = Data.define(:amount, :duration) do
    def self.from_call(args:, value:, duration:) = new(amount: value, duration:)
  end

  # A clock that moves half a second each time it is read.
  def self.clock
    times = (0..).lazy.map { |i| START + i * 0.5 }.each_entry
    -> { times.next }
  end

  class Delivery < Storytelling::Chronicle
    attr_reader :number

    def initialize(number:, **chronicle)
      super(**chronicle)
      @number = number
    end
  end

  class Checkout
    extend Storytelling::Narrated

    narrates :call, as: Delivery, with: -> { {number: @number} }, reader: :delivery, clock: :clock
    step :pay, as: Paid
    step :ship

    attr_reader :clock

    def initialize(number, fail_with: nil)
      @number = number
      @fail_with = fail_with
      @clock = NarratedTest.clock
    end

    def call
      pay(10)
      raise @fail_with if @fail_with
      ship("Post")
    end

    private

    def pay(amount) = amount * 2

    def ship(carrier) = :"shipped_with_#{carrier.downcase}"
  end

  def test_the_method_returns_as_before_and_its_story_is_recorded
    checkout = Checkout.new(42)

    assert_equal :shipped_with_post, checkout.call
    delivery = checkout.delivery
    assert_equal [42, :ok], [delivery.number, delivery.status]
    assert_equal START, delivery.started_at
    assert_equal [Paid.new(amount: 20, duration: 0.5), Storytelling::Call.new(name: :ship, args: ["Post"], value: :shipped_with_post, duration: 0.5)],
      delivery.steps
  end

  def test_the_default_story_tells_what_the_code_did
    checkout = Checkout.new(42)
    checkout.call

    assert_equal <<~STORY.chomp, checkout.delivery.story
      Delivery: ok in 2.5 s, 2 steps.

      1. Paid took 500 ms
      2. ship("Post") took 500 ms: :shipped_with_post
    STORY
  end

  def test_an_error_is_recorded_and_raised_again
    checkout = Checkout.new(42, fail_with: IOError.new("card declined"))

    assert_raises(IOError) { checkout.call }
    assert_equal "IOError: card declined", checkout.delivery.error
    assert_equal 1, checkout.delivery.steps.size
  end

  def test_the_chronicle_is_published
    checkout = Checkout.new(42)

    assert_nil checkout.delivery
    heard = Storytelling.listen { checkout.call }
    assert_equal [checkout.delivery], heard
  end

  def test_a_step_outside_a_story_just_runs
    assert_equal 4, Checkout.new(1).send(:pay, 2)
  end

  def test_steps_are_private_and_the_story_method_is_not
    assert_respond_to Checkout.new(1), :call
    refute_respond_to Checkout.new(1), :pay
  end

  def test_the_wrapping_shows_in_the_ancestors
    assert_equal "NarratedTest::Checkout::Narrated", Checkout.ancestors.first.inspect
  end

  def test_without_options_it_keeps_a_plain_chronicle_and_calls
    plain = Class.new do
      extend Storytelling::Narrated

      narrates :call
      step :work

      def call = work(1)

      def work(n) = n + 1
    end.new

    plain.call

    assert_equal [:ok, 1], [plain.chronicle.status, plain.chronicle.steps.size]
    assert_instance_of Storytelling::Call, plain.chronicle.steps.first
  end
end
