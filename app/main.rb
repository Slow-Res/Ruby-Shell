require 'io/console'
require_relative 'line_parser'
require_relative 'command_processor'
require_relative 'history_tracker'
require_relative 'command_trie'
require_relative 'path_command_finder'
require_relative 'builtins'

# Character-by-character input with special handling
def read_line
  buffer = ''
  was_tabbing = false
  
  loop do
    char = STDIN.getch
    
    case char
    when "\t"  # Tab - autocomplete
      unless buffer.empty?
        node = command_trie.find_node(buffer)
        if node && node.commands.size == 1
          # Single match - complete it
          buffer = node.commands.first
          $stdout.print("\r\e[K$ #{buffer}")
          $stdout.flush
          was_tabbing = true
        elsif node && node.commands.size > 1
          if was_tabbing
            # Show options
            puts
            puts node.commands.join("  ")
            $stdout.print("$ #{buffer}")
            $stdout.flush
          elsif node.partial_prefix?
            # Partial completion
            buffer = node.prefix
            $stdout.print("\r\e[K$ #{buffer}")
            $stdout.flush
          else
            # Beep - no more completion
            $stdout.print("\a")
            $stdout.flush
          end
          was_tabbing = true
        else
          # No matches - beep
          $stdout.print("\a")
          $stdout.flush
        end
      end
    when "\e"  # Escape sequence (arrow keys)
      seq = read_sequence
      case seq
      when "[A"  # Up arrow
        history_entry = HistoryTracker.instance.rewind
        if history_entry
          buffer = history_entry
          $stdout.print("\r\e[K$ #{buffer}")
          $stdout.flush
        end
      when "[B"  # Down arrow
        history_entry = HistoryTracker.instance.forward
        if history_entry
          buffer = history_entry
          $stdout.print("\r\e[K$ #{buffer}")
          $stdout.flush
        end
      end
      was_tabbing = false
    when "\r", "\n"  # Enter
      puts
      return buffer
    when "\x7F"  # Backspace
      unless buffer.empty?
        buffer = buffer[0...-1]
        $stdout.print("\r\e[K$ #{buffer}")
        $stdout.flush
      end
      was_tabbing = false
    else
      buffer << char
      $stdout.print(char)
      $stdout.flush
      was_tabbing = false
    end
  end
  
  buffer
end

def read_sequence
  char = STDIN.getch
  return char unless char == '['
  
  seq_1 = char
  seq_2 = STDIN.getch
  "#{seq_1}#{seq_2}"
end

def command_trie
  @command_trie ||= begin
    all_commands = BuiltIns::AVAILABLE_CMDS + 
                   PathCommandFinder.instance.commands.map(&:name)
    CommandTrie.build(all_commands)
  end
end

def load_options
  return unless ENV['HISTFILE']
  
  HistoryTracker.instance.append_from_file(ENV['HISTFILE'])
end

def cleanup
  return unless ENV['HISTFILE']
  
  HistoryTracker.instance.write_to_file(ENV['HISTFILE'])
end

def start_terminal
  load_options
  at_exit { cleanup }
  
  loop do
    $stdout.print('$ ')
    $stdout.flush
    
    input = read_line
    
    next if input.nil? || input.strip.empty?
    
    HistoryTracker.instance.add(input)
    
    command_infos = LineParser.execute(input)
    result = CommandProcessor.new(command_infos).execute
    
    exit(0) if result == BuiltIns::TERMINATE_SIGNAL
  end
end

start_terminal
