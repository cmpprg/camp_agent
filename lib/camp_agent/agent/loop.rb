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
      # Day 0: Just a stub that returns immediately
      # Day 3: Full implementation with iteration
      def run(request)
        @transcript.set_user_request(request)

        log "Starting agent run..."
        log "Request: #{request}"

        # Day 0: Stub response
        response = @client.chat(messages: [{ role: "user", content: request }])

        @transcript.record_step(
          step_number: 1,
          prompt: [{ role: "user", content: request }],
          response: response,
          tool_calls: [],
          tool_results: []
        )

        @transcript.complete(
          status: "stub_complete",
          reason: "Day 0 stub - no actual agent loop yet",
          files_changed: []
        )

        log "Stub response: #{response["thought_summary"]}"
        log "Transcript saved to: #{@transcript.filepath}"

        Result.new(
          success: true,
          message: "Day 0 stub complete. Agent loop will be implemented in Day 3.",
          transcript_path: @transcript.filepath,
          files_changed: []
        )
      end

      private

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
