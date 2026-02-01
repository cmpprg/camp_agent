# frozen_string_literal: true

require "faraday"
require "json"

module CampAgent
  module Ollama
    class HealthCheck
      def initialize(config)
        @config = config
        @ollama_url = config.ollama_url
        @model = config.model
      end

      # Check if Ollama is reachable and return status info
      # Returns a hash with :ok, :message, and optionally :models
      def check
        result = check_connection
        return result unless result[:ok]

        check_model(result[:models])
      end

      # Raises OllamaError if Ollama is not reachable
      def check!
        result = check
        unless result[:ok]
          raise OllamaError, result[:message]
        end
        result
      end

      private

      def check_connection
        conn = Faraday.new(url: @ollama_url) do |f|
          f.options.timeout = 5
          f.options.open_timeout = 5
        end

        response = conn.get("/api/tags")

        if response.success?
          data = JSON.parse(response.body)
          models = (data["models"] || []).map { |m| m["name"] }
          { ok: true, models: models }
        else
          {
            ok: false,
            message: "Ollama returned status #{response.status}. Is it running correctly?"
          }
        end
      rescue Faraday::ConnectionFailed, Faraday::TimeoutError => e
        {
          ok: false,
          message: <<~MSG.strip
            Ollama not reachable at #{@ollama_url}
            
            Start it with: ollama serve
            
            (Error: #{e.class.name})
          MSG
        }
      rescue JSON::ParserError
        {
          ok: false,
          message: "Ollama returned invalid JSON. Is it running correctly?"
        }
      end

      def check_model(available_models)
        # Extract base model name (without tag) for comparison
        requested_base = @model.split(":").first

        # Check if model is available (exact match or base name match)
        model_available = available_models.any? do |m|
          m == @model || m.start_with?(requested_base + ":")
        end

        if model_available
          { ok: true, message: "Ollama is ready with model #{@model}", models: available_models }
        else
          {
            ok: true, # Still OK, just a warning
            warning: true,
            message: <<~MSG.strip
              Model '#{@model}' not found locally.
              
              Available models: #{available_models.empty? ? "(none)" : available_models.join(", ")}
              
              Pull it with: ollama pull #{@model}
            MSG
          }
        end
      end
    end
  end
end
