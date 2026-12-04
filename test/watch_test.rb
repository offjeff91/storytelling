require "test_helper"

class WatchTest < Minitest::Test
  class Checkout
    def self.for(number) = new(number)

    def initialize(number)
      @number = number
    end

    def call
      pay(10)
      ship("Post")
    end

    def fail = raise(IOError, "card declined")

    private

    def pay(amount) = amount * 2

    def ship(carrier) = deliver(carrier)

    def deliver(carrier) = :"sent_with_#{carrier.downcase}"
  end

  def watched(**options, &block) = Storytelling.watch(root: __dir__, **options, &block)

  def test_it_records_every_call_of_our_code_down_to_the_depth
    narration = watched { Checkout.for(42).call }
    chronicle = narration.subjects.first

    assert_equal :sent_with_post, narration.value
    assert_equal :ok, chronicle.status
    assert_equal [:"WatchTest::Checkout.for", :"WatchTest::Checkout#initialize", :"WatchTest::Checkout#call",
      :"WatchTest::Checkout#pay", :"WatchTest::Checkout#ship"], chronicle.steps.map(&:name)
    assert_equal [[42], [42], [], [10], ["Post"]], chronicle.steps.map(&:args)
    assert_equal 20, chronicle.steps[3].value
    assert chronicle.steps.all? { |step| step.duration >= 0 }
  end

  def test_depth_reaches_further
    names = watched(depth: 3) { Checkout.for(42).call }.subjects.first.steps.map(&:name)

    assert_includes names, :"WatchTest::Checkout#deliver"
  end

  def test_it_tells_the_story_with_no_declaration
    story = watched { Checkout.new(1).call }.to_s

    assert_match(/\AWatched: ok in .*, 4 steps\./, story)
    assert_match(/4\. WatchTest::Checkout#ship\("Post"\) took .*: :sent_with_post/, story)
  end

  def test_code_outside_root_is_not_recorded
    steps = Storytelling.watch(root: "/nowhere") { Checkout.new(1).call }.subjects.first.steps

    assert_empty steps
  end

  def test_an_error_is_raised_again
    assert_raises(IOError) { watched { Checkout.new(1).fail } }
  end

  def test_other_threads_are_not_recorded
    steps = watched { Thread.new { Checkout.new(1).call }.join }.subjects.first.steps

    assert_empty steps
  end
end
