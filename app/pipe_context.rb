# Manages I/O pipes and redirection for a single command in a pipe chain
class PipeContext
  attr_reader :in_reader, :in_writer, :out_reader, :out_writer, :err_reader, :err_writer
  attr_accessor :redirection_reader, :redirection_writer

  def initialize(out_file: nil, err_file: nil)
    @in_reader, @in_writer = IO.pipe
    @out_reader, @out_writer = IO.pipe
    @err_reader, @err_writer = IO.pipe
    
    @out_file = out_file
    @err_redirect = err_file || $stderr
    @redirection_writer = @out_file || $stdout
    @redirection_reader = nil
  end

  # Connects to next command's input
  def set_pipe_redirection(pipe_context)
    @redirection_reader = pipe_context.in_reader
    @redirection_writer = pipe_context.in_writer
  end

  # True if redirecting to file
  def redirecting_to_file?
    !@out_file.nil?
  end

  # Closes output and error writers
  def close_writers
    @out_writer.close
    @err_writer.close
  end

  # Starts async I/O thread
  def start_pipelining
    Thread.new do
      # Handle stdout
      while (line = @out_reader.gets)
        @redirection_writer.puts(line) if @redirection_writer
        @out_file.puts(line) if @out_file && @redirection_writer != @out_file
      end
      @out_reader.close
      
      # Handle stderr
      while (line = @err_reader.gets)
        @err_redirect.puts(line)
      end
      @err_reader.close
      
      # Close redirection writer if it's a pipe
      @redirection_writer.close if @redirection_writer.is_a?(IO) && @redirection_writer != $stdout
    end
  end
end
