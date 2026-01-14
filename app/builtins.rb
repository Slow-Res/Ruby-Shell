require_relative 'builtin_error'
require_relative 'history_tracker'
require_relative 'path_command_finder'
require_relative 'utils'

# Implements all built-in shell commands as class methods
class BuiltIns
  ARG_SEP = ' '
  TERMINATE_SIGNAL = -1
  AVAILABLE_CMDS = %w[echo exit pwd cd type history].freeze

  @@current_dir = Dir.pwd

  # Joins args with spaces, returns with newline
  def self.echo(args)
    args.join(ARG_SEP) + "\n"
  end

  # Returns TERMINATE_SIGNAL to exit shell
  def self.exit(_args)
    TERMINATE_SIGNAL
  end

  # Returns current directory with newline
  def self.pwd(_args)
    @@current_dir + "\n"
  end

  # Changes directory, raises BuiltInError if invalid
  def self.cd(args)
    path = args.first || '.'
    path = path.gsub('~', ENV['HOME']) if path.include?('~')
    
    absolute_path = Utils.get_absolute_path(@@current_dir, path)
    
    if Dir.exist?(absolute_path)
      @@current_dir = absolute_path
      Dir.chdir(@@current_dir)
    else
      raise BuiltInError, "cd: #{path}: No such file or directory"
    end
    
    nil
  end

  # Manages history: -r read, -w write, -a append, or format with limit
  def self.history(args)
    history_tracker = HistoryTracker.instance
    
    if args.empty?
      history_tracker.format + "\n"
    elsif args[0] == '-r' && args[1]
      history_tracker.append_from_file(args[1])
      nil
    elsif args[0] == '-w' && args[1]
      history_tracker.write_to_file(args[1])
      nil
    elsif args[0] == '-a' && args[1]
      history_tracker.append_to_file(args[1])
      nil
    else
      history_tracker.format(args.first) + "\n"
    end
  end

  # Checks if command is builtin or in PATH
  def self.type(args)
    cmd = args.first
    return "type: missing command name\n" if cmd.nil?
    
    if AVAILABLE_CMDS.include?(cmd)
      "#{cmd} is a shell builtin\n"
    else
      path_cmd = PathCommandFinder.instance.commands.find { |c| c.name == cmd }
      if path_cmd
        "#{cmd} is #{path_cmd.path}\n"
      else
        raise BuiltInError, "#{cmd}: not found"
      end
    end
  end
end
