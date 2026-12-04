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
