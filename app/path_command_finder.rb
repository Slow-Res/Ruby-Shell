require 'singleton'
require_relative 'path_command_info'

# Singleton that discovers all executable commands in PATH directories
class PathCommandFinder
  include Singleton

  def initialize
    @path_commands = nil
  end

  # Returns/builds command list
  def commands
    @path_commands ||= build_commands
  end

  private

  def build_commands
    results = {}
    
    ENV['PATH'].split(File::PATH_SEPARATOR).each do |path|
      next unless Dir.exist?(path)
      
      begin
        search_commands(results, path)
      rescue Errno::EACCES, Errno::ENOENT
        # Skip directories we can't access
        next
      end
    end
    
    results.values
  end

  def search_commands(results, path)
    Dir.entries(path).each do |entry|
      next if entry == '.' || entry == '..'
      
      full_path = File.join(path, entry)
      
      if File.file?(full_path) && File.executable?(full_path)
        # Keep shorter path if duplicate names
        if !results.key?(entry) || full_path.length < results[entry].path.length
          results[entry] = PathCommandInfo.new(name: entry, path: full_path)
        end
      end
    end
  end
end
