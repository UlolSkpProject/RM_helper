# encoding: UTF-8

require 'json'

class JsonFormatter
  INLINE_NUMERIC_ARRAY_LIMIT = 8

  def format(value, level = 0)
    case value
    when Hash
      format_hash(value, level)
    when Array
      format_array(value, level)
    when String
      JSON.generate(value)
    when Numeric, TrueClass, FalseClass, NilClass
      JSON.generate(value)
    else
      raise TypeError, "Unsupported JSON value: #{value.class}"
    end
  end

  private

  def format_hash(hash, level)
    return '{}' if hash.empty?

    inner = hash.map do |key, value|
      "#{indent(level + 1)}#{JSON.generate(key.to_s)}: #{format(value, level + 1)}"
    end

    "{\n#{inner.join(",\n")}\n#{indent(level)}}"
  end

  def format_array(array, level)
    return '[]' if array.empty?
    return "[ #{array.map { |value| JSON.generate(value) }.join(', ')} ]" if inline_array?(array)

    inner = array.map { |value| "#{indent(level + 1)}#{format(value, level + 1)}" }
    "[\n#{inner.join(",\n")}\n#{indent(level)}]"
  end

  def inline_array?(array)
    array.length <= INLINE_NUMERIC_ARRAY_LIMIT && array.all? { |value| value.is_a?(Numeric) }
  end

  def indent(level)
    '  ' * level
  end
end

def target_paths(args)
  paths = args.flat_map do |arg|
    if File.directory?(arg)
      Dir.glob(File.join(arg, '*.json'))
    else
      arg
    end
  end

  paths = Dir.glob(File.join('rm_helper', 'data', '*.json')) if paths.empty?
  paths.sort
end

check = ARGV.delete('--check')
formatter = JsonFormatter.new
changed = []

target_paths(ARGV).each do |path|
  payload = JSON.parse(File.read(path, encoding: 'UTF-8'))
  formatted = "#{formatter.format(payload)}\n"
  current = File.read(path, encoding: 'UTF-8')
  next if current == formatted

  changed << path
  File.write(path, formatted, encoding: 'UTF-8') unless check
end

if check && changed.any?
  warn "JSON formatting needed:\n#{changed.join("\n")}"
  exit 1
end

puts check ? 'JSON formatting OK' : "Formatted #{changed.length} file(s)"
