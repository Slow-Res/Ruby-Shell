#!/usr/bin/env ruby

Signal.trap("INT") do
  puts "\nInterrupted! Cleaning up..."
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

def exit(args = nil)
  Kernel.exit
end
def echo(msg)
  $stdout.puts(msg)
end

loop do
  $stdout.print("$ ")
  $stdout.flush
  input = gets()
  command, args = input.chomp.split(' ', 2)
  send(command, args) rescue $stdout.puts("#{command}: command not found")
end
