# frozen_string_literal: true

require "spec_helper"

RSpec.describe CampAgent::CLI do
  describe "version command" do
    it "outputs the version" do
      expect {
        described_class.start(["version"])
      }.to output(/camp_agent #{CampAgent::VERSION}/).to_stdout
    end
  end

  # Integration tests for the CLI would require mocking Ollama
  # These will be added in later days when we have the full implementation
end
