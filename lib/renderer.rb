# frozen_string_literal: true

require "liquid"
require "json"
require "ostruct"
require "yaml"
require "date"

require_relative "filters/easol_filters"
require_relative "tags/form_tag"
require_relative "tags/variant_pricing_tag"
require_relative "tags/accommodation_availability_tag"
require_relative "tags/currency_switcher_tag"
require_relative "tags/pass_through_tags"

# Custom Liquid::FileSystem that reads partials from a local partials/ directory.
class ThemeFileSystem
  def initialize(theme_dir)
    @theme_dir = theme_dir
    @cache = {}
  end

  def read_template_file(key)
    @cache[key] ||= load_partial(key)
  end

  def invalidate_cache!
    @cache.clear
  end

  private

  def load_partial(key)
    # Try direct path first: partials/key/index.liquid
    candidates = [
      File.join(@theme_dir, "partials", key, "index.liquid"),
      File.join(@theme_dir, "partials", "#{key}.liquid"),
      File.join(@theme_dir, "partials", *key.split("/"), "index.liquid")
    ]

    candidates.each do |path|
      return File.read(path) if File.exist?(path)
    end

    # Recursive search: look for key.liquid anywhere under partials/
    # (e.g. partials/styles/style-block-v1.liquid for key "style-block-v1")
    partials_root = File.join(@theme_dir, "partials")
    if File.directory?(partials_root)
      found = Dir.glob(File.join(partials_root, "**", "#{key}.liquid")).first
      return File.read(found) if found
    end

    raise Liquid::FileSystemError, "Partial not found: #{key}"
  end
end

# Main renderer — sets up Liquid context with fixture data and renders templates.
class ThemeRenderer
  BLOCK_FRONT_MATTER_SEP = /\A---\s*\n(.*?)\n---\s*\n/m

  PALETTE_MAP = {
    "primary"    => "primary_color",
    "secondary"  => "secondary_color",
    "body-color" => "body_color",
    "body-bg"    => "body_background_color"
  }.freeze

  def initialize(theme_dir, fixtures)
    @theme_dir = theme_dir
    @fixtures = fixtures
    @file_system = ThemeFileSystem.new(theme_dir)
  end

  def invalidate_partial_cache!
    @file_system.invalidate_cache!
  end

  # Renders a page template by type (product, homepage, blog_post, etc.)
  # Wraps in menu + footer partials if they exist.
  def render_page(page_type, assigns = {})
    template_markup = load_template(page_type)
    menu_markup = load_partial_safe("menu")
    footer_markup = load_partial_safe("footer")

    css = compiled_css

    full_html = build_page_html(
      css: css,
      menu: render_liquid(menu_markup, page_assigns(page_type, assigns)),
      content: render_liquid(template_markup, page_assigns(page_type, assigns)),
      footer: render_liquid(footer_markup, page_assigns(page_type, assigns))
    )

    inject_live_reload(full_html)
  rescue Liquid::Error => e
    error_page(e.message)
  rescue StandardError => e
    error_page("#{e.class}: #{e.message}")
  end

  # Renders a block wrapped in the full page layout (menu + footer).
  # Used by the block preview iframe so external scripts (FontAwesome etc.) load.
  def render_block_page(block_key, variable_overrides = {})
    block_html = render_block(block_key, variable_overrides)
    menu_markup = load_partial_safe("menu")
    footer_markup = load_partial_safe("footer")

    assigns = page_assigns("product")
    full_html = build_page_html(
      css: compiled_css,
      menu: render_liquid(menu_markup, assigns),
      content: block_html,
      footer: render_liquid(footer_markup, assigns)
    )

    inject_live_reload(full_html)
  rescue Liquid::Error => e
    error_page(e.message)
  rescue StandardError => e
    error_page("#{e.class}: #{e.message}")
  end

  # Renders a single block with provided variable overrides.
  # @param block_key [String] e.g. "hero"
  # @param variable_overrides [Hash] variable values from the explorer UI
  def render_block(block_key, variable_overrides = {})
    block_path = File.join(@theme_dir, "blocks", block_key, "block.liquid")
    raise "Block not found: #{block_key}" unless File.exist?(block_path)

    raw = File.read(block_path)
    front_matter, template = split_block_liquid(raw)
    defaults = extract_defaults(front_matter)
    variables = resolve_palette_values(defaults.merge(variable_overrides))

    assigns = block_assigns(block_key, variables)
    render_liquid(template, assigns)
  rescue Liquid::Error => e
    error_fragment(e.message)
  rescue StandardError => e
    error_fragment("#{e.class}: #{e.message}")
  end

  # Parses a block.liquid file and returns its front matter hash.
  def parse_block_schema(block_key)
    block_path = File.join(@theme_dir, "blocks", block_key, "block.liquid")
    return {} unless File.exist?(block_path)

    raw = File.read(block_path)
    front_matter, = split_block_liquid(raw)
    front_matter
  rescue StandardError
    {}
  end

  private

  def render_liquid(markup, assigns)
    template = Liquid::Template.parse(markup)
    template.render!(
      assigns,
      registers: liquid_registers,
      strict_filters: false
    )
  rescue Liquid::Error => e
    error_fragment(e.message)
  end

  def liquid_registers
    {
      currency_code: @fixtures.dig("site", "default_currency") || "GBP",
      current_company: json_to_ostruct(@fixtures["company"]),
      current_site: json_to_ostruct(@fixtures["site"]),
      file_system: @file_system,
      fixtures: @fixtures
    }
  end

  def page_assigns(page_type, extra = {})
    base = {
      "company" => json_to_liquid_data(@fixtures["company"]),
      "site" => json_to_liquid_data(@fixtures["site"]),
      "cart" => json_to_liquid_data(@fixtures["cart"]),
      "page" => json_to_liquid_data(@fixtures["page"]),
      "currency_code" => @fixtures.dig("site", "default_currency") || "GBP"
    }

    case page_type
    when "product", "package_booking"
      product_data = Array(@fixtures["products"]).first
      base["product"] = json_to_liquid_data(product_data)
      base["variants"] = Array(product_data&.dig("variants"))
        .map { json_to_liquid_data(it) }
      base["variant"] = base["variants"].first
    when "blog_post"
      post_data = Array(@fixtures["blog_posts"]).first
      base["post"] = json_to_liquid_data(post_data)
      base["blog_post"] = base["post"]
    when "blog_overview"
      base["posts"] = Array(@fixtures["blog_posts"]).map { json_to_liquid_data(it) }
      base["blog_posts"] = base["posts"]
    when "cart"
      base["line_items"] = Array(@fixtures.dig("cart", "items"))
        .map { json_to_liquid_data(it) }
    end

    base.merge(extra)
  end

  def block_assigns(block_key, variables)
    base = page_assigns("product")
    # block is accessed as block.id and block.key in templates
    base["block"] = { "id" => "block-#{block_key}-preview", "key" => block_key }

    # Merge variables as top-level assigns (how Easol exposes block variables).
    # Complex defaults (Hash → nested hash) are already Liquid-compatible.
    variables.each do |key, value|
      base[key.to_s] = case value
      when Hash then json_to_liquid_data(value)
      when OpenStruct then json_to_liquid_data(value.to_h.transform_keys(&:to_s))
      else value
      end
    end

    base
  end

  # Split block.liquid into [front_matter_hash, template_string]
  def split_block_liquid(raw)
    if raw.start_with?("---\n") || raw.start_with?("---\r\n")
      # Strip the opening ---
      stripped = raw.sub(/\A---\s*\n/, "")
      # Find the closing ---
      if (idx = stripped.index(/^---\s*$/))
        yaml_str = stripped[0, idx]
        template = stripped[idx..].sub(/\A---\s*\n?/, "")
        front_matter = YAML.safe_load(yaml_str) || {}
        return [front_matter, template]
      end
    end

    [{}, raw]
  end

  # Extract default values from front matter attributes
  def extract_defaults(front_matter)
    attrs = front_matter["attributes"] || {}
    defaults = {}

    attrs.each do |key, config|
      next unless config.is_a?(Hash)

      default = config["default"]
      defaults[key] = convert_default(default)
    end

    defaults
  end

  def convert_default(value)
    case value
    when Hash
      # Keep as hash — Liquid accesses properties via hash keys
      value.transform_keys(&:to_s).transform_values { convert_default(it) }
    when Array
      value.map { convert_default(it) }
    else
      value
    end
  end

  # Keep data as nested Hashes — Liquid naturally traverses Hash keys for property access.
  # e.g. {{ product.title }} works when product is {"title" => "..."}.
  def json_to_liquid_data(data)
    case data
    when Hash
      data.transform_keys(&:to_s).transform_values { json_to_liquid_data(it) }
    when Array
      data.map { json_to_liquid_data(it) }
    else
      data
    end
  end

  # Kept for backward compat (block tags etc. use OpenStruct via Ruby code, not Liquid)
  def json_to_ostruct(data)
    case data
    when Hash
      OpenStruct.new(data.transform_values { json_to_ostruct(it) })
    when Array
      data.map { json_to_ostruct(it) }
    else
      data
    end
  end

  def load_template(page_type)
    candidates = [
      File.join(@theme_dir, "templates", page_type, "index.liquid"),
      File.join(@theme_dir, "templates", "#{page_type}.liquid")
    ]

    candidates.each do |path|
      content = File.read(path) if File.exist?(path)
      return content if content && !content.strip.start_with?("<!--")
    end

    # Fallback: render blocks directly if template is a placeholder
    path = candidates.first
    return File.read(path) if path && File.exist?(path)

    "<!-- No template found for #{page_type} -->"
  end

  def load_partial_safe(name)
    @file_system.read_template_file(name)
  rescue Liquid::FileSystemError
    ""
  end

  def compiled_css
    require_relative "css_compiler"
    site_config = @fixtures["site"] || {}
    CssCompiler.new(@theme_dir, site_config).compile
  rescue StandardError => e
    "/* CSS compilation failed: #{e.message} */"
  end

  def build_page_html(css:, menu:, content:, footer:)
    site_name = @fixtures.dig("site", "name") || "Theme Preview"

    <<~HTML
      <!DOCTYPE html>
      <html lang="en">
      <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>#{site_name}</title>
        <style>#{css}</style>
      </head>
      <body>
        #{menu}
        <main>
          #{content}
        </main>
        #{footer}
      </body>
      </html>
    HTML
  end

  def inject_live_reload(html)
    script = <<~JS
      <script>
        (function() {
          var es = new EventSource('/sse');
          es.onmessage = function(e) {
            var data = JSON.parse(e.data);
            if (data.type === 'css_reload') {
              document.querySelectorAll('link[rel="stylesheet"]').forEach(function(link) {
                link.href = link.href.split('?')[0] + '?v=' + Date.now();
              });
              // Also refresh inline styles
              var req = new XMLHttpRequest();
              req.open('GET', '/api/css', true);
              req.onload = function() {
                var style = document.querySelector('style');
                if (style) style.textContent = req.responseText;
              };
              req.send();
            } else if (data.type === 'reload') {
              window.location.reload();
            }
          };
          es.onerror = function() {
            setTimeout(function() { window.location.reload(); }, 1000);
          };
        })();
      </script>
    JS

    html.sub("</body>", "#{script}</body>")
  end

  def error_page(message)
    <<~HTML
      <!DOCTYPE html>
      <html>
      <head><title>Error</title><style>
        body { font-family: monospace; background: #1e1e2e; color: #cdd6f4; margin: 0; padding: 2rem; }
        .error { background: #313244; border: 1px solid #f38ba8; border-radius: 8px; padding: 1.5rem; }
        h1 { color: #f38ba8; margin-top: 0; }
        pre { white-space: pre-wrap; word-break: break-all; color: #a6e3a1; }
      </style></head>
      <body>
        <div class="error">
          <h1>Render Error</h1>
          <pre>#{CGI.escapeHTML(message)}</pre>
        </div>
      </body>
      </html>
    HTML
  end

  def error_fragment(message)
    <<~HTML
      <div class="theme-dev-error" style="background:#f38ba8;color:#1e1e2e;padding:1rem;border-radius:4px;font-family:monospace;font-size:0.875rem;">
        <strong>Render error:</strong> #{CGI.escapeHTML(message)}
      </div>
    HTML
  end

  def resolve_palette_values(obj)
    case obj
    when Hash
      if obj.key?("palette")
        resolve_single_palette(obj)
      else
        obj.transform_values { |v| resolve_palette_values(v) }
      end
    when Array
      obj.map { |v| resolve_palette_values(v) }
    else
      obj
    end
  end

  def resolve_single_palette(obj)
    palette_name = obj["palette"].to_s
    site_key     = PALETTE_MAP[palette_name]
    site_config  = @fixtures["site"] || {}
    hex          = (site_key && site_config[site_key]) || "#000000"
    obj.merge("rgba" => hex_to_rgba(hex), "hex" => hex, "value" => hex)
  end

  def hex_to_rgba(hex)
    hex = hex.delete("#")
    r, g, b = hex.scan(/../).map { |h| h.to_i(16) }
    "rgba(#{r}, #{g}, #{b}, 1)"
  end
end

# Register all custom filters and tags with Liquid (using Environment API)
Liquid::Environment.default.tap do |env|
  env.register_filter(EasolFilters)

  {
    "form" => FormTag,
    "variant_pricing" => VariantPricingTag,
    "accommodation_availability" => AccommodationAvailabilityTag,
    "currency_switcher" => CurrencySwitcherTag,
    "cache" => CacheTag,
    "easol_badge" => EasolBadgeTag,
    "json" => JsonTag,
    "cart_timer" => CartTimerTag,
    "cart_timer_add_time" => CartTimerAddTimeTag,
    "product_search" => ProductSearchTag,
    "experience_slot_calendar" => ExperienceSlotCalendarTag,
    "package_availability" => PackageAvailabilityTag,
    "package_price" => PackagePriceTag,
    "booking_summary_table" => BookingSummaryTableTag,
    "dynamic_package_booking_price" => DynamicPackageBookingPriceTag,
    "input" => InputTag,
    "label" => LabelTag,
    "experience_slot_search" => ExperienceSlotSearchTag,
    "packages_search_and_calendar" => PackagesSearchAndCalendarTag,
    "package_step_product_search" => PackageStepProductSearchTag
  }.each do |name, klass|
    env.register_tag(name, klass)
  end
end
