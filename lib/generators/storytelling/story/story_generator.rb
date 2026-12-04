require "rails/generators"

module Storytelling
  module Generators
    # Writes a script and its texts file, laid out like each other:
    #
    #   bin/rails generate storytelling:story Shop::Checkout call pay:status ship
    #
    # tells Shop::Checkout#call, with pay told by its value's status and
    # ship by one line, in config/initializers/stories/shop/checkout.rb
    # and checkout.en.yml next to it.
    class StoryGenerator < Rails::Generators::NamedBase
      source_root File.expand_path("templates", __dir__)

      argument :story_method, type: :string, default: "call", banner: "story_method"
      argument :step_specs, type: :array, default: [], banner: "step[:member] step[:member]"

      def create_script
        template "story.rb.tt", File.join("config/initializers/stories", "#{file_path}.rb")
      end

      def create_texts
        template "story.en.yml.tt", File.join("config/initializers/stories", "#{file_path}.en.yml")
      end

      private

      # [name, member or nil] for each step given.
      def steps = step_specs.map { |spec| spec.split(":", 2) }

      # The top-level namespace, where narrate goes (Shop for Shop::Checkout).
      def narrator = class_name.split("::").first
    end
  end
end
