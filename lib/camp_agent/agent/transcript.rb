# frozen_string_literal: true

require 'json'
require 'fileutils'
require 'time'
require 'securerandom'

module CampAgent
  module Agent
    class Transcript
      attr_reader :run_id, :filepath, :steps

      def initialize(config)
        @config = config
        @run_id = generate_run_id
        @filepath = build_filepath
        @steps = []
        @metadata = {
          'run_id' => @run_id,
          'started_at' => Time.now.utc.iso8601,
          'workspace_root' => config.workspace_root,
          'model' => config.model,
          'ollama_url' => config.ollama_url
        }
        @user_request = nil
        @completion_criteria = nil
        @final_status = nil

        ensure_transcript_dir
      end

      def set_user_request(request)
        @user_request = request
        @metadata['user_request'] = request
      end

      # Store the completion criteria stated by the agent in its first response
      def set_completion_criteria(criteria)
        @completion_criteria = criteria
        @metadata['completion_criteria'] = criteria
      end

      # Record a step in the agent loop
      def record_step(step_number:, prompt: nil, response: nil, tool_calls: nil, tool_results: nil, error: nil)
        step = {
          'step_number' => step_number,
          'timestamp' => Time.now.utc.iso8601
        }

        step['prompt_summary'] = summarize_prompt(prompt) if prompt
        step['response'] = response if response
        step['tool_calls'] = tool_calls if tool_calls
        step['tool_results'] = tool_results if tool_results
        step['error'] = error if error

        @steps << step
        save
      end

      # Mark the run as complete
      def complete(status:, reason:, files_changed: [], summary: {})
        @final_status = {
          'status' => status,
          'reason' => reason,
          'files_changed' => files_changed,
          'completed_at' => Time.now.utc.iso8601,
          'total_steps' => @steps.length,
          'completion_criteria_stated' => @completion_criteria,
          'completion_criteria_met' => status == 'success'
        }.merge(summary)
        save
      end

      # Get the full transcript as a hash
      def to_h
        {
          'metadata' => @metadata,
          'steps' => @steps,
          'result' => @final_status
        }.compact
      end

      # Save transcript to disk
      def save
        File.write(@filepath, JSON.pretty_generate(to_h))
      end

      private

      def generate_run_id
        Time.now.utc.strftime('%Y-%m-%dT%H-%M-%SZ') + '_' + SecureRandom.hex(4)
      end

      def build_filepath
        File.join(@config.transcript_dir, "#{@run_id}.json")
      end

      def ensure_transcript_dir
        FileUtils.mkdir_p(@config.transcript_dir)
      end

      def summarize_prompt(prompt)
        # For now, just truncate long prompts in the transcript
        if prompt.is_a?(Array)
          prompt.map { |m| summarize_message(m) }
        else
          truncate(prompt.to_s, 500)
        end
      end

      def summarize_message(message)
        return message unless message.is_a?(Hash)

        content = message['content'] || message[:content]
        {
          'role' => message['role'] || message[:role],
          'content' => truncate(content.to_s, 500)
        }
      end

      def truncate(str, max_length)
        return str if str.length <= max_length

        str[0, max_length] + '...[truncated]'
      end
    end
  end
end
