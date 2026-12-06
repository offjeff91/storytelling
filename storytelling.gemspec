require_relative "lib/storytelling/version"

Gem::Specification.new do |spec|
  spec.name = "storytelling"
  spec.version = Storytelling::VERSION
  spec.summary = "Tell what code did, step by step, in plain English; listen to it and record it."
  spec.authors = ["Jefferson Fernandes"]
  spec.license = "MIT"
  spec.homepage = "https://github.com/offjeff91/storytelling"
  spec.required_ruby_version = ">= 3.2"

  spec.files = Dir["lib/**/*.{rb,tt}", "LICENSE", "README.md"]
  spec.require_paths = ["lib"]
end
