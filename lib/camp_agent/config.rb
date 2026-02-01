# frozen_string_literal: true

require "yaml"

module CampAgent
  class Config
    DEFAULTS = {
      "ollama_url" => "http://localhost:11434",
      "model" => "qwen2.5-coder:7b",
      "max_iterations" => 20,
      "context_budget" => 6000,
      "temperature" => 0.1
    }.freeze

    DENYLIST_PATTERNS = %w[
      .git/
      node_modules/
      vendor/
      tmp/
      .camp_agent/
      *.secret
      *.secret.*
      credentials.yml.enc
    ].freeze

    attr_reader :workspace_root

    def initialize(workspace_root: Dir.pwd)
      @workspace_root = File.expand_path(workspace_root)
      @config = load_config
    end

    def ollama_url
      @config["ollama_url"]
    end

    def model
      @config["model"]
    end

    def max_iterations
      @config["max_iterations"]
    end

    def context_budget
      @config["context_budget"]
    end

    def temperature
      @config["temperature"]
    end

    def denylist_patterns
      @config["denylist"] || DENYLIST_PATTERNS
    end

    def transcript_dir
      File.join(@workspace_root, ".camp_agent", "transcripts")
    end

    def config_file_path
      File.join(@workspace_root, ".camp_agent", "config.yml")
    end

    private

    def load_config
      config = DEFAULTS.dup

      if File.exist?(config_file_path)
        begin
          file_config = YAML.load_file(config_file_path) || {}
          config.merge!(file_config)
        rescue Psych::SyntaxError => e
          raise ConfigError, "Invalid YAML in #{config_file_path}: #{e.message}"
        end
      end

      config
    end
  end
end
