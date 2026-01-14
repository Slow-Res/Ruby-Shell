require_relative 'builtin_error'

# Data class representing a parsed command with arguments and I/O redirection settings
class CommandInfo
  REDIRECTION_DIRECTIVES = ['>', '>>', '1>', '1>>', '&>', '&>>', '2>', '2>>'].freeze
  STD_ERROR_REDIRECT_CHARS = ['2', '&'].freeze

  attr_reader :command, :args, :write_to, :error_to, :write_mode

  def initialize(command:, arg_list:)
    @command = command
    @args, @write_to, @error_to, @write_mode = process_arg_list(arg_list)
  end

  private

  def process_arg_list(arg_list)
    args = []
    write_to = :stdout
    error_to = :stderr
    write_mode = :write
    
    i = 0
    while i < arg_list.length
      arg = arg_list[i]
      
      if REDIRECTION_DIRECTIVES.include?(arg)
        # Determine if this is stderr redirection
        is_stderr = STD_ERROR_REDIRECT_CHARS.any? { |char| arg.start_with?(char) }
        
        # Determine write mode (append or overwrite)
        write_mode = arg.include?('>>') ? :append : :write
        
        # Get target file (next argument)
        target_file = arg_list[i + 1]
        raise BuiltInError, "No file specified for redirection" if target_file.nil?
        
        if is_stderr
          error_to = target_file
        else
          write_to = target_file
        end
        
        # Skip the target file in next iteration
        i += 2
        next
      end
      
      args << arg
      i += 1
    end
    
    [args, write_to, error_to, write_mode]
  end
end
