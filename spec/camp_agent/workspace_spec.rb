# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'

RSpec.describe CampAgent::Workspace do
  let(:workspace_root) { Dir.mktmpdir('camp_agent_test') }
  let(:config) { CampAgent::Config.new(workspace_root: workspace_root) }
  let(:workspace) { described_class.new(config) }

  after do
    FileUtils.rm_rf(workspace_root)
  end

  describe '#resolve_path' do
    context 'with valid paths' do
      it 'resolves relative paths within workspace' do
        result = workspace.resolve_path('lib/foo.rb')
        expect(result).to eq(File.join(workspace_root, 'lib/foo.rb'))
      end

      it 'resolves absolute paths within workspace' do
        absolute = File.join(workspace_root, 'lib/bar.rb')
        result = workspace.resolve_path(absolute)
        expect(result).to eq(absolute)
      end

      it 'resolves paths with . and ..' do
        result = workspace.resolve_path('lib/../lib/foo.rb')
        expect(result).to eq(File.join(workspace_root, 'lib/foo.rb'))
      end
    end

    context 'with paths escaping workspace' do
      it 'raises error for parent directory escape' do
        expect do
          workspace.resolve_path('../outside.rb')
        end.to raise_error(CampAgent::WorkspaceError, /outside workspace root/)
      end

      it 'raises error for absolute path outside workspace' do
        expect do
          workspace.resolve_path('/etc/passwd')
        end.to raise_error(CampAgent::WorkspaceError, /outside workspace root/)
      end

      it 'raises error for tricky escape attempts' do
        expect do
          workspace.resolve_path('lib/../../outside.rb')
        end.to raise_error(CampAgent::WorkspaceError, /outside workspace root/)
      end
    end

    context 'with denied paths' do
      it 'raises error for .git directory' do
        expect do
          workspace.resolve_path('.git/config')
        end.to raise_error(CampAgent::WorkspaceError, /denylist/)
      end

      it 'raises error for node_modules' do
        expect do
          workspace.resolve_path('node_modules/some-package/index.js')
        end.to raise_error(CampAgent::WorkspaceError, /denylist/)
      end

      it 'raises error for .camp_agent directory' do
        expect do
          workspace.resolve_path('.camp_agent/transcripts/run.json')
        end.to raise_error(CampAgent::WorkspaceError, /denylist/)
      end

      it 'raises error for secret files' do
        expect do
          workspace.resolve_path('config/api.secret')
        end.to raise_error(CampAgent::WorkspaceError, /denylist/)
      end
    end
  end

  describe '#safe_path?' do
    it 'returns true for valid paths' do
      expect(workspace.safe_path?('lib/foo.rb')).to be true
    end

    it 'returns false for paths escaping workspace' do
      expect(workspace.safe_path?('../outside.rb')).to be false
    end

    it 'returns false for denied paths' do
      expect(workspace.safe_path?('.git/config')).to be false
    end
  end

  describe '#relative_path' do
    it 'returns path relative to workspace root' do
      absolute = File.join(workspace_root, 'lib/foo.rb')
      expect(workspace.relative_path(absolute)).to eq('lib/foo.rb')
    end
  end
end
