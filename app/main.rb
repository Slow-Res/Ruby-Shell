require 'shellwords'

def handle_interrupt
  Signal.trap("INT") do
    $stdout.print("\nAre you sure you want to exit? (y/n) ")
    $stdout.flush
    begin
      command = gets()
      if command&.chomp&.downcase == 'y'
        puts "Exiting..."
        exit
      else
        puts "Resuming..."
        $stdout.write("$ ")
        $stdout.flush
      end
    rescue
      puts "\nExiting..."
      exit
    end
  end
end

BUILTINS = {
  "exit" => ->(code = 0) { exit(code.to_i) },
  "echo" => ->(*args) { puts args.join(" ") },
  "pwd" => -> { $stdout.puts "#{Dir.pwd}" },
  "cd" => ->(path = '.'){ Dir.chdir(path.gsub('~', ENV['HOME'])) rescue $stderr.puts("cd: #{path}: No such file or directory") },
  "type" => ->(cmd = nil) { type(cmd) }
}

def find_executable(cmd)
  ENV['PATH'].split(File::PATH_SEPARATOR)
             .map { |dir| File.join(dir, cmd) }
             .find { |path| File.executable?(path) && !File.directory?(path) }
end

def type(cmd = nil)
  return if cmd.nil?

  if BUILTINS.key?(cmd)
    $stdout.puts "#{cmd} is a shell builtin"
  elsif(path = find_executable(cmd)) 
    $stdout.puts "#{cmd} is #{path}"
  else
    $stderr.puts("#{cmd}: not found")
  end
end

def parse_input(input)
  return ["", []] if input.nil? || input.strip.empty?

  tokens = input.shellsplit
  command = tokens.first || ''
  args = tokens[1..-1] || []
  [command, args]
end

def extract_redirect(command)
  regex = /
    \A
    (.*?)                    # left side (non-greedy)
    \s*
    (?<!>)(\d+)?(>>|>)(?!>)  # fd + operator
    \s*
    (\S+)                    # right side (target)
    \z
  /x

  match = command.match(regex)
  return nil unless match

  left, fd_str, op, right = match.captures

  {
    left: left.rstrip,
    fd: fd_str ? fd_str.to_i : 1,
    type: op == '>>' ? :append : :overwrite,
    right: right
  }
end

def execute(input )
  command, args = parse_input(input)
  return '' if command.nil? || command.empty?

  command_runner = BUILTINS[command]

  if command_runner
    command_runner.call(*args)
  elsif find_executable(command)
    system(command, *args)
  else
    $stderr.puts("#{command}: command not found")
  end
end

def start_repl
  loop do
    $stdout.write('$ ')
    $stdout.flush

    input = $stdin.gets
    exit if input.nil?

    input = input.chomp
    next if input.nil? || input.empty?

    redirect = extract_redirect(input)
    if redirect
      file = File.open(redirect[:right], redirect[:type] == :append ? 'a' : 'w')

      case redirect[:fd]
      when 1
        original = $stdout.dup
        $stdout.reopen(file)
      when 2
        original = $stderr.dup
        $stderr.reopen(file)
      end

      execute(redirect[:left])
      case redirect[:fd]
      when 1
        $stdout.reopen(original)
        original.close
      when 2
        $stderr.reopen(original)
        original.close
      end

      file.close
    else
      execute(input)
    end
  end
end

def main
  handle_interrupt
  start_repl
end

main