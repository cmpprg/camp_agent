# frozen_string_literal: true

require "faraday"
require "json"

module CampAgent
  module Ollama
    class Client
      def initialize(config)
        @config = config
        @ollama_url = config.ollama_url
        @model = config.model
        @temperature = config.temperature
      end

      # Stub for Day 0 - will be implemented in Day 1
      # Returns a stub response for now
      def chat(messages:, options: {})
        # Day 0: Return a stub response
        # Day 1: Actually call Ollama API
        {
          "thought_summary" => "This is a stub response for Day 0",
          "completion_criteria" => "Task completed successfully",
          "actions" => []
        }
      end

      # Raw chat call - will be implemented in Day 1
      def raw_chat(messages:, options: {})
        model = options[:model] || @model
        temperature = options[:temperature] || @temperature

        conn = Faraday.new(url: @ollama_url) do |f|
          f.options.timeout = 120
          f.options.open_timeout = 10
        end

        body = {
          model: model,
          messages: messages,
          stream: false,
          options: {
            temperature: temperature
          }
        }

        # Request JSON format if supported
        body[:format] = "json" if options[:json_mode]

        response = conn.post("/api/chat") do |req|
          req.headers["Content-Type"] = "application/json"
          req.body = JSON.generate(body)
        end

        unless response.success?
          raise OllamaError, "Ollama API error: #{response.status} - #{response.body}"
        end

        data = JSON.parse(response.body)
        data.dig("message", "content") || ""
      rescue Faraday::ConnectionFailed, Faraday::TimeoutError => e
        raise OllamaError, "Failed to connect to Ollama: #{e.message}"
      rescue JSON::ParserError => e
        raise OllamaError, "Invalid JSON response from Ollama: #{e.message}"
      end
    end
  end
end
