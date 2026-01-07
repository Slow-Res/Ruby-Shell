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
  i = 0
  n = input.size

  i += 1 while i < n && input[i] == ' '

  command = ""
  while i < n && input[i] != ' '
    command += input[i]
    i += 1
  end

  args = []

  while i < n
    i += 1 while i < n && input[i] == ' '
    break if i >= n

    current = ""

    while i < n && input[i] != ' '
      case input[i]
      when "'"
        i += 1
        while i < n && input[i] != "'"
          current += input[i]
          i += 1
        end
        i += 1 if i < n
      when '"'
        i += 1
        while i < n && input[i] != '"'
          if input[i] == "\\" && i + 1 < n
            next_char = input[i+1]
            if next_char == '"' || next_char == '\\' || next_char == '$' || next_char == '`'
              current += next_char
              i += 2
            else
              current += input[i]
              i += 1
            end
          else
            current += input[i]
            i += 1
          end
        end
        i += 1 if i < n
      when '\\'
        if i + 1 < n && input[i+1] != ' '
          current += input[i+1]
          i += 2
        else
          current += input[i]
          i += 1
        end
      else
        current += input[i]
        i += 1
      end
    end

    args << current unless current.empty?
  end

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