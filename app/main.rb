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
  command = tokens.first || ""
  args = tokens[1..-1] || []
  [command, args]
end

def start_repl
  loop do
    $stdout.write("$ ")
    $stdout.flush

    input = $stdin.gets
    exit if input.nil?

    input = input.chomp
    next if input.nil? || input.empty?

    command, args = parse_input(input)

    next if command.nil? || command.empty?

    command_runner = BUILTINS[command]

    if command_runner
      command_runner.call(*args)
    elsif path = find_executable(command)
      system(command, *args)
    else
      $stderr.puts("#{command}: command not found")
    end
  end
end

def main
  handle_interrupt
  start_repl
end

main