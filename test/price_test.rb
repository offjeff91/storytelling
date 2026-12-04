require "test_helper"

class PriceTest < Minitest::Test
  Weight = Data.define(:boxes, :letters)
  Load = Data.define(:weight)

  class Courier
    def call = 2.times { carry }

    def carry = Load.new(weight: Weight.new(boxes: 3, letters: 10))
  end

  Storytelling.tell Courier do
    story :call, reader: :trip, with: -> { {} }
    step :carry
    total "carry.weight"
    price "weight", per: 100
  end

  def teardown = Storytelling.configure(Courier::Told)

  def test_each_member_times_its_price_over_per
    Storytelling.configure(Courier::Told, pricing: {boxes: 50, letters: 2})
    courier = Courier.new
    courier.call

    assert_equal Weight.new(boxes: 6, letters: 20), courier.trip.weight
    assert_equal 3.4, courier.trip.cost
  end

  def test_without_the_setting_there_is_no_cost
    courier = Courier.new
    courier.call

    assert_nil courier.trip.cost
  end
end
