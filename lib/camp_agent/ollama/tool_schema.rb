# frozen_string_literal: true

module CampAgent
  module Ollama
    # Defines tool schemas in Ollama's native tool calling format.
    # Tools are defined here but implemented in Day 2 (tools/ directory).
    module ToolSchema
      # All available tools for the agent
      # Note: Tool validation is deferred to Day 2 when tools are implemented
      TOOLS = [
        {
          type: 'function',
          function: {
            name: 'read_file',
            description: 'Read the contents of a file. Returns the file content with line numbers. ' \
                         'Use start_line and end_line to read a specific range of lines.',
            parameters: {
              type: 'object',
              required: ['path'],
              properties: {
                path: {
                  type: 'string',
                  description: 'The path to the file to read (relative to workspace root)'
                },
                start_line: {
                  type: 'integer',
                  description: 'Optional starting line number (1-indexed)'
                },
                end_line: {
                  type: 'integer',
                  description: 'Optional ending line number (inclusive)'
                }
              }
            }
          }
        },
        {
          type: 'function',
          function: {
            name: 'replace_lines',
            description: 'Replace a range of lines in a file with new content. ' \
                         'This is the primary tool for editing existing files. ' \
                         'Lines are 1-indexed and the range is inclusive.',
            parameters: {
              type: 'object',
              required: %w[path start_line end_line new_content],
              properties: {
                path: {
                  type: 'string',
                  description: 'The path to the file to edit (relative to workspace root)'
                },
                start_line: {
                  type: 'integer',
                  description: 'The first line to replace (1-indexed)'
                },
                end_line: {
                  type: 'integer',
                  description: 'The last line to replace (inclusive)'
                },
                new_content: {
                  type: 'string',
                  description: 'The new content to insert (replaces the specified lines)'
                }
              }
            }
          }
        },
        {
          type: 'function',
          function: {
            name: 'apply_patch',
            description: 'Apply a unified diff patch to a file. Use this for precise, ' \
                         'multi-hunk edits. The patch must include context lines that match ' \
                         'the current file content. If the patch fails, consider using replace_lines instead.',
            parameters: {
              type: 'object',
              required: %w[path patch],
              properties: {
                path: {
                  type: 'string',
                  description: 'The path to the file to patch (relative to workspace root)'
                },
                patch: {
                  type: 'string',
                  description: 'The unified diff patch to apply'
                }
              }
            }
          }
        },
        {
          type: 'function',
          function: {
            name: 'create_file',
            description: 'Create a new file with the given content. ' \
                         'This will fail if the file already exists - use replace_lines or apply_patch ' \
                         'to modify existing files. Parent directories will be created if needed.',
            parameters: {
              type: 'object',
              required: %w[path content],
              properties: {
                path: {
                  type: 'string',
                  description: 'The path for the new file (relative to workspace root)'
                },
                content: {
                  type: 'string',
                  description: 'The content to write to the file'
                }
              }
            }
          }
        },
        {
          type: 'function',
          function: {
            name: 'search_code',
            description: 'Search for code in the workspace using semantic search (via Ragify). ' \
                         'Returns relevant code snippets with file paths and line numbers.',
            parameters: {
              type: 'object',
              required: ['query'],
              properties: {
                query: {
                  type: 'string',
                  description: "The search query - describe what you're looking for"
                },
                limit: {
                  type: 'integer',
                  description: 'Maximum number of results to return (default: 5)'
                }
              }
            }
          }
        },
        {
          type: 'function',
          function: {
            name: 'task_complete',
            description: 'Signal that the task is complete and the completion criteria have been met. ' \
                         'Call this when you have finished the requested work.',
            parameters: {
              type: 'object',
              required: ['summary'],
              properties: {
                summary: {
                  type: 'string',
                  description: 'A brief summary of what was accomplished'
                },
                files_changed: {
                  type: 'array',
                  items: { type: 'string' },
                  description: 'List of files that were created or modified'
                }
              }
            }
          }
        },
        {
          type: 'function',
          function: {
            name: 'task_blocked',
            description: 'Signal that the task cannot be completed. ' \
                         'Call this when you encounter an insurmountable obstacle.',
            parameters: {
              type: 'object',
              required: ['reason'],
              properties: {
                reason: {
                  type: 'string',
                  description: 'Explanation of why the task cannot be completed'
                }
              }
            }
          }
        }
      ].freeze

      # Tool names for quick lookup
      TOOL_NAMES = TOOLS.map { |t| t[:function][:name] }.freeze

      class << self
        # Get all tool definitions for Ollama API
        def all
          TOOLS
        end

        # Get a specific tool definition by name
        def find(name)
          TOOLS.find { |t| t[:function][:name] == name }
        end

        # Check if a tool name is valid
        def valid_tool?(name)
          TOOL_NAMES.include?(name)
        end

        # Get just the tool names
        def names
          TOOL_NAMES
        end
      end
    end
  end
end
