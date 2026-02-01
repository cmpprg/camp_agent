# Camp Agent

A local-only CLI agent that can understand requests, retrieve code context via Ragify, and use tools (read/write/patch) to modify files in your codebase.

## Requirements

- Ruby >= 3.0
- [Ollama](https://ollama.ai/) running locally
- [Ragify](https://github.com/ragify/ragify) (optional, for code search)

## Installation

```bash
gem install camp_agent
```

Or build from source:

```bash
gem build camp_agent.gemspec
gem install camp_agent-0.1.0.gem
```

## Usage

Make sure Ollama is running:

```bash
ollama serve
```

Pull the recommended model:

```bash
ollama pull qwen2.5-coder:7b
```

Then run the agent:

```bash
camp_agent do "add a comment explaining the purpose of the main function"
```

## How It Works

1. You provide a request via the CLI
2. The agent retrieves relevant code context (via Ragify if available)
3. The agent uses tools (read_file, replace_lines, apply_patch, create_file) to modify your codebase
4. Changes are made directly to files - review with `git diff` before committing

## Configuration

Create `.camp_agent/config.yml` in your project root (optional):

```yaml
ollama_url: http://localhost:11434
model: qwen2.5-coder:7b
```

## Transcripts

All agent sessions are logged to `.camp_agent/transcripts/` for debugging and review.

## License

MIT License - see [LICENSE.txt](LICENSE.txt)
