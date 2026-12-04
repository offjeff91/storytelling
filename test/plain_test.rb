require "test_helper"
require "json"

class PlainTest < Minitest::Test
  Paid = Data.define(:amount, :via, :lines)
  Line = Data.define(:sku)

  def through_json(value) = JSON.parse(JSON.generate(Storytelling::Plain.dump(value)), symbolize_names: true)

  def test_data_symbols_and_nesting_go_through_json_and_back
    paid = Paid.new(amount: 10, via: :card, lines: [Line.new(sku: "A1")])

    assert_equal({type: "PlainTest::Paid", amount: 10, via: ":card", lines: [{type: "PlainTest::Line", sku: "A1"}]},
      Storytelling::Plain.dump(paid))
    assert_equal paid, Storytelling::Plain.load(through_json(paid))
  end

  def test_plain_hashes_and_text_stay_as_they_are
    value = {name: "rent", note: "a :) face"}

    assert_equal value, Storytelling::Plain.load(through_json(value))
  end

  def test_only_data_classes_are_built
    assert_raises(ArgumentError) { Storytelling::Plain.load({type: "File", path: "x"}) }
  end
end
