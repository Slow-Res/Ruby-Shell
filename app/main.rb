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

loop do
  $stdout.print("$ ")
  $stdout.flush
  command = gets().chomp
  exit if command == "exit"
  $stdout.puts("#{command}: command not found")
end
