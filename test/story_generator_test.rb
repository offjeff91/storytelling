require "test_helper"
require "rails/generators/test_case"
require "generators/storytelling/story/story_generator"

class StoryGeneratorTest < Rails::Generators::TestCase
  tests Storytelling::Generators::StoryGenerator
  destination File.expand_path("../tmp/generator", __dir__)
  setup :prepare_destination

  def test_writes_a_script_and_its_texts_laid_out_alike
    run_generator %w[Shop::Checkout call pay:status ship]

    assert_file "config/initializers/stories/shop/checkout.rb" do |script|
      assert_match(/Storytelling.tell Shop::Checkout do/, script)
      assert_match(/step :pay, by: :status/, script)
      assert_match(/step :ship/, script)
      assert_match(/story_for :call, header: true, footer: true do/, script)
      assert_match(/ending by: :status/, script)
      refute_match(/narration on/, script)
    end
    assert_file "config/initializers/stories/shop/checkout.en.yml" do |texts|
      yaml = YAML.safe_load(texts)
      assert_equal ["Checkout", "%{ending}"], yaml["call"]["header"]
      assert_equal "Done.", yaml["call"]["ending by status"]["ok"]
      assert_equal ["Took %{took}."], yaml["call"]["footer"]
      assert_equal "Pay (%{took}).", yaml["call"]["pay"]["by status"]["other"]
      assert_equal "Ship (%{took}).", yaml["call"]["ship"]
      assert yaml["narration"]["last line"]
    end
  end
end
