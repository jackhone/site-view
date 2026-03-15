# frozen_string_literal: true

require "sass-embedded"
require_relative "color_system/scale_generator"
require_relative "color_system/token_generator"

# Compiles CSS for the theme dev environment.
# Reads site.json for color config, generates CSS tokens, then compiles
# theme assets/index.css via sass-embedded.
class CssCompiler
  RenderError = Class.new(StandardError)

  def initialize(theme_dir, site_config, color_overrides: {})
    @theme_dir = theme_dir
    @site_config = site_config.merge(color_overrides.transform_keys(&:to_s))
  end

  def compile
    sass = [variables_scss, theme_source].compact.join("\n")

    result = Sass.compile_string(
      sass,
      load_paths: [@theme_dir],
      style: :compressed
    )
    result.css
  rescue Sass::CompileError => e
    raise RenderError, e.message
  end

  def variables_scss
    colors = color_tokens

    vars = []

    # Add scale variables
    colors[:scales]&.each do |scale_name, scale|
      scale.each do |step, hex|
        vars << "--#{scale_name}-#{step}: #{hex};"
      end
    end

    # Add semantic token variables
    colors[:semantic]&.each do |token_name, hex|
      css_name = token_name.to_s.tr("_", "-")
      vars << "--#{css_name}: #{hex};"
    end

    # Bootstrap-compatible variables
    primary = @site_config["primary_color"] || "#2563eb"
    secondary = @site_config["secondary_color"] || "#7c3aed"
    body_bg = @site_config["body_background_color"] || "#ffffff"
    body_color = @site_config["body_color"] || "#111827"
    font_base = @site_config["font_family_base"] || "sans-serif"
    headings_font = @site_config["headings_font_family"] || font_base

    <<~SCSS
      $enable-rounded: false;
      $body-bg: #{body_bg};
      $body-color: #{body_color};
      $primary: #{primary};
      $secondary: #{secondary};
      $font-family-base: #{font_base};
      $headings-font-family: #{headings_font};

      .container { margin-inline: auto; }

      :root {
        --font-family-base: #{font_base};
        --headings-font-family: #{headings_font};
        --primary: #{primary};
        --secondary: #{secondary};
        --body-bg: #{body_bg};
        --body-color: #{body_color};

        #{vars.join("\n  ")}
      }
    SCSS
  end

  private

  def color_tokens
    primary = @site_config["primary_color"] || "#2563eb"
    secondary = @site_config["secondary_color"] || "#7c3aed"
    body_bg = @site_config["body_background_color"] || "#ffffff"
    body_color = @site_config["body_color"] || "#111827"

    ColorSystem::TokenGenerator.generate(
      primary:,
      secondary:,
      body_background: body_bg,
      body_color:
    )
  rescue StandardError => e
    warn "CSS token generation failed: #{e.message}"
    { scales: {}, semantic: {} }
  end

  def theme_source
    css_path = File.join(@theme_dir, "assets", "index.css")
    return nil unless File.exist?(css_path)

    File.read(css_path)
  end
end
