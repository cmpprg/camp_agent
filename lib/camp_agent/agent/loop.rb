# frozen_string_literal: true

module CampAgent
  module Agent
    class Loop
      attr_reader :config, :workspace, :transcript, :client

      def initialize(config:, workspace:, verbose: false)
        @config = config
        @workspace = workspace
        @verbose = verbose
        @transcript = Transcript.new(config)
        @client = Ollama::Client.new(config)
      end

      # Run the agent loop with the given request
      # Day 1: Updated to use real Ollama calls with tool calling
      # Day 3: Full implementation with iteration
      def run(request)
        @transcript.set_user_request(request)

        log 'Starting agent run...'
        log "Request: #{request}"

        # Build initial messages with system prompt
        messages = build_initial_messages(request)

        # Make the first Ollama call
        log "Calling Ollama (model: #{@config.model})..."
        response = @client.chat(messages: messages)

        log 'Response received'
        log "  Content: #{response.content[0..200]}..." if response.content && !response.content.empty?
        log "  Tool calls: #{response.tool_calls.length}"

        # Extract and store completion criteria from first response
        if response.content && !response.content.empty?
          criteria = Ollama::ResponseParser.extract_completion_criteria(response.content)
          if criteria
            @transcript.set_completion_criteria(criteria)
            log "Completion criteria: #{criteria}"
          end
        end

        # Record the step
        @transcript.record_step(
          step_number: 1,
          prompt: messages,
          response: {
            'content' => response.content,
            'thinking' => response.thinking
          },
          tool_calls: response.tool_calls_for_transcript,
          tool_results: [] # Day 2/3: Will execute tools and record results
        )

        # Day 1: We can parse tool calls but not execute them yet
        # Day 2/3: Will implement the full iteration loop
        if response.has_tool_calls?
          tool_names = response.tool_calls.map(&:name).join(', ')
          log "Agent requested tools: #{tool_names}"
          log '(Tool execution will be implemented in Day 2/3)'

          @transcript.complete(
            status: 'tools_requested',
            reason: 'Day 1 - Tool calling works but execution not yet implemented',
            files_changed: []
          )

          Result.new(
            success: true,
            message: "Day 1 complete. Agent requested tools: #{tool_names}. Execution coming in Day 2/3.",
            transcript_path: @transcript.filepath,
            files_changed: []
          )
        else
          @transcript.complete(
            status: 'no_tool_calls',
            reason: 'Agent responded without tool calls',
            files_changed: []
          )

          Result.new(
            success: true,
            message: 'Agent responded but did not request any tools.',
            transcript_path: @transcript.filepath,
            files_changed: []
          )
        end
      rescue CampAgent::OllamaError => e
        @transcript.record_step(
          step_number: 1,
          error: e.message
        )
        @transcript.complete(
          status: 'error',
          reason: "Ollama error: #{e.message}",
          files_changed: []
        )

        Result.new(
          success: false,
          message: "Ollama error: #{e.message}",
          transcript_path: @transcript.filepath,
          files_changed: []
        )
      end

      private

      def build_initial_messages(request)
        [
          { role: 'system', content: system_prompt },
          { role: 'user', content: request }
        ]
      end

      def system_prompt
        <<~PROMPT
          You are a coding assistant that helps modify codebases. You have access to tools for reading and writing files.

          IMPORTANT RULES:
          1. In your FIRST response, state your completion criteria - what needs to be true for this task to be done.
          2. Use the available tools to accomplish the task.
          3. When the task is complete, call the task_complete tool.
          4. If you cannot complete the task, call the task_blocked tool with an explanation.

          Available tools:
          - read_file: Read file contents (with optional line range)
          - replace_lines: Replace a range of lines in a file (primary editing tool)
          - apply_patch: Apply a unified diff patch (for precise multi-hunk edits)
          - create_file: Create a new file (fails if file exists)
          - search_code: Search for code using semantic search
          - task_complete: Signal successful completion
          - task_blocked: Signal that you cannot proceed

          Start by understanding the request, then use tools to accomplish it.
          State your completion criteria clearly, like:
          "Completion criteria: The file X will have a new function Y that does Z."
        PROMPT
      end

      def log(message)
        puts message if @verbose
      end
    end

    # Result object returned from agent run
    class Result
      attr_reader :success, :message, :transcript_path, :files_changed

      def initialize(success:, message:, transcript_path:, files_changed:)
        @success = success
        @message = message
        @transcript_path = transcript_path
        @files_changed = files_changed
      end

      def success?
        @success
      end
    end
  end
end
