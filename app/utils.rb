# Utility class for path manipulation
class Utils
  # Resolves relative path to absolute path
  # @param current_dir [String] the current working directory
  # @param directives [String] the path directives (relative or absolute)
  # @return [String] the absolute path
  def self.get_absolute_path(current_dir, directives)
    return directives if directives.start_with?('/')
    
    if directives.start_with?('~')
      return File.expand_path(directives)
    end
    
    if directives.start_with?('..')
      parent = File.dirname(current_dir)
      remaining = directives.sub(/^\.\.\//, '')
      return remaining.empty? ? parent : File.join(parent, remaining)
    end
    
    if directives.start_with?('./')
      remaining = directives.sub(/^\.\//, '')
      return File.join(current_dir, remaining)
    end
    
    File.join(current_dir, directives)
  end
end
