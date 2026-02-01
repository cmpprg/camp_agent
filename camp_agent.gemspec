# frozen_string_literal: true

require_relative "lib/camp_agent/version"

Gem::Specification.new do |spec|
  spec.name = "camp_agent"
  spec.version = CampAgent::VERSION
  spec.authors = ["Camp Agent Contributors"]
  spec.email = [""]

  spec.summary = "Local CLI agent for codebases using Ollama"
  spec.description = "A local-only CLI agent that can understand requests, retrieve code context via Ragify, and use tools (read/write/patch) to modify files in your codebase."
  spec.homepage = "https://github.com/camp-agent/camp_agent"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.0.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/CHANGELOG.md"

  spec.files = Dir.chdir(__dir__) do
    `git ls-files -z`.split("\x0").reject do |f|
      (File.expand_path(f) == __FILE__) ||
        f.start_with?(*%w[bin/ test/ spec/ features/ .git .github appveyor Gemfile])
    end
  end
  spec.bindir = "exe"
  spec.executables = ["camp_agent"]
  spec.require_paths = ["lib"]

  spec.add_dependency "thor", "~> 1.3"
  spec.add_dependency "faraday", "~> 2.0"
  spec.add_dependency "diff-lcs", "~> 1.5"

  spec.add_development_dependency "rspec", "~> 3.12"
  spec.add_development_dependency "rake", "~> 13.0"
end
