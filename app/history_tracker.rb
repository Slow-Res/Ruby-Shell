require 'singleton'

# Singleton managing command history with file persistence and navigation
class HistoryTracker
  include Singleton

  def initialize
    @list = []
    @rewind_idx = 0
    @append_idx = 0
  end

  # Adds command to history
  def add(command_str)
    @list << command_str
    @rewind_idx = @list.length
  end

  # Loads history from file
  def append_from_file(file_path)
    return unless File.exist?(file_path)
    
    File.readlines(file_path).each do |line|
      line = line.chomp
      @list << line unless line.empty?
    end
    @rewind_idx = @list.length
    @append_idx = @list.length
  end

  # Overwrites file with full history
  def write_to_file(file_path)
    File.open(file_path, 'w') do |file|
      @list.each do |entry|
        file.puts(entry)
      end
    end
  end

  # Appends new commands to file
  def append_to_file(file_path)
    return if @append_idx >= @list.length
    
    File.open(file_path, 'a') do |file|
      @list[@append_idx..-1].each do |entry|
        file.puts(entry)
      end
    end
    @append_idx = @list.length
  end

  # Formats history for display
  def format(limit = nil)
    if limit.nil?
      @list.each_with_index.map { |entry, i| "#{i} #{entry}" }.join("\n")
    else
      start_index = [@list.length - limit.to_i, 0].max
      @list[start_index..-1].each_with_index.map do |entry, i|
        "#{start_index + i} #{entry}"
      end.join("\n")
    end
  end

  # Moves back in history (up arrow)
  def rewind
    return nil if @list.empty?
    @rewind_idx = [@rewind_idx - 1, 0].max
    @list[@rewind_idx]
  end

  # Moves forward in history (down arrow)
  def forward
    return nil if @list.empty?
    @rewind_idx = [@rewind_idx + 1, @list.length - 1].min
    @list[@rewind_idx]
  end
end
