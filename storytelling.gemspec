require_relative "lib/storytelling/version"

Gem::Specification.new do |spec|
  spec.name = "storytelling"
  spec.version = Storytelling::VERSION
  spec.summary = "Tell what code did, step by step, in plain English; listen to it and record it."
  spec.description = "Your code tells what it did, in plain English, and the classes do not change. A short script beside a class says which method is the story and which are its steps; the words go in a YAML file laid out like the script. It has no dependencies."
  spec.authors = ["Jefferson Fernandes"]
  spec.license = "MIT"
  spec.homepage = "https://github.com/offjeff91/storytelling"
  spec.metadata["source_code_uri"] = spec.homepage
  spec.required_ruby_version = ">= 3.2"

  spec.files = Dir["lib/**/*.{rb,tt}", "LICENSE", "README.md"]
  spec.require_paths = ["lib"]
end
