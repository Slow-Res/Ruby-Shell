require 'shellwords'
require 'readline'
require 'set'

@executable_cache = nil
@executable_cache_time = nil
EXECUTABLE_CACHE_TTL = 300

@directory_cache = nil
@cached_pwd = nil

@last_appended_history_count = 0

def handle_interrupt
  Signal.trap("INT") do
    puts "\n\nInterrupt received. Press Ctrl-D to exit or Enter to continue."
  end
end

BUILTINS = {
  "exit" => ->(code = 0) { exit(code.to_i) },
  "echo" => ->(*args) { puts args.join(" ") },
  "pwd" => -> { $stdout.puts "#{Dir.pwd}" },
  "history" => ->(*args) { display_history(*args) },
  "cd" => ->(path = '.'){ change_directory(path.gsub('~', ENV['HOME'])) },
  "type" => ->(cmd = nil) { type(cmd) }
}

def change_directory(path)
  Dir.chdir(path)
  invalidate_directory_cache
rescue StandardError => e
  $stderr.puts("cd: #{path}: No such file or directory")
end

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

def display_history(*args)
  if args.empty?
    Readline::HISTORY.each.with_index { |entry, i| $stdout.puts "#{i} #{entry}" }
  elsif args[0] == '-r' && args[1]
    read_history_file(args[1])
  elsif args[0] == '-w' && args[1]
    write_history_file(args[1])
  elsif args[0] == '-a' && args[1]
    append_history_file(args[1])
  else
    n = args.first.to_i
    start_index = [Readline::HISTORY.length - n, 0].max
    Readline::HISTORY[start_index..-1].each.with_index do |entry, i|
      $stdout.puts "#{start_index + i} #{entry}"
    end
  end
end

def read_history_file(filepath)
  return unless File.exist?(filepath)

  File.readlines(filepath).each do |line|
    line = line.chomp
    Readline::HISTORY << line unless line.empty?
  end
end

def write_history_file(filepath)
  File.open(filepath, 'w') do |file|
    Readline::HISTORY.each do |entry|
      file.puts(entry)
    end
  end
end

def append_history_file(filepath)
  File.open(filepath, 'a') do |file|
    Readline::HISTORY[@last_appended_history_count..-1].each do |entry|
      file.puts(entry)
    end
  end
  @last_appended_history_count = Readline::HISTORY.length
end

def parse_input(input)
  return ["", []] if input.nil? || input.strip.empty?

  tokens = input.shellsplit
  command = tokens.first || ''
  args = tokens[1..-1] || []
  [command, args]
end

def extract_redirect(command)
  regex = /
    \A
    (.*?)                    # left side (non-greedy)
    \s*
    (?<!>)(\d+)?(>>|>)(?!>)  # fd + operator
    \s*
    (\S+)                    # right side (target)
    \z
  /x

  match = command.match(regex)
  return nil unless match

  left, fd_str, op, right = match.captures

  {
    left: left.rstrip,
    fd: fd_str ? fd_str.to_i : 1,
    type: op == '>>' ? :append : :overwrite,
    right: right
  }
end

def has_pipe?(input)
  input.include?('|')
end

def parse_pipeline(input)
  # Split by pipe, but be careful of escaped pipes if needed
  commands = input.split('|').map(&:strip)
  commands
end

def execute(input, capture_output: false)
  command, args = parse_input(input)
  return '' if command.nil? || command.empty?

  command_runner = BUILTINS[command]

  if command_runner
    if capture_output
      # Capture stdout for builtins
      original_stdout = $stdout
      $stdout = StringIO.new
      begin
        command_runner.call(*args)
        $stdout.string
      ensure
        $stdout = original_stdout
      end
    else
      command_runner.call(*args)
      ''
    end
  elsif find_executable(command)
    if capture_output
      output = `#{command} #{args.map { |a| Shellwords.escape(a) }.join(' ')} 2>&1`
      output
    else
      system(command, *args)
      ''
    end
  else
    $stderr.puts("#{command}: command not found")
    ''
  end
end

def invalidate_directory_cache
  @directory_cache = nil
  @cached_pwd = nil
end

def executable_cache_expired?
  return true if @executable_cache_time.nil?
  Time.now - @executable_cache_time > EXECUTABLE_CACHE_TTL
end

def cached_executable_names
  if @executable_cache.nil? || executable_cache_expired?
    @executable_cache = build_executable_cache
    @executable_cache_time = Time.now
  end
  @executable_cache
end

def build_executable_cache
  names = Set.new
  seen_dirs = Set.new

  ENV['PATH'].split(File::PATH_SEPARATOR).each do |dir|
    next if seen_dirs.include?(dir) || !Dir.exist?(dir)
    seen_dirs << dir

    begin
      Dir.glob(File.join(dir, '*')).each do |path|
        if File.executable?(path) && File.file?(path)
          names << File.basename(path)
        end
      end
    rescue Errno::EACCES, Errno::ENOENT, Errno::ENOTDIR
      next
    end
  end

  names.to_a.sort
end

def directory_changed?
  current_pwd = Dir.pwd
  changed = @cached_pwd != current_pwd
  @cached_pwd = current_pwd if changed
  changed
end

def cached_current_directory_options
  if directory_changed? || @directory_cache.nil?
    @directory_cache = build_directory_cache
  end
  @directory_cache
end

def build_directory_cache
  options = []

  begin
    Dir.entries(Dir.pwd).each do |entry|
      next if entry == '.' || entry == '..'

      path = File.join(Dir.pwd, entry)
      options << (File.directory?(path) ? "#{entry}/" : entry)
    end
  rescue Errno::EACCES, Errno::ENOENT
    return []
  end

  options.sort
end

def auto_complete_options(str)
  options = []

  BUILTINS.keys.each do |cmd|
    options << cmd if cmd.start_with?(str)
  end

  return options if options.any?

  cached_current_directory_options.each do |entry|
    options << entry if entry.start_with?(str)
  end

  return options if options.any?

  options += cached_executable_names.select { |cmd| cmd.start_with?(str) }
  options.uniq
end

def find_common_prefix(matches)
  return matches.first if matches.size == 1
  return '' if matches.empty?

  min_length = matches.map(&:length).min
  common_prefix = ''
  min_length.times do |i|
    char = matches.first[i]
    if matches.all? { |m| m[i] == char }
      common_prefix << char
    else
      break
    end
  end

  common_prefix
end

def get_already_typed_words
  line = Readline.line_buffer || ''
  words = line.shellsplit rescue []

  if line.end_with?(' ') || line.empty?
    words
  else
    words[0...-1] || []
  end
end

def get_completion_result(str, already_typed, tab_press_count)
  matches = auto_complete_options(str).reject { |option|
    clean_option = option.chomp('/')
    already_typed.include?(clean_option) || already_typed.include?(option)
  }.sort

  if matches.empty?
    { type: :no_matches }
  elsif matches.size == 1
    { type: :single_match, completion: matches.first, add_space: true }
  elsif tab_press_count == 1
    common = find_common_prefix(matches)
    if common.length > str.length
      add_space = (matches.size == 1)
      { type: :partial_completion, completion: common, add_space: add_space }
    else
      { type: :no_progress }
    end
  else
    { type: :show_matches, matches: matches }
  end
end

def execute_pipeline(input)
  commands = parse_pipeline(input)
  return if commands.empty?

  # Check last command for redirects
  last_command = commands[-1]
  redirect = extract_redirect(last_command)
  
  # Remove redirect from last command if it exists
  last_command = redirect[:left] if redirect

  # For proper piping, we delegate to system for external commands
  if commands.size > 1
    # Build the full pipeline command
    pipeline_cmd = commands.join(' | ')
    
    if redirect
      file = File.open(redirect[:right], redirect[:type] == :append ? 'a' : 'w')
      case redirect[:fd]
      when 1
        original = $stdout.dup
        $stdout.reopen(file)
      when 2
        original = $stderr.dup
        $stderr.reopen(file)
      end
      
      system(pipeline_cmd)
      
      case redirect[:fd]
      when 1
        $stdout.reopen(original)
        original.close
      when 2
        $stderr.reopen(original)
        original.close
      end
      file.close
    else
      system(pipeline_cmd)
    end
  else
    # Single command, treat as normal execute
    if redirect
      file = File.open(redirect[:right], redirect[:type] == :append ? 'a' : 'w')
      case redirect[:fd]
      when 1
        original = $stdout.dup
        $stdout.reopen(file)
      when 2
        original = $stderr.dup
        $stderr.reopen(file)
      end
      
      execute(last_command)
      
      case redirect[:fd]
      when 1
        $stdout.reopen(original)
        original.close
      when 2
        $stderr.reopen(original)
        original.close
      end
      file.close
    else
      execute(last_command)
    end
  end
end

def setup_readline
  last_completion_prefix = nil
  tab_press_count = 0

  Readline.completion_proc = proc do |str|
    already_typed = get_already_typed_words
    if last_completion_prefix != str
      tab_press_count = 0
      last_completion_prefix = str
    end
    tab_press_count += 1
    result = get_completion_result(str, already_typed, tab_press_count)

    case result[:type]
    when :no_matches, :no_progress
      $stdout.print("\a")
      $stdout.flush
      []
    when :single_match, :partial_completion
      completion = result[:completion]
      completion += " " if result[:add_space]
      [completion]
    when :show_matches
      puts
      puts result[:matches].join("  ")
      tab_press_count = 0
      $stdout.print("$ " + Readline.line_buffer)
      $stdout.flush
      Readline.redisplay
      []
    end
  end
end

def start_repl
  loop do
    input = Readline.readline('$ ', true)
    exit if input.nil?

    input = input.chomp
    if input.nil? || input.empty?
      Readline::HISTORY.pop
      next
    end

    if has_pipe?(input)
      execute_pipeline(input)
    else
      redirect = extract_redirect(input)
      if redirect
        file = File.open(redirect[:right], redirect[:type] == :append ? 'a' : 'w')

        case redirect[:fd]
        when 1
          original = $stdout.dup
          $stdout.reopen(file)
        when 2
          original = $stderr.dup
          $stderr.reopen(file)
        end

        execute(redirect[:left])
        case redirect[:fd]
        when 1
          $stdout.reopen(original)
          original.close
        when 2
          $stderr.reopen(original)
          original.close
        end

        file.close
      else
        execute(input)
      end
    end
  end
end

def main
  handle_interrupt
  read_history_file(ENV['HISTFILE']) if ENV['HISTFILE']
  setup_readline
  at_exit { write_history_file(ENV['HISTFILE']) } if ENV['HISTFILE']
  start_repl
end

main
