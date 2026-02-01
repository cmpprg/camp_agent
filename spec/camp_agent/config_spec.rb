# frozen_string_literal: true

require "spec_helper"
require "tmpdir"

RSpec.describe CampAgent::Config do
  describe "with default configuration" do
    let(:workspace_root) { Dir.mktmpdir("camp_agent_test") }
    let(:config) { described_class.new(workspace_root: workspace_root) }

    after do
      FileUtils.rm_rf(workspace_root)
    end

    it "has default ollama_url" do
      expect(config.ollama_url).to eq("http://localhost:11434")
    end

    it "has default model" do
      expect(config.model).to eq("qwen2.5-coder:7b")
    end

    it "has default max_iterations" do
      expect(config.max_iterations).to eq(20)
    end

    it "has default context_budget" do
      expect(config.context_budget).to eq(6000)
    end

    it "has default temperature" do
      expect(config.temperature).to eq(0.1)
    end

    it "returns workspace root" do
      expect(config.workspace_root).to eq(workspace_root)
    end

    it "returns transcript directory path" do
      expect(config.transcript_dir).to eq(File.join(workspace_root, ".camp_agent", "transcripts"))
    end
  end

  describe "with custom configuration file" do
    let(:workspace_root) { Dir.mktmpdir("camp_agent_test") }

    before do
      FileUtils.mkdir_p(File.join(workspace_root, ".camp_agent"))
      File.write(
        File.join(workspace_root, ".camp_agent", "config.yml"),
        <<~YAML
          model: mistral:7b
          max_iterations: 10
        YAML
      )
    end

    after do
      FileUtils.rm_rf(workspace_root)
    end

    let(:config) { described_class.new(workspace_root: workspace_root) }

    it "overrides model from config file" do
      expect(config.model).to eq("mistral:7b")
    end

    it "overrides max_iterations from config file" do
      expect(config.max_iterations).to eq(10)
    end

    it "keeps defaults for unspecified values" do
      expect(config.ollama_url).to eq("http://localhost:11434")
    end
  end
end
