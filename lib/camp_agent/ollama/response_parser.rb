# frozen_string_literal: true

module CampAgent
  module Ollama
    # Parses responses from Ollama's chat API with tool calling support.
    # Handles extraction of tool calls, content, and thinking.
    class ResponseParser
      # Represents a parsed response from Ollama
      class ParsedResponse
        attr_reader :content, :tool_calls, :thinking, :raw_response

        def initialize(content:, tool_calls:, thinking: nil, raw_response: nil)
          @content = content
          @tool_calls = tool_calls
          @thinking = thinking
          @raw_response = raw_response
        end

        # Does this response contain tool calls?
        def has_tool_calls?
          @tool_calls.any?
        end

        # Is this a final response (no tool calls)?
        def final?
          !has_tool_calls?
        end

        # Get tool calls as a simple array of hashes for transcript logging
        def tool_calls_for_transcript
          @tool_calls.map do |tc|
            {
              'tool' => tc.name,
              'args' => tc.arguments
            }
          end
        end
      end

      # Represents a single tool call from the model
      class ToolCall
        attr_reader :name, :arguments, :index

        def initialize(name:, arguments:, index: nil)
          @name = name
          @arguments = arguments
          @index = index
        end

        def to_h
          {
            'name' => @name,
            'arguments' => @arguments,
            'index' => @index
          }.compact
        end
      end

      class << self
        # Parse the raw Ollama API response into a structured ParsedResponse
        #
        # @param response_data [Hash] The parsed JSON response from Ollama
        # @return [ParsedResponse] The parsed response
        def parse(response_data)
          message = response_data['message'] || {}

          content = message['content'] || ''
          thinking = message['thinking']
          tool_calls = parse_tool_calls(message['tool_calls'])

          ParsedResponse.new(
            content: content,
            tool_calls: tool_calls,
            thinking: thinking,
            raw_response: response_data
          )
        end

        # Parse tool calls from the message
        #
        # @param tool_calls_data [Array, nil] The tool_calls array from the response
        # @return [Array<ToolCall>] Parsed tool calls
        def parse_tool_calls(tool_calls_data)
          return [] if tool_calls_data.nil? || tool_calls_data.empty?

          tool_calls_data.map.with_index do |tc, idx|
            parse_single_tool_call(tc, idx)
          end.compact
        end

        # Extract completion criteria from the first response content
        # The model should state its completion criteria in its first response
        #
        # @param content [String] The response content
        # @return [String, nil] The extracted completion criteria or nil
        def extract_completion_criteria(content)
          return nil if content.nil? || content.empty?

          # Look for explicit completion criteria patterns
          patterns = [
            /completion\s*criteria[:\s]*(.+?)(?:\n\n|\z)/im,
            /i\s*will\s*consider\s*(?:this|the)\s*task\s*complete\s*when[:\s]*(.+?)(?:\n\n|\z)/im,
            /success\s*criteria[:\s]*(.+?)(?:\n\n|\z)/im,
            /done\s*when[:\s]*(.+?)(?:\n\n|\z)/im
          ]

          patterns.each do |pattern|
            match = content.match(pattern)
            return match[1].strip if match
          end

          nil
        end

        private

        def parse_single_tool_call(tc, default_index)
          return nil unless tc.is_a?(Hash)

          # Ollama returns tool calls in this format:
          # {
          #   "type": "function",
          #   "function": {
          #     "name": "tool_name",
          #     "arguments": { ... },
          #     "index": 0
          #   }
          # }
          function_data = tc['function'] || tc

          name = function_data['name']
          return nil if name.nil? || name.empty?

          # Arguments can be a hash or a JSON string
          arguments = function_data['arguments']
          if arguments.is_a?(String)
            begin
              arguments = JSON.parse(arguments)
            rescue JSON::ParserError
              arguments = {}
            end
          end
          arguments ||= {}

          index = function_data['index'] || default_index

          ToolCall.new(name: name, arguments: arguments, index: index)
        end
      end
    end
  end
end
