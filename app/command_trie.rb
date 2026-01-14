require_relative 'path_command_finder'

# Trie (prefix tree) data structure for efficient command autocomplete
class CommandTrie
  attr_reader :children, :parent, :char

  def initialize(parent = nil, char = nil)
    @children = {}
    @parent = parent
    @char = char
    @commands = nil
    @prefix = nil
  end

  # Finds node matching prefix
  def find_node(prefix)
    return self if prefix.empty?
    
    first_char = prefix[0]
    return nil unless @children.key?(first_char)
    
    @children[first_char].find_node(prefix[1..-1])
  end

  # True if only one child and multiple commands
  def partial_prefix?
    @children.size == 1 && commands.size > 1
  end

  # All commands with this prefix
  def commands
    @commands ||= begin
      results = []
      find_commands(self, results, '')
      results.sort
    end
  end

  # Full prefix string to this node
  def prefix
    @prefix ||= begin
      parts = []
      node = self
      while node.parent
        parts.unshift(node.char)
        node = node.parent
      end
      parts.join
    end
  end

  # Builds trie from command list
  def self.build(commands)
    root = new
    
    commands.each do |command|
      current = root
      command.each_char do |char|
        current.children[char] ||= new(current, char)
        current = current.children[char]
      end
      # Mark end of command
      current.children['*'] ||= new(current, '*')
    end
    
    root
  end

  private

  # Recursive command collection
  def find_commands(current, results, buff)
    if current.children.key?('*')
      results << buff
    end
    
    current.children.each do |char, node|
      next if char == '*'
      find_commands(node, results, buff + char)
    end
  end
end
