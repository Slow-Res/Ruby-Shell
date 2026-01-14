require 'shellwords'
require_relative 'command_info'

# Parses raw input string into CommandInfo objects, handling quotes, escapes, pipes, and redirections
class LineParser
  ARG_SEP = ' '
  QUOTE_CHARS = ['"', "'"].freeze
  SPECIAL_DOUBLE_QUOTE_ESCAPE_CHARS = ['n', '$', '"', '\\'].freeze

  # Splits by pipe and parses each command
  def self.execute(line)
    return [] if line.nil? || line.strip.empty?
    
    commands = line.split('|').map(&:strip)
    commands.map { |cmd_str| parse_command(cmd_str) }
  end

  # Parses single command string
  def self.parse_command(str)
    return nil if str.nil? || str.strip.empty?
    
    arg_list = parse_arg_list(str)
    return nil if arg_list.empty?
    
    CommandInfo.new(command: arg_list.first, arg_list: arg_list[1..-1] || [])
  end

  # Splits arguments respecting quotes
  def self.parse_arg_list(arg_str)
    args = []
    current_word = ''
    in_quote = nil
    i = 0
    
    while i < arg_str.length
      char = arg_str[i]
      
      if in_quote
        if char == in_quote
          # End quote
          in_quote = nil
        else
          current_word << char
        end
      elsif QUOTE_CHARS.include?(char)
        # Start quote
        in_quote = char
      elsif char == ARG_SEP
        # Space outside quotes - word boundary
        unless current_word.empty?
          args << sanitize_word(current_word)
          current_word = ''
        end
      else
        current_word << char
      end
      
      i += 1
    end
    
    # Add last word
    unless current_word.empty?
      args << sanitize_word(current_word)
    end
    
    args
  end

  # Processes escape sequences
  def self.sanitize_word(word)
    result = ''
    i = 0
    in_quote = nil
    
    while i < word.length
      char = word[i]
      
      if char == '"' || char == "'"
        if in_quote == char
          in_quote = nil
        elsif in_quote.nil?
          in_quote = char
        else
          result << char
        end
        i += 1
        next
      end
      
      if char == '\\' && i + 1 < word.length
        next_char = word[i + 1]
        
        # In double quotes, only process specific escape sequences
        if in_quote == '"'
          if SPECIAL_DOUBLE_QUOTE_ESCAPE_CHARS.include?(next_char)
            result << (next_char == 'n' ? "\n" : next_char)
            i += 2
            next
          end
        elsif in_quote.nil?
          # Outside quotes, process backslash
          result << next_char
          i += 2
          next
        end
      end
      
      result << char
      i += 1
    end
    
    result
  end
end
