#!/usr/bin/env ruby

def handle_interrupt
  Signal.trap("INT") do
    $stdout.print("Are you sure you want to exit? (y/n)")
    $stdout.flush  
    command = gets()
    if command.chomp.downcase == 'y'
      puts "Exiting..."
      exit
    else
      puts "Resuming..."
    end
  end
end

BUILTINS = {
  nil: -> { exit },
  exit: ->(code = 0) { exit(code.to_i) },
  echo: ->(*args) { puts args.join(" ") },
  type: ->(cmd) { type(cmd) }
}

def find_executable(cmd)
  ENV['PATH'].split(File::PATH_SEPARATOR)
    .map { |dir| File.join(dir, cmd) }
    .find { |path| File.executable?(path) && !File.directory?(path) }
end

def type(cmd)
  if BUILTINS.key?(cmd.to_sym)
    $stdout.puts "#{cmd} is a shell builtin"
  elsif(path = find_executable(cmd)) 
    $stdout.puts "#{cmd} is #{path}"
  else
    $stderr.puts("#{cmd}: not found")
  end
end

loop do
  $stdout.write("$ ")
  $stdout.flush

  command, *args = gets.to_s.chomp.split(" ")
  command_runner = BUILTINS[command]
  exit if command.nil?

  if command_runner
    command_runner.call(*args)
  elsif path = find_executable(command)
    system(command, *args)
  else
    $stderr.puts("#{command}: command not found")
  end
end
