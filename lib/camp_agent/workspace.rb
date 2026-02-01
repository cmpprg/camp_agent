# frozen_string_literal: true

module CampAgent
  class Workspace
    attr_reader :root, :config

    def initialize(config)
      @config = config
      @root = config.workspace_root
    end

    # Resolve a path to an absolute path within the workspace.
    # Raises WorkspaceError if the path escapes the workspace or matches denylist.
    def resolve_path(path)
      # Handle both absolute and relative paths
      absolute = if path.start_with?("/")
                   File.expand_path(path)
                 else
                   File.expand_path(path, @root)
                 end

      # Security check: ensure path is under workspace root
      unless path_under_root?(absolute)
        raise WorkspaceError, "Path '#{path}' is outside workspace root '#{@root}'"
      end

      # Check against denylist
      if denied?(absolute)
        raise WorkspaceError, "Path '#{path}' matches denylist pattern"
      end

      absolute
    end

    # Check if a path is safe without raising
    def safe_path?(path)
      resolve_path(path)
      true
    rescue WorkspaceError
      false
    end

    # Get relative path from workspace root
    def relative_path(absolute_path)
      Pathname.new(absolute_path).relative_path_from(Pathname.new(@root)).to_s
    end

    private

    def path_under_root?(absolute_path)
      # Normalize both paths and check prefix
      normalized_path = File.expand_path(absolute_path)
      normalized_root = File.expand_path(@root)

      # Ensure the path starts with the root (with proper boundary)
      normalized_path.start_with?(normalized_root + "/") || normalized_path == normalized_root
    end

    def denied?(absolute_path)
      relative = relative_path(absolute_path)

      config.denylist_patterns.any? do |pattern|
        if pattern.end_with?("/")
          # Directory pattern: check if path starts with it or contains it as a component
          dir_pattern = pattern.chomp("/")
          relative.start_with?(dir_pattern + "/") ||
            relative.split("/").include?(dir_pattern)
        elsif pattern.include?("*")
          # Glob pattern
          File.fnmatch?(pattern, relative, File::FNM_PATHNAME)
        else
          # Exact match or suffix match
          relative == pattern || relative.end_with?("/" + pattern)
        end
      end
    end
  end
end
