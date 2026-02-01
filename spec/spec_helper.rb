# frozen_string_literal: true

require 'camp_agent'
require 'webmock/rspec'

# Disable external network connections in tests
WebMock.disable_net_connect!(allow_localhost: false)

RSpec.configure do |config|
  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.shared_context_metadata_behavior = :apply_to_host_groups
  config.filter_run_when_matching :focus
  config.example_status_persistence_file_path = 'spec/examples.txt'
  config.disable_monkey_patching!
  config.warnings = true

  config.default_formatter = 'doc' if config.files_to_run.one?

  config.order = :random
  Kernel.srand config.seed
end

# Helper to create a mock Ollama response
def mock_ollama_response(content: '', tool_calls: [], thinking: nil)
  response = {
    'model' => 'qwen2.5-coder:7b',
    'created_at' => Time.now.utc.iso8601,
    'message' => {
      'role' => 'assistant',
      'content' => content
    },
    'done' => true
  }

  response['message']['tool_calls'] = tool_calls unless tool_calls.empty?
  response['message']['thinking'] = thinking if thinking

  response
end

# Helper to create a tool call in Ollama's format
def ollama_tool_call(name:, arguments:, index: 0)
  {
    'type' => 'function',
    'function' => {
      'name' => name,
      'arguments' => arguments,
      'index' => index
    }
  }
end
