# frozen_string_literal: true

require 'spec_helper'

RSpec.describe CampAgent::Ollama::ResponseParser do
  describe '.parse' do
    context 'with a simple text response' do
      let(:response_data) do
        mock_ollama_response(content: 'Hello, I can help you with that.')
      end

      it 'extracts the content' do
        result = described_class.parse(response_data)
        expect(result.content).to eq('Hello, I can help you with that.')
      end

      it 'has no tool calls' do
        result = described_class.parse(response_data)
        expect(result.tool_calls).to be_empty
        expect(result.has_tool_calls?).to be false
      end

      it 'marks response as final' do
        result = described_class.parse(response_data)
        expect(result.final?).to be true
      end
    end

    context 'with tool calls' do
      let(:response_data) do
        mock_ollama_response(
          content: "I'll read the file first.",
          tool_calls: [
            ollama_tool_call(
              name: 'read_file',
              arguments: { 'path' => 'lib/foo.rb' },
              index: 0
            )
          ]
        )
      end

      it 'extracts tool calls' do
        result = described_class.parse(response_data)
        expect(result.tool_calls.length).to eq(1)
        expect(result.has_tool_calls?).to be true
      end

      it 'parses tool call details' do
        result = described_class.parse(response_data)
        tool_call = result.tool_calls.first

        expect(tool_call.name).to eq('read_file')
        expect(tool_call.arguments).to eq({ 'path' => 'lib/foo.rb' })
        expect(tool_call.index).to eq(0)
      end

      it 'marks response as not final' do
        result = described_class.parse(response_data)
        expect(result.final?).to be false
      end

      it 'provides tool calls for transcript' do
        result = described_class.parse(response_data)
        transcript_data = result.tool_calls_for_transcript

        expect(transcript_data).to eq([
                                        { 'tool' => 'read_file', 'args' => { 'path' => 'lib/foo.rb' } }
                                      ])
      end
    end

    context 'with multiple tool calls' do
      let(:response_data) do
        mock_ollama_response(
          content: 'Let me check both files.',
          tool_calls: [
            ollama_tool_call(name: 'read_file', arguments: { 'path' => 'lib/a.rb' }, index: 0),
            ollama_tool_call(name: 'read_file', arguments: { 'path' => 'lib/b.rb' }, index: 1)
          ]
        )
      end

      it 'extracts all tool calls' do
        result = described_class.parse(response_data)
        expect(result.tool_calls.length).to eq(2)
      end

      it 'preserves tool call order' do
        result = described_class.parse(response_data)
        expect(result.tool_calls[0].arguments['path']).to eq('lib/a.rb')
        expect(result.tool_calls[1].arguments['path']).to eq('lib/b.rb')
      end
    end

    context 'with thinking content' do
      let(:response_data) do
        mock_ollama_response(
          content: "I'll help with that.",
          thinking: 'Let me think about the best approach...'
        )
      end

      it 'extracts thinking content' do
        result = described_class.parse(response_data)
        expect(result.thinking).to eq('Let me think about the best approach...')
      end
    end

    context 'with arguments as JSON string' do
      let(:response_data) do
        {
          'message' => {
            'role' => 'assistant',
            'content' => '',
            'tool_calls' => [
              {
                'type' => 'function',
                'function' => {
                  'name' => 'read_file',
                  'arguments' => '{"path": "test.rb"}',
                  'index' => 0
                }
              }
            ]
          }
        }
      end

      it 'parses JSON string arguments' do
        result = described_class.parse(response_data)
        expect(result.tool_calls.first.arguments).to eq({ 'path' => 'test.rb' })
      end
    end

    context 'with empty response' do
      let(:response_data) { { 'message' => {} } }

      it 'handles missing content gracefully' do
        result = described_class.parse(response_data)
        expect(result.content).to eq('')
        expect(result.tool_calls).to be_empty
      end
    end
  end

  describe '.extract_completion_criteria' do
    it 'extracts explicit completion criteria' do
      content = <<~TEXT
        I understand the task.

        Completion criteria: The README.md file will have a new section explaining installation.

        Let me start by reading the current file.
      TEXT

      criteria = described_class.extract_completion_criteria(content)
      expect(criteria).to eq('The README.md file will have a new section explaining installation.')
    end

    it "extracts 'I will consider this task complete when' pattern" do
      content = 'I will consider this task complete when: all tests pass and the function is documented.'
      criteria = described_class.extract_completion_criteria(content)
      expect(criteria).to include('all tests pass')
    end

    it 'extracts success criteria' do
      content = 'Success criteria: The bug in line 42 is fixed and no new errors are introduced.'
      criteria = described_class.extract_completion_criteria(content)
      expect(criteria).to include('bug in line 42 is fixed')
    end

    it "extracts 'done when' pattern" do
      content = 'This will be done when: the config file is updated with the new setting.'
      criteria = described_class.extract_completion_criteria(content)
      expect(criteria).to include('config file is updated')
    end

    it 'returns nil when no criteria found' do
      content = "Let me help you with that task. First, I'll read the file."
      criteria = described_class.extract_completion_criteria(content)
      expect(criteria).to be_nil
    end

    it 'returns nil for empty content' do
      expect(described_class.extract_completion_criteria('')).to be_nil
      expect(described_class.extract_completion_criteria(nil)).to be_nil
    end
  end

  describe CampAgent::Ollama::ResponseParser::ToolCall do
    describe '#to_h' do
      it 'converts to hash' do
        tool_call = described_class.new(
          name: 'read_file',
          arguments: { 'path' => 'test.rb' },
          index: 0
        )

        expect(tool_call.to_h).to eq({
                                       'name' => 'read_file',
                                       'arguments' => { 'path' => 'test.rb' },
                                       'index' => 0
                                     })
      end

      it 'omits nil index' do
        tool_call = described_class.new(
          name: 'read_file',
          arguments: { 'path' => 'test.rb' }
        )

        expect(tool_call.to_h).not_to have_key('index')
      end
    end
  end
end
