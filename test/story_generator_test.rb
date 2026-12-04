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
      assert_match(/story_for :call do/, script)
      assert_match(/tell :status, from: :pay/, script)
      assert_match(/step :ship/, script)
      assert_match(/^      header /, script)
      assert_match(/narration on: Shop/, script)
    end
    assert_file "config/initializers/stories/shop/checkout.en.yml" do |texts|
      yaml = YAML.safe_load(texts)
      assert_equal ["Checkout", "%{outcome}"], yaml["call"]["header"]
      assert_equal "Done in %{took}.", yaml["call"]["outcome"]["ok"]
      assert_equal "Pay (%{took}).", yaml["pay"]["status"]["other"]
      assert_equal "Ship (%{took}).", yaml["ship"]
      assert yaml["narration"]["summary"]
    end
  end
end
