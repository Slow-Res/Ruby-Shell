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
  tokens = []
  scanner = input.strip
  while !scanner.empty?
    # Skip leading spaces
    scanner = scanner.sub(/\A\s+/, '')
    break if scanner.empty?
    
    token = nil
    
    # Check for quoted tokens first
    case scanner[0]
    when "'"
      # Single-quoted
      pos = 1
      while pos < scanner.length
        if scanner[pos] == '\\' && pos + 1 < scanner.length && scanner[pos + 1] == "'"
          pos += 2
        elsif scanner[pos] == "'"
          token = scanner[1...pos]
          token.gsub!(/\\'/, "'")
          scanner = scanner[pos + 1..-1]
          break
        else
          pos += 1
        end
      end
      
      # If no closing quote found
      unless token
        token = scanner[1..-1].gsub(/\\'/, "'")
        scanner = ""
      end
      
    when '"'
      # Double-quoted  
      pos = 1
      while pos < scanner.length
        if scanner[pos] == '\\'
          pos += 2
        elsif scanner[pos] == '"'
          content = scanner[1...pos]
          # Process escapes
          content.gsub!(/\\./) do |match|
            case match[1]
            when 'n' then "\n"
            when 't' then "\t"
            when 'r' then "\r"
            when '\\', '"', '$', '`' then match[1]
            else match
            end
          end
          token = content
          scanner = scanner[pos + 1..-1]
          break
        else
          pos += 1
        end
      end
      
      # If no closing quote found
      unless token
        token = scanner[1..-1].gsub(/\\(.)/, '\1')
        scanner = ""
      end
      
    else
      # Unquoted - parse until space (not preceded by backslash)
      pos = 0
      while pos < scanner.length
        if scanner[pos] == '\\'
          pos += 2  # Skip backslash and escaped character
        elsif scanner[pos] == ' '
          break
        else
          pos += 1
        end
      end
      
      token = scanner[0...pos]
      token.gsub!(/\\(.)/, '\1')
      scanner = scanner[pos..-1]
    end
    
    tokens << token if token && !token.empty?
  end
  
  return ["", []] if tokens.empty?
  [tokens[0], tokens[1..-1]]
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