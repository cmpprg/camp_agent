# frozen_string_literal: true

require "spec_helper"
require "tmpdir"
require "json"

RSpec.describe CampAgent::Agent::Transcript do
  let(:workspace_root) { Dir.mktmpdir("camp_agent_test") }
  let(:config) { CampAgent::Config.new(workspace_root: workspace_root) }
  let(:transcript) { described_class.new(config) }

  after do
    FileUtils.rm_rf(workspace_root)
  end

  describe "#initialize" do
    it "generates a run_id" do
      expect(transcript.run_id).to match(/\d{4}-\d{2}-\d{2}T\d{2}-\d{2}-\d{2}Z_[a-f0-9]+/)
    end

    it "creates transcript directory" do
      transcript
      expect(Dir.exist?(config.transcript_dir)).to be true
    end

    it "sets filepath in transcript directory" do
      expect(transcript.filepath).to start_with(config.transcript_dir)
      expect(transcript.filepath).to end_with(".json")
    end
  end

  describe "#set_user_request" do
    it "stores the user request" do
      transcript.set_user_request("add tests")
      expect(transcript.to_h["metadata"]["user_request"]).to eq("add tests")
    end
  end

  describe "#record_step" do
    it "adds a step to the transcript" do
      transcript.record_step(
        step_number: 1,
        response: { "thought" => "thinking" },
        tool_calls: [{ "tool" => "read_file", "args" => { "path" => "foo.rb" } }]
      )

      expect(transcript.steps.length).to eq(1)
      expect(transcript.steps[0]["step_number"]).to eq(1)
      expect(transcript.steps[0]["tool_calls"]).to eq([{ "tool" => "read_file", "args" => { "path" => "foo.rb" } }])
    end

    it "saves to disk after each step" do
      transcript.record_step(step_number: 1, response: {})
      
      expect(File.exist?(transcript.filepath)).to be true
      saved = JSON.parse(File.read(transcript.filepath))
      expect(saved["steps"].length).to eq(1)
    end
  end

  describe "#complete" do
    it "sets final status" do
      transcript.complete(
        status: "success",
        reason: "criteria met",
        files_changed: ["lib/foo.rb"]
      )

      result = transcript.to_h["result"]
      expect(result["status"]).to eq("success")
      expect(result["reason"]).to eq("criteria met")
      expect(result["files_changed"]).to eq(["lib/foo.rb"])
    end
  end

  describe "#to_h" do
    it "returns complete transcript structure" do
      transcript.set_user_request("test request")
      transcript.record_step(step_number: 1, response: {})
      transcript.complete(status: "done", reason: "finished", files_changed: [])

      hash = transcript.to_h
      expect(hash).to have_key("metadata")
      expect(hash).to have_key("steps")
      expect(hash).to have_key("result")
      expect(hash["metadata"]["user_request"]).to eq("test request")
    end
  end
end
