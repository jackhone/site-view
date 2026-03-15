# frozen_string_literal: true

require "matrix"
require "color_converters"

module ColorSystem
  # Generates an 11-step color scale (50-950) from a single input color.
  # Copied from Easol's app/models/color_system/scale_generator.rb
  class ScaleGenerator
    STEPS = [50, 100, 200, 300, 400, 500, 600, 700, 800, 900, 950].freeze

    LIGHTNESS_MAP = {
      50 => 97, 100 => 93, 200 => 87, 300 => 78, 400 => 68,
      500 => 55, 600 => 45, 700 => 35, 800 => 25, 900 => 18, 950 => 12
    }.freeze

    class << self
      def generate(hex)
        new(hex).generate
      end
    end

    def initialize(hex)
      @hex = normalize_hex(hex)
      @oklch = hex_to_oklch(@hex)
    end

    def generate
      STEPS.each_with_object({}) do |step, hash|
        hash[step] = oklch_to_hex(LIGHTNESS_MAP[step], @oklch[:c], @oklch[:h])
      end
    end

    def anchor_step
      STEPS.min_by { |step| (LIGHTNESS_MAP[step] - @oklch[:l]).abs }
    end

    private

    def normalize_hex(hex)
      hex = hex.to_s.strip
      hex = "##{hex}" unless hex.start_with?("#")
      hex = "##{hex[1] * 2}#{hex[2] * 2}#{hex[3] * 2}" if hex.length == 4
      hex.downcase
    end

    def hex_to_oklch(hex)
      rgba = ColorConverters::HexConverter.new(hex).rgba
      ColorConverters::RgbConverter.new(rgba).oklch
    end

    def oklch_to_hex(l, c, h)
      rgba = ColorConverters::OklchConverter.new({ l:, c:, h: }).rgba
      r = rgba[:r].clamp(0, 255).round
      g = rgba[:g].clamp(0, 255).round
      b = rgba[:b].clamp(0, 255).round
      format("#%02x%02x%02x", r, g, b)
    end
  end
end
