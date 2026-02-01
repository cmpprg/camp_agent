# CAMP_AGENT - Local CLI Agent for Codebases - Build Roadmap

NOTE: This document uses ASCII characters only for maximum compatibility

LATEST UPDATE - Day 1 Complete (2026-02-01):
- Day 1 implementation complete
- Ollama client now uses native tool calling (per Ollama docs)
- Tool schemas defined in Ollama format
- Response parser extracts tool calls and completion criteria
- Tests written with webmock for Ollama API
- Note: "reject unknown tools" validation deferred to Day 2 (when tools exist)

## Build Progress Tracker

Last Updated: 2026-02-01
Current Phase: Day 1 Complete

| Day | Focus | Status | Completion Date |
|-----|-------|--------|-----------------|
| Day 0 | Scaffold, Repo Rules, Skeleton Wiring | COMPLETE | 2026-02-01 |
| Day 1 | Ollama Client + Native Tool Calling | COMPLETE | 2026-02-01 |
| Day 2 | Tools: read_file + replace_lines + apply_patch | NOT STARTED | - |
| Day 3 | Agent Loop MVP-0 (do -> retrieve -> act -> stop) | NOT STARTED | - |
| Day 4 | Ragify Integration (search_code tool) + UX polish | NOT STARTED | - |
| Day 5 | Stop Conditions + Completion Criteria Contract | NOT STARTED | - |
| Day 6 | Tests + Golden Transcripts + Packaging | NOT STARTED | - |
| Day 7 | MVP-1: Clarify -> approve -> act handshake | NOT STARTED | - |

Overall Progress: 25% (2/8 days complete)

---

## Project Overview

Goal:
- Build a local-only CLI agent that can:
  - Understand a request
  - Retrieve relevant code context (Ragify)
  - Use tools (read/write/patch) inside the current working directory
  - Iterate until completion criteria are met (or stop condition triggers)

Core Value Proposition:
- Run: camp_agent do "add X feature, write tests, make tests pass"
- Agent edits files via patches and leaves the repo in a reviewable state.
- User approves by manually running tests and optionally git committing.

Tech Stack:
- Ruby (gem)
- Ollama (local)
- Ragify (local retrieval)
- RSpec (tests)
- Thor (CLI) <-- DECIDED: Using Thor

Non-Goals for MVP:
- No git commit tool
- No shell execution tool (no "run tests" tool) in MVP-0
- No long-term agent memory (only transcripts + optional config file)
- No background indexing; rely on Ragify being available

---

## MVP Scope - What We're Building First (MVP-0)

MVP-0 will:
1. Accept a user request via CLI
2. Retrieve context from codebase using Ragify search
3. Call an LLM (Ollama) with native tool calling
4. Execute read_file / replace_lines / apply_patch / create_file only
5. Iterate for N steps or until "Completion Criteria" satisfied by agent self-report
6. Persist a transcript of tool calls + diffs for debugging

MVP-0 will NOT:
- Ask for confirmation before writes (git commit remains final approval)
- Run commands/tests automatically (user runs them)
- Create a DAG/task graph (agent just iterates)
- Maintain persistent memory across runs beyond transcripts/config

---

## Project Skeleton (Day 0 Output Target)

Gem name: camp_agent
Executable: exe/camp_agent

Actual tree (as built):

camp_agent/
  Gemfile
  Rakefile
  camp_agent.gemspec
  README.md
  LICENSE.txt
  .gitignore
  exe/
    camp_agent
  lib/
    camp_agent.rb
    camp_agent/
      version.rb
      cli.rb
      config.rb
      workspace.rb              # Path sandboxing (was unnamed in original plan)

      ollama/
        client.rb               # Day 1 - IMPLEMENTED with native tool calling
        health_check.rb
        tool_schema.rb          # Day 1 - NEW - Tool definitions in Ollama format
        response_parser.rb      # Day 1 - NEW - Parse responses and extract tool calls

      agent/
        loop.rb                 # Updated Day 1 - Uses real Ollama calls
        transcript.rb           # Updated Day 1 - Tracks completion criteria
        # prompt_builder.rb     # Day 3
        # stop_conditions.rb    # Day 5
        # context_manager.rb    # Day 3

      tools/                    # Empty - Day 2
        # registry.rb
        # base.rb
        # read_file.rb
        # replace_lines.rb
        # apply_patch.rb
        # create_file.rb
        # search_code.rb

      ragify/                   # Empty - Day 4
        # adapter.rb

  spec/
    spec_helper.rb              # Updated Day 1 - webmock support
    camp_agent/
      cli_spec.rb
      config_spec.rb
      workspace_spec.rb
      agent/
        transcript_spec.rb
      ollama/                   # Day 1 - NEW
        client_spec.rb
        response_parser_spec.rb
        tool_schema_spec.rb
      tools/                    # Empty - Day 2

  .camp_agent/
    (created at runtime; never checked in)
    transcripts/
      2026-02-01T12-00-00Z_abcd1234.json

Key runtime rules:
- Workspace root = Dir.pwd at invocation time
- Tools can only read/write paths under workspace root
- Denylist: .git/, node_modules/, vendor/, tmp/, .camp_agent/, secrets patterns
- Max read size + max patch size (optional; implement after validating need)

---

## Day 0: Scaffold, Repo Rules, Skeleton Wiring [COMPLETE]

Goal:
- Create the gem scaffold and wire the empty CLI -> agent loop plumbing

Tasks:
- [x] Create gem structure:
  - [x] Manual gem creation (not bundle gem - cleaner control)
  - [x] Use exe/ (not bin/) for executable per gem convention
- [x] Add dependencies (start minimal):
  - [x] thor
  - [x] faraday (for Ollama calls)
  - [x] rspec
  - [x] diff-lcs (for patch validation)
- [x] Create initial CLI command:
  - [x] camp_agent do "<prompt>"
  - [x] camp_agent health (bonus - checks Ollama status)
  - [x] camp_agent version
- [x] Add Config object:
  - [x] .camp_agent/config.yml loading (functional, not just stub)
  - [x] Default ollama_url: http://localhost:11434
  - [x] Default model: qwen2.5-coder:7b (recommended for tool calling)
  - [x] Default max_iterations: 20
  - [x] Default context_budget: 6000
  - [x] Default temperature: 0.1
- [x] Create Transcript writer:
  - [x] write JSON transcript of each step: prompt, tool calls, tool results
  - [x] Generates unique run_id with timestamp
  - [x] Saves to .camp_agent/transcripts/
- [x] Establish path sandbox helper:
  - [x] resolve_path(path) -> absolute path or error (named Workspace class)
  - [x] denylist checks (directories + patterns)
  - [x] safe_path?(path) helper for checking without raising
- [x] Add Ollama health check:
  - [x] On startup, check GET http://localhost:11434/api/tags
  - [x] Clear error message if Ollama not running
  - [x] Warn if configured model not available locally

Deliverable:
- [x] Running `camp_agent do "hello"` prints a stub response and writes a transcript file.
- [x] Clear error if Ollama not running.

NOTES from Day 0:
- Decided on Thor for CLI (richer subcommand support)
- Decided on Faraday for HTTP (consistency with Ragify)
- Created Workspace class for path sandboxing (cleaner than utility functions)
- Added --skip-health-check flag for testing without Ollama
- Added --verbose and --quiet flags early
- Transcript includes metadata (workspace_root, model, ollama_url)
- schemas.rb deferred to Day 1 (will define tool-call JSON schema there)

---

## Day 1: Ollama Client + Native Tool Calling [COMPLETE]

Goal:
- Make reliable local model calls using Ollama's native tool calling

IMPLEMENTATION NOTE (2026-02-01):
- Originally planned custom JSON schema approach
- CHANGED to use Ollama's native tool calling (per https://docs.ollama.com/capabilities/tool-calling)
- This is more reliable as models are trained for this format

Model Recommendations:
- Primary: qwen2.5-coder:7b (excellent structured output, good at code)
- Alternative: mistral:7b-instruct (reliable JSON, broader knowledge)
- Avoid: llama2 variants (weaker at strict JSON)

Tasks:
- [x] Implement Ollama client:
  - [x] chat(messages:, tools:, options:) -> ParsedResponse
  - [x] Use temperature: 0.1 for tool calls (near-deterministic)
  - [x] Pass tools in Ollama's native format
- [x] Define tool schemas (ollama/tool_schema.rb):
  - [x] All tools in Ollama's native JSON Schema format
  - [x] read_file, replace_lines, apply_patch, create_file, search_code
  - [x] task_complete, task_blocked (for agent signaling)
- [x] Implement response parser (ollama/response_parser.rb):
  - [x] Parse tool_calls from Ollama response
  - [x] Extract content and thinking fields
  - [x] Handle arguments as hash or JSON string
- [x] Extract completion criteria from first response:
  - [x] Look for explicit "completion criteria:" patterns
  - [x] Store in transcript metadata
- [x] Add retry strategy:
  - [x] chat_with_retry method
  - [x] Re-prompt if response has no tool calls and no meaningful content
  - [x] max 2 retries per turn
- [x] Add helper methods:
  - [x] Client.tool_result_message(tool_name:, result:)
  - [x] Client.assistant_message(content:, tool_calls:)
- [x] Add tests:
  - [x] tool_schema_spec.rb - schema validation
  - [x] response_parser_spec.rb - parsing logic
  - [x] client_spec.rb - API calls with webmock
- [ ] Validate unknown tools: DEFERRED TO DAY 2
  - Moved to Day 2 when tools/registry.rb is created
  - Tool validation will happen at execution time, not parse time

Deliverable:
- [x] CLI can call Ollama and parse tool call responses
- [x] Agent loop updated to use real Ollama calls
- [x] Completion criteria extracted and stored in transcript

NOTES from Day 1:
- Used Ollama's native tool calling instead of custom JSON format
- Tools defined in tool_schema.rb in Ollama's expected format
- Response parser handles tool_calls array from Ollama
- Added webmock dependency for testing HTTP calls
- Unknown tool validation deferred to Day 2 (will be in tools/registry.rb)
- Agent loop now makes real Ollama calls (but doesn't execute tools yet)

---

## Day 2: Tools - read_file + replace_lines + apply_patch + create_file [NOT STARTED]

Goal:
- Implement safe file IO tools with sandboxing
- Provide a spectrum from simple (replace_lines) to precise (apply_patch)
- Add tool validation (transferred from Day 1)

Tools (in order of simplicity):
1. read_file(path, start_line=nil, end_line=nil)
2. replace_lines(path, start_line, end_line, new_content) - easiest for models
3. apply_patch(path, unified_diff) - most precise, but harder for models
4. create_file(path, content) - new files only

Tasks:
- [ ] Create tools/registry.rb:
  - [ ] Register all available tools
  - [ ] Lookup tool by name
  - [ ] Validate tool calls (reject unknown tools) <-- TRANSFERRED FROM DAY 1
- [ ] Create tools/base.rb:
  - [ ] Common error handling pattern
  - [ ] Workspace integration
- [ ] read_file:
  - [ ] enforce workspace sandbox
  - [ ] return content with line numbers (format: "  1: line content")
  - [ ] support line range to reduce context size
- [ ] replace_lines (PRIMARY edit tool):
  - [ ] replace lines start_line through end_line (inclusive) with new_content
  - [ ] validate line numbers exist
  - [ ] atomic write (temp file + rename)
  - [ ] return before/after snippet for verification
  - [ ] This is the "easy mode" - models handle it well
- [ ] apply_patch (ADVANCED edit tool):
  - [ ] accept unified diff text
  - [ ] use diff-lcs for validation
  - [ ] validate patch applies cleanly (context lines must match)
  - [ ] reject partial applies
  - [ ] atomic write (temp file + rename)
  - [ ] return success + summary (hunks applied)
  - [ ] Fallback guidance: if patch fails, suggest replace_lines instead
- [ ] create_file:
  - [ ] only succeeds if file does NOT exist (prevents accidental overwrites)
  - [ ] for modifying existing files, use replace_lines or apply_patch
  - [ ] enforce workspace sandbox
  - [ ] create parent directories if needed
- [ ] Add unit tests for tools with temp directories

Deliverable:
- Agent can read files, create new files, and edit via line replacement or patch.
- replace_lines works reliably; apply_patch available for precision edits.

NOTES for Day 2:
- Workspace class already handles sandbox enforcement - tools just call workspace.resolve_path()
- Tool schemas already defined in ollama/tool_schema.rb
- Add tools/registry.rb for tool lookup and validation

---

## Day 3: Agent Loop MVP-0 (do -> retrieve -> act -> stop) [NOT STARTED]

Goal:
- Create a tight loop that iterates tool usage and editing
- Manage context window to prevent overflow

Loop outline:
1. Build prompt with:
   - user request
   - retrieved code snippets (stub if not integrated yet)
   - tool list + schema
   - context budget tracking
2. Model returns actions
3. Execute actions in order
4. Append results to transcript
5. Repeat until stop

Tasks:
- [ ] Agent::Loop:
  - [ ] max_iterations (default: 20)
  - [ ] detect no-progress (same edit repeated / no file changes for N loops)
  - [ ] stop on repeated tool failures (3 consecutive failures)
- [ ] PromptBuilder:
  - [ ] include "Completion Criteria" requirement early
  - [ ] include "Return JSON only" rule
  - [ ] include tool schemas with examples
- [ ] ContextManager (context window management):
  - [ ] Track approximate token count (chars / 4 as rough estimate)
  - [ ] Set context budget (default: 6000 tokens for 8k model, configurable)
  - [ ] Truncation strategies:
    - [ ] Summarize old tool results (keep last 3 full, summarize earlier)
    - [ ] Truncate large file reads (show first/last N lines with "[...truncated...]")
    - [ ] Drop search results beyond top K when re-searching
  - [ ] Always preserve: system prompt, user request, completion criteria, last 2 turns
- [ ] Transcript:
  - [ ] store every model response + tool call + tool output + edits applied
  - [ ] include token estimates per turn

Deliverable:
- `camp_agent do "make small change"` can complete a simple edit reliably.
- Long sessions don't overflow context window.

NOTES for Day 3:
- Agent::Loop stub already exists - expand it
- Transcript already records steps - enhance with token estimates
- Config already has max_iterations and context_budget

---

## Day 4: Ragify Integration (search_code tool) + UX Polish [NOT STARTED]

Goal:
- Add retrieval via Ragify as a tool the agent can call

Ragify CLI Interface (confirmed):
```bash
ragify search "<query>" --format json --quiet --limit 10
ragify search "<query>" --text  # fallback when Ollama unavailable
```

Available flags:
- --format json (required for parsing)
- --quiet (suppress progress output)
- --limit N (default 5)
- --type TYPE (method, class, module, constant)
- --path PATTERN (filter by file path)
- --text (text-only search, no embeddings needed)

Tasks:
- [ ] Implement Tools::SearchCode:
  - [ ] enforce workspace root (run ragify in that directory)
  - [ ] shell out: `ragify search "#{query}" --format json --quiet --limit #{limit}`
  - [ ] parse JSON response into structured results:
    - [ ] file path
    - [ ] line range (start_line, end_line)
    - [ ] snippet content
    - [ ] score (if present)
    - [ ] type (method/class/etc)
  - [ ] Handle ragify not installed: clear error message
  - [ ] Handle ragify not initialized: suggest `ragify init && ragify index`
  - [ ] Fallback: if ragify search fails, try with --text flag
- [ ] Add tool to registry and prompt
- [ ] Add CLI UX flags:
  - [x] --model MODEL (override default) <-- Already done in Day 0
  - [ ] --max-iterations N (override default 20)
  - [x] --quiet (minimal output) <-- Already done in Day 0
  - [x] --verbose (show each tool call) <-- Already done in Day 0
  - [ ] --transcript-path PATH (custom location)
  - [ ] --context-budget N (token limit, default 6000)

Deliverable:
- Agent can ask for code context and use it to drive edits.
- Clear errors when ragify not available.

NOTES for Day 4:
- Some CLI flags already implemented in Day 0
- ragify/ directory created but empty

---

## Day 5: Stop Conditions + Completion Criteria Contract [NOT STARTED]

Goal:
- Make "done" predictable and prevent infinite loops

Rules:
- Agent must output "completion_criteria" in the first response.
- Agent must declare when criteria are met.

Stop conditions (checked in order):
1. completion_criteria_met == true (agent-declared success)
2. agent declares "blocked" or "cannot_complete" (agent-declared failure)
3. max_iterations reached (hard limit)
4. no_progress_count >= 3 (no file changes for 3 consecutive loops)
5. consecutive_failures >= 3 (tool errors)
6. context_overflow (context budget exceeded even after truncation)

Tasks:
- [ ] Implement StopConditions module:
  - [ ] Each condition returns { stop: bool, reason: string }
  - [ ] Priority order matters (success before failure before limits)
- [ ] Add transcript summary at end:
  - [ ] stop_reason
  - [ ] files_changed (list)
  - [ ] total_edits (count)
  - [ ] criteria_stated (from first response)
  - [ ] criteria_met (true/false)
  - [ ] iterations_used
  - [ ] approximate_tokens_used
- [ ] CLI exit codes:
  - [ ] 0: completion_criteria_met
  - [ ] 1: agent declared blocked/cannot_complete
  - [ ] 2: limits reached (iterations, no-progress, failures)
  - [ ] 3: infrastructure error (Ollama down, etc.)

Deliverable:
- Runs end deterministically with clear reasons.
- Exit codes enable scripting.

NOTES for Day 5:
- Exit code 3 for Ollama errors already implemented in CLI
- Transcript.complete() already accepts status/reason - enhance

---

## Day 6: Tests + Golden Transcripts + Packaging [NOT STARTED]

Goal:
- Make the project shippable and debuggable

Tasks:
- [ ] RSpec coverage for:
  - [x] sandbox path enforcement (attempts to escape blocked) <-- Done in Day 0
  - [x] tool schema validation <-- Done in Day 1
  - [x] response parser <-- Done in Day 1
  - [x] ollama client (with webmock) <-- Done in Day 1
  - [ ] replace_lines success/failure cases
  - [ ] apply_patch success/failure cases (context mismatch, etc.)
  - [ ] create_file blocks overwrites
  - [ ] loop stop conditions (each type)
  - [ ] context truncation behavior
- [ ] Golden transcripts:
  - [ ] Store 3-5 example transcripts in spec/fixtures/transcripts/
  - [ ] Test that transcript schema is stable
  - [ ] Include: simple edit, multi-file edit, search-then-edit, failure case
- [ ] Integration test (optional, slow):
  - [ ] Requires Ollama running
  - [ ] Tag with :ollama_required
  - [ ] Simple end-to-end: "add a comment to line 1 of file X"
- [ ] Gem packaging:
  - [ ] gem build camp_agent.gemspec works
  - [ ] gem install ./camp_agent-0.1.0.gem works
  - [ ] camp_agent do "test" runs after install

Deliverable:
- A test suite that catches regressions in tool execution and loop control.

NOTES for Day 6:
- workspace_spec.rb already tests sandbox enforcement
- config_spec.rb and transcript_spec.rb already exist
- Day 1 added comprehensive tests for Ollama client and response parser

---

## Day 7: MVP-1 Clarify -> approve -> act handshake [NOT STARTED]

Goal:
- Add a minimal clarification phase without overbuilding planning/DAG

Flow:
- camp_agent do "<request>" runs "clarify mode" first:
  - Agent outputs:
    - interpretation: what it understands the task to be
    - assumptions: any assumptions it's making
    - completion_criteria: explicit success criteria
    - planned_approach: high-level steps (not a DAG, just prose)
- User replies:
  - "go" or "approve" or just Enter: begin edits
  - Corrections: update clarification and re-confirm
  - "quit" or Ctrl-C: abort

Tasks:
- [ ] Implement clarify mode:
  - [ ] Separate prompt template for clarification (no tools, just analysis)
  - [ ] Parse structured clarification response
  - [ ] Display formatted to user
- [ ] Implement interactive session:
  - [ ] TTY detection (skip if not interactive, use --yes flag)
  - [ ] Simple readline loop for corrections
  - [ ] Store final clarified request in transcript
- [ ] Add --yes flag:
  - [ ] Skip clarification, go straight to execution
  - [ ] For scripting / confident users
- [ ] Keep it lightweight:
  - [ ] No EARS framework yet
  - [ ] No DAG/task decomposition yet
  - [ ] Just natural language back-and-forth

Deliverable:
- Simple back-and-forth to reduce wrong-direction edits.
- --yes flag for power users who want to skip.

---

## Phase 2: Stretch Goals (Post-MVP)

These are ideas validated during MVP development. Only pursue after MVP-1 is stable.

### 2.1 Run Command Tool (Guarded)
- Add run_command(command, timeout_seconds) tool
- Allowlist approach: only pre-approved commands (e.g., rspec, rubocop, rake test)
- Configurable in .camp_agent/config.yml:
  ```yaml
  allowed_commands:
    - rspec
    - "bundle exec rspec"
    - rubocop
  ```
- Capture stdout/stderr, truncate if huge
- Agent can run tests and see results

### 2.2 Model Routing (Planner vs Coder)
- Use a smaller/faster model for clarification and planning
- Use a larger/better model for actual code edits
- Configurable:
  ```yaml
  models:
    planner: qwen2.5:3b
    coder: qwen2.5-coder:7b
  ```

### 2.3 Persistent Project Profile
- .camp_agent/config.yml with project-specific settings:
  ```yaml
  denylist:
    - "**/*.secret"
    - config/credentials.yml.enc
  test_command: "bundle exec rspec"
  format_command: "bundle exec rubocop -a"
  context_budget: 8000
  model: qwen2.5-coder:14b
  ```

### 2.4 Incremental Retrieval Improvements
- Cache ragify search results within a session
- Batch multiple searches if agent requests several in one turn
- Pre-warm search with user request keywords before first model call

### 2.5 Task Decomposition (Light DAG)
- Only if clarify phase proves insufficient
- Agent breaks task into subtasks
- User approves subtask list
- Agent executes sequentially
- Still no parallel execution or complex dependencies

### 2.6 Conversation Mode
- camp_agent chat: ongoing session where user can give follow-up instructions
- Maintains context across multiple "do" operations
- Exit with "done" or Ctrl-D

---

## Notes / Defaults

Model defaults:
- Primary: qwen2.5-coder:7b (best balance of speed and tool-calling reliability)
- Temperature: 0.1 (near-deterministic for tool calls)
- Format: Native tool calling (Ollama handles structured output)

Context budget defaults:
- 6000 tokens for 8k context models
- 12000 tokens for 16k+ context models
- Configurable via --context-budget or config file

File size limits (implement if needed):
- Max file read: 500 lines (truncate with "[...N lines truncated...]")
- Max patch size: 200 lines changed
- These are soft limits; can be overridden in config

Ragify requirements:
- Ragify must be installed and available in PATH
- Project must have been indexed: ragify init && ragify index
- Agent will suggest these commands if ragify search fails