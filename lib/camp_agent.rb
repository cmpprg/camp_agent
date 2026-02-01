# frozen_string_literal: true

require_relative 'camp_agent/version'
require_relative 'camp_agent/config'
require_relative 'camp_agent/workspace'
require_relative 'camp_agent/ollama/health_check'
require_relative 'camp_agent/ollama/client'
require_relative 'camp_agent/ollama/tool_schema'
require_relative 'camp_agent/ollama/response_parser'
require_relative 'camp_agent/agent/transcript'
require_relative 'camp_agent/agent/loop'
require_relative 'camp_agent/cli'

module CampAgent
  class Error < StandardError; end
  class WorkspaceError < Error; end
  class OllamaError < Error; end
  class ConfigError < Error; end
  class ToolCallError < Error; end
end
