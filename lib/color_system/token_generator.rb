# frozen_string_literal: true

require "color_contrast_calc"
require_relative "scale_generator"

module ColorSystem
  # Generates semantic color tokens from base colors with WCAG accessibility compliance.
  # Copied from Easol's app/models/color_system/token_generator.rb
  class TokenGenerator
    WCAG_AA_NORMAL = 4.5
    WCAG_AA_LARGE = 3.0
    DEFAULT_ERROR_COLOR = "#dc2626"

    class << self
      def generate(primary:, secondary:, body_background:, body_color:)
        new(primary:, secondary:, body_background:, body_color:).generate
      end
    end

    def initialize(primary:, secondary:, body_background:, body_color:)
      @primary = primary
      @secondary = secondary
      @body_background = body_background
      @body_color = body_color
    end

    def generate
      { scales: generate_scales, semantic: generate_semantic_tokens }
    end

    private

    def generate_scales
      {
        brand: ScaleGenerator.generate(@primary),
        accent: ScaleGenerator.generate(@secondary),
        neutral: ScaleGenerator.generate(@body_background),
        error: ScaleGenerator.generate(DEFAULT_ERROR_COLOR)
      }
    end

    def generate_semantic_tokens
      scales = generate_scales

      {
        text_primary: @body_color,
        text_secondary: find_accessible_color(scales[:neutral], @body_background, WCAG_AA_LARGE, prefer: :dark),
        text_muted: find_accessible_color(scales[:neutral], @body_background, WCAG_AA_LARGE, prefer: :dark, muted: true),
        text_inverse: find_accessible_color(scales[:neutral], text_primary_color(scales), WCAG_AA_NORMAL, prefer: :light),
        text_on_brand: find_text_on_color(scales[:brand], @primary),
        text_on_accent: find_text_on_color(scales[:accent], @secondary),

        interactive_primary: find_accessible_color(scales[:brand], @body_background, WCAG_AA_NORMAL),
        interactive_primary_hover: darken_or_lighten(scales[:brand], find_step(scales[:brand], @body_background)),
        interactive_secondary: find_accessible_color(scales[:accent], @body_background, WCAG_AA_NORMAL),

        background_primary: @body_background,
        background_secondary: subtle_background(scales[:neutral], @body_background),
        background_tertiary: subtle_background(scales[:neutral], @body_background, intensity: :medium),
        background_inverse: text_primary_color(scales),

        border_default: find_accessible_color(scales[:neutral], @body_background, WCAG_AA_LARGE, prefer: :neutral),
        border_muted: subtle_background(scales[:neutral], @body_background, intensity: :light),

        error_text: find_accessible_color(scales[:error], @body_background, WCAG_AA_NORMAL),
        error_background: subtle_background(scales[:error], @body_background, intensity: :very_light),

        surface_primary: @body_background,
        surface_elevated: @body_background
      }
    end

    def find_accessible_color(scale, background, min_contrast, prefer: :auto, muted: false)
      bg_luminance = relative_luminance(background)
      prefer = (bg_luminance > 0.5) ? :dark : :light if prefer == :auto

      steps = if prefer == :light
        ScaleGenerator::STEPS.dup
      else
        ScaleGenerator::STEPS.reverse
      end

      steps = ScaleGenerator::STEPS.sort_by { |step| (step - 500).abs } if muted

      steps.each do |step|
        color = scale[step]
        contrast = contrast_ratio(color, background)
        return color if contrast >= min_contrast
      end

      steps.max_by { |step| contrast_ratio(scale[step], background) }.then { |step| scale[step] }
    end

    def find_step(scale, target)
      target_luminance = relative_luminance(target)
      ScaleGenerator::STEPS.min_by { |step| (relative_luminance(scale[step]) - target_luminance).abs }
    end

    def darken_or_lighten(scale, current_step)
      step_index = ScaleGenerator::STEPS.index(current_step)
      return scale[current_step] if step_index.nil?

      current_luminance = relative_luminance(scale[current_step])

      next_step = if current_luminance > 0.5
        ScaleGenerator::STEPS[[step_index + 1, ScaleGenerator::STEPS.size - 1].min]
      else
        ScaleGenerator::STEPS[[step_index - 1, 0].max]
      end

      scale[next_step]
    end

    def subtle_background(scale, background, intensity: :light)
      bg_luminance = relative_luminance(background)

      target_step = if bg_luminance > 0.5
        case intensity
        when :very_light then 50
        when :light then 100
        when :medium then 200
        else 100
        end
      else
        case intensity
        when :very_light then 950
        when :light then 900
        when :medium then 800
        else 900
        end
      end

      scale[target_step]
    end

    def text_primary_color(_scales)
      @body_color
    end

    def find_text_on_color(scale, background)
      bg_luminance = relative_luminance(background)

      steps = bg_luminance > 0.5 ? ScaleGenerator::STEPS.reverse : ScaleGenerator::STEPS.dup

      steps.each do |step|
        color = scale[step]
        return color if contrast_ratio(color, background) >= WCAG_AA_NORMAL
      end

      white_contrast = contrast_ratio("#ffffff", background)
      black_contrast = contrast_ratio("#000000", background)
      white_contrast >= black_contrast ? "#ffffff" : "#000000"
    end

    def contrast_ratio(color1, color2)
      ColorContrastCalc.contrast_ratio(color1, color2)
    end

    def relative_luminance(hex)
      ColorContrastCalc::Color.from_hex(hex).relative_luminance
    end
  end
end
