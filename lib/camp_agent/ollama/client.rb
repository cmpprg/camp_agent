# frozen_string_literal: true

require 'faraday'
require 'json'

module CampAgent
  module Ollama
    # Client for Ollama's chat API with native tool calling support.
    #
    # Uses Ollama's built-in tool calling feature where:
    # - Tools are passed in the `tools` parameter
    # - Model responses include `tool_calls` when tools should be invoked
    # - Tool results are sent back with `role: "tool"`
    class Client
      # Default timeout for API calls (2 minutes for complex operations)
      DEFAULT_TIMEOUT = 120

      # Timeout for connection establishment
      CONNECT_TIMEOUT = 10

      # Maximum retries for recoverable errors
      MAX_RETRIES = 2

      attr_reader :config

      def initialize(config)
        @config = config
        @ollama_url = config.ollama_url
        @model = config.model
        @temperature = config.temperature
      end

      # Send a chat request to Ollama with tool calling support.
      #
      # @param messages [Array<Hash>] The conversation messages
      # @param tools [Array<Hash>, nil] Tool definitions (defaults to all agent tools)
      # @param options [Hash] Additional options
      # @option options [String] :model Override the default model
      # @option options [Float] :temperature Override the default temperature
      # @option options [Boolean] :think Enable thinking mode (for supported models)
      # @return [ResponseParser::ParsedResponse] The parsed response
      def chat(messages:, tools: nil, options: {})
        tools ||= ToolSchema.all

        response_data = raw_chat(
          messages: messages,
          tools: tools,
          options: options
        )

        ResponseParser.parse(response_data)
      end

      # Send a chat request and automatically retry on invalid responses.
      # Uses a more assertive prompt on retry to get valid tool calls.
      #
      # @param messages [Array<Hash>] The conversation messages
      # @param tools [Array<Hash>, nil] Tool definitions
      # @param options [Hash] Additional options
      # @return [ResponseParser::ParsedResponse] The parsed response
      def chat_with_retry(messages:, tools: nil, options: {})
        retries = 0

        loop do
          response = chat(messages: messages, tools: tools, options: options)

          # If we got a valid response (has tool calls or meaningful content), return it
          return response if response.has_tool_calls? || meaningful_content?(response.content)

          retries += 1
          if retries > MAX_RETRIES
            # Return whatever we have after max retries
            return response
          end

          # Add a clarifying message and retry
          messages += [
            { role: 'assistant', content: response.content },
            {
              role: 'user',
              content: 'Please use the available tools to complete the task. ' \
                       "Call a tool now, or if you're done, call task_complete. " \
                       'If you cannot proceed, call task_blocked.'
            }
          ]
        end
      end

      # Make a raw chat API call to Ollama.
      # Returns the parsed JSON response.
      #
      # @param messages [Array<Hash>] The conversation messages
      # @param tools [Array<Hash>] Tool definitions
      # @param options [Hash] Additional options
      # @return [Hash] The parsed JSON response
      def raw_chat(messages:, tools: [], options: {})
        model = options[:model] || @model
        temperature = options[:temperature] || @temperature

        body = {
          model: model,
          messages: normalize_messages(messages),
          stream: false,
          options: {
            temperature: temperature
          }
        }

        # Add tools if provided
        body[:tools] = tools unless tools.empty?

        # Enable thinking mode if requested (for supported models)
        body[:think] = true if options[:think]

        response = connection.post('/api/chat') do |req|
          req.headers['Content-Type'] = 'application/json'
          req.body = JSON.generate(body)
        end

        handle_response(response)
      rescue Faraday::ConnectionFailed => e
        raise OllamaError, "Failed to connect to Ollama at #{@ollama_url}: #{e.message}"
      rescue Faraday::TimeoutError => e
        raise OllamaError, "Ollama request timed out: #{e.message}"
      end

      # Build a tool result message to send back to Ollama.
      #
      # @param tool_name [String] The name of the tool that was called
      # @param result [String] The result of the tool execution
      # @return [Hash] A message hash for the tool result
      def self.tool_result_message(tool_name:, result:)
        {
          role: 'tool',
          tool_name: tool_name,
          content: result.to_s
        }
      end

      # Build an assistant message with tool calls for conversation history.
      # Used to record what the model requested.
      #
      # @param content [String] The assistant's text content
      # @param tool_calls [Array<ResponseParser::ToolCall>] The tool calls made
      # @return [Hash] A message hash for the assistant turn
      def self.assistant_message(content:, tool_calls:)
        message = { role: 'assistant' }
        message[:content] = content if content && !content.empty?

        if tool_calls.any?
          message[:tool_calls] = tool_calls.map do |tc|
            {
              type: 'function',
              function: {
                name: tc.name,
                arguments: tc.arguments,
                index: tc.index
              }
            }
          end
        end

        message
      end

      private

      def connection
        @connection ||= Faraday.new(url: @ollama_url) do |f|
          f.options.timeout = DEFAULT_TIMEOUT
          f.options.open_timeout = CONNECT_TIMEOUT
        end
      end

      def handle_response(response)
        unless response.success?
          error_body = begin
            JSON.parse(response.body)['error']
          rescue StandardError
            response.body
          end
          raise OllamaError, "Ollama API error (#{response.status}): #{error_body}"
        end

        begin
          JSON.parse(response.body)
        rescue JSON::ParserError => e
          raise OllamaError, "Invalid JSON response from Ollama: #{e.message}"
        end
      end

      # Normalize messages to ensure consistent format
      def normalize_messages(messages)
        messages.map do |msg|
          normalized = {}

          # Handle both symbol and string keys
          role = msg[:role] || msg['role']
          content = msg[:content] || msg['content']
          tool_calls = msg[:tool_calls] || msg['tool_calls']
          tool_name = msg[:tool_name] || msg['tool_name']
          thinking = msg[:thinking] || msg['thinking']

          normalized['role'] = role.to_s
          normalized['content'] = content.to_s if content
          normalized['tool_calls'] = tool_calls if tool_calls
          normalized['tool_name'] = tool_name if tool_name
          normalized['thinking'] = thinking if thinking

          normalized
        end
      end

      # Check if the content is meaningful (not just whitespace or filler)
      def meaningful_content?(content)
        return false if content.nil? || content.strip.empty?

        # Consider content meaningful if it's more than just a short acknowledgment
        stripped = content.strip.downcase
        filler_phrases = [
          'i understand',
          'okay',
          'sure',
          'let me',
          "i'll",
          'i will'
        ]

        # If it's short and just a filler phrase, not meaningful
        return true if content.length > 100

        !filler_phrases.any? { |phrase| stripped.start_with?(phrase) }
      end
    end
  end
end
