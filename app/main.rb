#!/usr/bin/env ruby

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

BUILTINS = {
  "exit" => -> (code = 0) { exit code.to_i },
  "echo" => -> (*args) { puts args.join(" ") },
  "type" => -> (command) {
    if BUILTINS.key?(command)
      puts "#{command} is a shell builtin"
    else
      puts "#{command}: not found"
    end
  }
}

loop do
  $stdout.write("$ ")
  $stdout.flush

  command, *args = gets.chomp.split(" ")

  builtin = BUILTINS[command]
  if builtin
    builtin.call(*args)
  else
    $stderr.puts("#{command}: command not found")
  end
end
