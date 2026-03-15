# frozen_string_literal: true

require "json"
require "yaml"

# Parses the theme's blocks/index.json and block front matter to support
# the block explorer UI.
class BlockExplorer
  SIMPLE_TYPES = %w[string text boolean color image select number].freeze

  def initialize(theme_dir)
    @theme_dir = theme_dir
  end

  # Returns array of block metadata for the explorer grid
  def blocks_list
    index = load_index
    return [] unless index

    index.map { |key, meta|
      schema = load_schema(key)
      {
        "key" => key,
        "name" => meta["name"] || key.humanize,
        "category" => meta["category"] || "General",
        "attribute_count" => schema["attributes"]&.length || 0,
        "simple_attribute_count" => count_simple_attrs(schema)
      }
    }.sort_by { |b| [b["category"], b["name"]] }
  end

  # Returns detailed schema for a single block
  def block_schema(block_key)
    load_schema(block_key)
  end


  # Returns hash of custom type definitions from the theme's types/ directory.
  # e.g. { "block_padding_v1" => { "key" => "block_padding_v1", "name" => "...", "attributes" => [...] } }
  def custom_types
    return @custom_types if instance_variable_defined?(:@custom_types)

    @custom_types = begin
      types_dir = File.join(@theme_dir, "types")
      unless File.directory?(types_dir)
        {}
      else
        Dir.glob(File.join(types_dir, "*.json")).each_with_object({}) do |path, result|
          data = JSON.parse(File.read(path))
          result[data["key"]] = data if data.is_a?(Hash) && data["key"]
        rescue JSON::ParserError
          # skip malformed type files
        end
      end
    end
  end
  # Returns only the simple (UI-renderable) attributes with their config
  def simple_attributes(block_key)
    schema = load_schema(block_key)
    attrs = schema["attributes"] || {}

    attrs.select { |_key, config|
      config.is_a?(Hash) && SIMPLE_TYPES.include?(config["type"])
    }
  end

  private

  def load_index
    path = File.join(@theme_dir, "blocks", "index.json")
    return nil unless File.exist?(path)

    JSON.parse(File.read(path))
  rescue JSON::ParserError
    nil
  end

  def load_schema(block_key)
    path = File.join(@theme_dir, "blocks", block_key, "block.liquid")
    return {} unless File.exist?(path)

    raw = File.read(path)
    front_matter, = split_block_liquid(raw)
    front_matter
  rescue StandardError
    {}
  end

  def split_block_liquid(raw)
    if raw.start_with?("---\n") || raw.start_with?("---\r\n")
      stripped = raw.sub(/\A---\s*\n/, "")
      if (idx = stripped.index(/^---\s*$/))
        yaml_str = stripped[0, idx]
        template = stripped[idx..].sub(/\A---\s*\n?/, "")
        front_matter = YAML.safe_load(yaml_str) || {}
        return [front_matter, template]
      end
    end

    [{}, raw]
  end

  def count_simple_attrs(schema)
    attrs = schema["attributes"] || {}
    attrs.count { |_k, v| v.is_a?(Hash) && SIMPLE_TYPES.include?(v["type"]) }
  end
end

class String
  def humanize
    gsub(/[_-]/, " ").split.map(&:capitalize).join(" ")
  end
end unless String.method_defined?(:humanize)
