# frozen_string_literal: true

require 'spec_helper'

RSpec.describe CampAgent::Ollama::Client do
  let(:workspace_root) { Dir.mktmpdir('camp_agent_test') }
  let(:config) { CampAgent::Config.new(workspace_root: workspace_root) }
  let(:client) { described_class.new(config) }

  after do
    FileUtils.rm_rf(workspace_root)
  end

  describe '#chat' do
    let(:messages) { [{ role: 'user', content: 'Hello' }] }

    context 'with a successful response' do
      before do
        stub_request(:post, 'http://localhost:11434/api/chat')
          .to_return(
            status: 200,
            body: JSON.generate(mock_ollama_response(content: 'Hi there!')),
            headers: { 'Content-Type' => 'application/json' }
          )
      end

      it 'returns a parsed response' do
        result = client.chat(messages: messages)
        expect(result).to be_a(CampAgent::Ollama::ResponseParser::ParsedResponse)
        expect(result.content).to eq('Hi there!')
      end

      it 'sends messages to Ollama' do
        client.chat(messages: messages)

        expect(WebMock).to(have_requested(:post, 'http://localhost:11434/api/chat')
          .with do |req|
            body = JSON.parse(req.body)
            body['messages'].first['content'] == 'Hello'
          end)
      end

      it 'includes tool definitions by default' do
        client.chat(messages: messages)

        expect(WebMock).to(have_requested(:post, 'http://localhost:11434/api/chat')
          .with do |req|
            body = JSON.parse(req.body)
            body.key?('tools') && body['tools'].any?
          end)
      end

      it 'uses configured model' do
        client.chat(messages: messages)

        expect(WebMock).to(have_requested(:post, 'http://localhost:11434/api/chat')
          .with do |req|
            body = JSON.parse(req.body)
            body['model'] == 'qwen2.5-coder:7b'
          end)
      end

      it 'uses configured temperature' do
        client.chat(messages: messages)

        expect(WebMock).to(have_requested(:post, 'http://localhost:11434/api/chat')
          .with do |req|
            body = JSON.parse(req.body)
            body['options']['temperature'] == 0.1
          end)
      end
    end

    context 'with tool calls in response' do
      before do
        stub_request(:post, 'http://localhost:11434/api/chat')
          .to_return(
            status: 200,
            body: JSON.generate(
              mock_ollama_response(
                content: 'Let me read that file.',
                tool_calls: [
                  ollama_tool_call(name: 'read_file', arguments: { 'path' => 'test.rb' })
                ]
              )
            ),
            headers: { 'Content-Type' => 'application/json' }
          )
      end

      it 'parses tool calls' do
        result = client.chat(messages: messages)
        expect(result.has_tool_calls?).to be true
        expect(result.tool_calls.first.name).to eq('read_file')
      end
    end

    context 'with custom options' do
      before do
        stub_request(:post, 'http://localhost:11434/api/chat')
          .to_return(
            status: 200,
            body: JSON.generate(mock_ollama_response(content: 'OK')),
            headers: { 'Content-Type' => 'application/json' }
          )
      end

      it 'allows overriding model' do
        client.chat(messages: messages, options: { model: 'mistral:7b' })

        expect(WebMock).to(have_requested(:post, 'http://localhost:11434/api/chat')
          .with do |req|
            body = JSON.parse(req.body)
            body['model'] == 'mistral:7b'
          end)
      end

      it 'allows overriding temperature' do
        client.chat(messages: messages, options: { temperature: 0.5 })

        expect(WebMock).to(have_requested(:post, 'http://localhost:11434/api/chat')
          .with do |req|
            body = JSON.parse(req.body)
            body['options']['temperature'] == 0.5
          end)
      end

      it 'enables thinking mode when requested' do
        client.chat(messages: messages, options: { think: true })

        expect(WebMock).to(have_requested(:post, 'http://localhost:11434/api/chat')
          .with do |req|
            body = JSON.parse(req.body)
            body['think'] == true
          end)
      end
    end

    context 'with empty tools' do
      before do
        stub_request(:post, 'http://localhost:11434/api/chat')
          .to_return(
            status: 200,
            body: JSON.generate(mock_ollama_response(content: 'OK')),
            headers: { 'Content-Type' => 'application/json' }
          )
      end

      it 'excludes tools key when empty' do
        client.chat(messages: messages, tools: [])

        expect(WebMock).to(have_requested(:post, 'http://localhost:11434/api/chat')
          .with do |req|
            body = JSON.parse(req.body)
            !body.key?('tools')
          end)
      end
    end

    context 'when Ollama returns an error' do
      before do
        stub_request(:post, 'http://localhost:11434/api/chat')
          .to_return(
            status: 500,
            body: JSON.generate({ 'error' => 'Model not found' }),
            headers: { 'Content-Type' => 'application/json' }
          )
      end

      it 'raises OllamaError' do
        expect do
          client.chat(messages: messages)
        end.to raise_error(CampAgent::OllamaError, /Model not found/)
      end
    end

    context 'when Ollama is unreachable' do
      before do
        stub_request(:post, 'http://localhost:11434/api/chat')
          .to_timeout
      end

      it 'raises OllamaError on timeout' do
        expect do
          client.chat(messages: messages)
        end.to raise_error(CampAgent::OllamaError, /execution expired/)
      end
    end

    context 'when Ollama returns invalid JSON' do
      before do
        stub_request(:post, 'http://localhost:11434/api/chat')
          .to_return(
            status: 200,
            body: 'not valid json',
            headers: { 'Content-Type' => 'application/json' }
          )
      end

      it 'raises OllamaError' do
        expect do
          client.chat(messages: messages)
        end.to raise_error(CampAgent::OllamaError, /Invalid JSON/)
      end
    end
  end

  describe '#chat_with_retry' do
    let(:messages) { [{ role: 'user', content: 'Help me' }] }

    context 'when first response has tool calls' do
      before do
        stub_request(:post, 'http://localhost:11434/api/chat')
          .to_return(
            status: 200,
            body: JSON.generate(
              mock_ollama_response(
                content: '',
                tool_calls: [ollama_tool_call(name: 'read_file', arguments: { 'path' => 'x.rb' })]
              )
            ),
            headers: { 'Content-Type' => 'application/json' }
          )
      end

      it 'returns immediately without retry' do
        result = client.chat_with_retry(messages: messages)
        expect(result.has_tool_calls?).to be true

        # Only one request should have been made
        expect(WebMock).to have_requested(:post, 'http://localhost:11434/api/chat').once
      end
    end

    context 'when first response has meaningful content' do
      before do
        stub_request(:post, 'http://localhost:11434/api/chat')
          .to_return(
            status: 200,
            body: JSON.generate(
              mock_ollama_response(
                content: 'Here is a detailed explanation of how to solve this problem. ' * 10
              )
            ),
            headers: { 'Content-Type' => 'application/json' }
          )
      end

      it 'returns without retry' do
        result = client.chat_with_retry(messages: messages)
        expect(result.content).to include('detailed explanation')

        expect(WebMock).to have_requested(:post, 'http://localhost:11434/api/chat').once
      end
    end

    context 'when first response is empty' do
      before do
        # First call returns empty, subsequent calls return tool calls
        stub_request(:post, 'http://localhost:11434/api/chat')
          .to_return(
            { status: 200, body: JSON.generate(mock_ollama_response(content: '')),
              headers: { 'Content-Type' => 'application/json' } },
            { status: 200,
              body: JSON.generate(mock_ollama_response(content: '', tool_calls: [ollama_tool_call(name: 'read_file', arguments: {})])), headers: { 'Content-Type' => 'application/json' } }
          )
      end

      it 'retries and gets tool calls' do
        result = client.chat_with_retry(messages: messages)
        expect(result.has_tool_calls?).to be true

        # Two requests should have been made
        expect(WebMock).to have_requested(:post, 'http://localhost:11434/api/chat').twice
      end
    end
  end

  describe '.tool_result_message' do
    it 'creates a tool result message' do
      message = described_class.tool_result_message(
        tool_name: 'read_file',
        result: 'file contents here'
      )

      expect(message).to eq({
                              role: 'tool',
                              tool_name: 'read_file',
                              content: 'file contents here'
                            })
    end

    it 'converts non-string results to string' do
      message = described_class.tool_result_message(
        tool_name: 'read_file',
        result: { lines: 10 }
      )

      expect(message[:content]).to eq('{:lines=>10}')
    end
  end

  describe '.assistant_message' do
    it 'creates an assistant message with content only' do
      message = described_class.assistant_message(
        content: "I'll help you.",
        tool_calls: []
      )

      expect(message).to eq({
                              role: 'assistant',
                              content: "I'll help you."
                            })
    end

    it 'creates an assistant message with tool calls' do
      tool_call = CampAgent::Ollama::ResponseParser::ToolCall.new(
        name: 'read_file',
        arguments: { 'path' => 'test.rb' },
        index: 0
      )

      message = described_class.assistant_message(
        content: 'Let me read that.',
        tool_calls: [tool_call]
      )

      expect(message[:role]).to eq('assistant')
      expect(message[:content]).to eq('Let me read that.')
      expect(message[:tool_calls]).to be_an(Array)
      expect(message[:tool_calls].first[:function][:name]).to eq('read_file')
    end

    it 'omits empty content' do
      message = described_class.assistant_message(
        content: '',
        tool_calls: []
      )

      expect(message).not_to have_key(:content)
    end
  end
end
