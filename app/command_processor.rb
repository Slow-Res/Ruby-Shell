require_relative 'builtins'
require_relative 'builtin_error'
require_relative 'path_command_finder'
require_relative 'pipe_context'
require_relative 'utils'

# Orchestrates command execution, handling both built-in and external commands, with pipe and redirection support
class CommandProcessor
  def initialize(command_infos)
    @command_infos = command_infos
    @threads = []
  end

  # Executes all commands in pipe chain
  def execute
    return nil if @command_infos.empty? || @command_infos.first.nil?
    
    pipe_contexts = build_pipe_contexts
    
    result = nil
    @command_infos.each_with_index do |cmd_info, index|
      pipe_context = pipe_contexts[index]
      @threads << pipe_context.start_pipelining
      result = execute_command(cmd_info, pipe_context)
      
      # Exit early if terminate signal received
      return result if result == BuiltIns::TERMINATE_SIGNAL
    end
    
    @threads.each(&:join)
    result
  end

  # Creates PipeContext for each command
  def build_pipe_contexts
    contexts = []
    
    @command_infos.each do |cmd_info|
      out_file = cmd_info.write_to == :stdout ? nil : File.open(cmd_info.write_to, cmd_info.write_mode == :append ? 'a' : 'w')
      err_file = cmd_info.error_to == :stderr ? nil : File.open(cmd_info.error_to, cmd_info.write_mode == :append ? 'a' : 'w')
      
      contexts << PipeContext.new(out_file: out_file, err_file: err_file)
    end
    
    # Connect pipes
    contexts.each_with_index do |context, index|
      next if index == contexts.length - 1
      context.set_pipe_redirection(contexts[index + 1])
    end
    
    contexts
  end

  # Routes to built-in or PATH execution
  def execute_command(cmd_info, pipe_context)
    if BuiltIns.respond_to?(cmd_info.command.to_sym)
      execute_built_in(cmd_info, pipe_context)
    else
      execute_from_path(cmd_info, pipe_context)
    end
  end

  private

  # Executes built-in command
  def execute_built_in(cmd_info, pipe_context)
    output = BuiltIns.send(cmd_info.command.to_sym, cmd_info.args)
    
    if output.is_a?(String)
      pipe_context.out_writer.print(output)
    end
    
    pipe_context.close_writers
    output.is_a?(Integer) ? output : nil
  rescue BuiltInError => e
    pipe_context.err_writer.puts(e.message)
    pipe_context.close_writers
    nil
  end

  # Spawns external process
  def execute_from_path(cmd_info, pipe_context)
    path_cmd = PathCommandFinder.instance.commands.find { |c| c.name == cmd_info.command }
    
    if path_cmd.nil?
      pipe_context.err_writer.puts("#{cmd_info.command}: command not found")
      pipe_context.close_writers
      return nil
    end
    
    pid = spawn(
      path_cmd.path,
      *cmd_info.args,
      in: pipe_context.in_reader,
      out: pipe_context.out_writer,
      err: pipe_context.err_writer
    )
    
    pipe_context.close_writers
    Process.wait(pid)
    nil
  end
end
