require "test_helper"

class NarrationTest < Minitest::Test
  Order = Struct.new(:number) do
    def story = "Order #{number}"

    def duration = 0.5

    def total = number * 10
  end

  # A subclass with a closing line and its own empty text.
  class OrdersNarration < Storytelling::Narration
    private

    def summary = "#{plural(subjects.size, "order")} in all."

    def nothing_told = "No orders."
  end

  def test_narrate_tells_every_subject_published_in_the_block_and_keeps_its_value
    narration = Storytelling.narrate do
      Storytelling.publish(Order.new(1))
      Storytelling.publish(Order.new(2))
      :done
    end

    assert_equal "Order 1\n\nOrder 2\n\nIn total: 2 stories, 1.0 s.", narration.to_s
    assert_equal :done, narration.value
  end

  def test_only_keeps_the_subjects_of_one_class
    narration = Storytelling.narrate(only: Order) do
      Storytelling.publish(:something_else)
      Storytelling.publish(Order.new(1))
    end

    assert_equal [Order.new(1)], narration.subjects
  end

  def test_with_nothing_told_it_says_so
    assert_equal "Nothing was told.", Storytelling.narrate { 1 + 1 }.to_s
  end

  def test_a_subclass_adds_a_summary_and_its_own_empty_text
    narration = OrdersNarration.narrate { Storytelling.publish(Order.new(1)) }

    assert_instance_of OrdersNarration, narration
    assert_equal "Order 1\n\n1 order in all.", narration.to_s
    assert_equal "No orders.", OrdersNarration.narrate {}.to_s
  end

  def test_it_adds_up_durations_and_any_value
    narration = Storytelling.narrate { [1, 2].each { |n| Storytelling.publish(Order.new(n)) } }

    assert_equal [1.0, 30], [narration.duration, narration.total(:total)]
    assert_nil Storytelling.narrate {}.total(:total)
  end
end
