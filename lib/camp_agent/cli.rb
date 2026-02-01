# frozen_string_literal: true

require "thor"

module CampAgent
  class CLI < Thor
    def self.exit_on_failure?
      true
    end

    desc "do PROMPT", "Run the agent with the given prompt"
    option :model, type: :string, desc: "Override the Ollama model to use"
    option :verbose, type: :boolean, default: false, aliases: "-v", desc: "Show detailed output"
    option :quiet, type: :boolean, default: false, aliases: "-q", desc: "Minimal output"
    option :skip_health_check, type: :boolean, default: false, desc: "Skip Ollama health check"
    def do(prompt)
      run_agent(prompt)
    end

    desc "health", "Check if Ollama is running and configured correctly"
    def health
      config = Config.new
      health_check = Ollama::HealthCheck.new(config)
      result = health_check.check

      if result[:ok]
        if result[:warning]
          say result[:message], :yellow
        else
          say result[:message], :green
        end
      else
        say result[:message], :red
        exit 1
      end
    end

    desc "version", "Print the version"
    def version
      say "camp_agent #{VERSION}"
    end

    map "-v" => :version
    map "--version" => :version

    private

    def run_agent(prompt)
      config = Config.new
      
      # Override model if specified
      if options[:model]
        config.instance_variable_get(:@config)["model"] = options[:model]
      end

      # Health check
      unless options[:skip_health_check]
        health_check = Ollama::HealthCheck.new(config)
        result = health_check.check

        unless result[:ok]
          say result[:message], :red
          exit 3
        end

        if result[:warning] && !options[:quiet]
          say result[:message], :yellow
          say ""
        end
      end

      workspace = Workspace.new(config)

      loop_runner = Agent::Loop.new(
        config: config,
        workspace: workspace,
        verbose: options[:verbose]
      )

      result = loop_runner.run(prompt)

      unless options[:quiet]
        say ""
        say "=" * 60
        if result.success?
          say "Agent completed successfully", :green
        else
          say "Agent stopped: #{result.message}", :yellow
        end
        say "Transcript: #{result.transcript_path}"
        
        if result.files_changed.any?
          say "Files changed:"
          result.files_changed.each { |f| say "  - #{f}" }
        end
        say "=" * 60
      end

      exit(result.success? ? 0 : 1)
    rescue CampAgent::OllamaError => e
      say "Ollama error: #{e.message}", :red
      exit 3
    rescue CampAgent::WorkspaceError => e
      say "Workspace error: #{e.message}", :red
      exit 2
    rescue CampAgent::Error => e
      say "Error: #{e.message}", :red
      exit 1
    end
  end
end
