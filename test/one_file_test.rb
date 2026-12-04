require "test_helper"
require_relative "fixtures/one_file"

# A script with its texts after __END__, all in one file.
class OneFileTest < Minitest::Test
  def test_the_texts_after_end_are_read
    kettle = OneFile::Kettle.new
    kettle.call

    assert_match(/\AKettle: ok in .*\n\n1\. Boiled \(\d+ ms\)\.\z/, kettle.story)
  end
end
