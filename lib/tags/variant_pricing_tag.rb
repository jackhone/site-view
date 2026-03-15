# frozen_string_literal: true

require "liquid"

# Stub for {% variant_pricing variant: variant, adult_count: 1 %}
# Renders a pricing display for a variant.
class VariantPricingTag < Liquid::Tag
  def initialize(tag_name, markup, options)
    super
    @markup = markup.strip
  end

  def render(context)
    variant = resolve_variant(context)
    currency = context.registers["currency_code"] || "GBP"
    symbol = currency_symbol(currency)

    price = variant_price(variant, symbol)
    adult_count = extract_param("adult_count", context) || 1

    per_person = adult_count.to_i > 1 ? " <span class=\"per-person\">pp</span>" : ""

    <<~HTML.strip
      <span class="variant-pricing" data-controller="variant-pricing">
        <span class="variant-pricing__price">#{price}#{per_person}</span>
      </span>
    HTML
  end

  private

  def resolve_variant(context)
    var_name = extract_param_name("variant")
    return nil unless var_name

    context[var_name]
  end

  def extract_param_name(key)
    match = @markup.match(/#{key}:\s*(\w+)/)
    match&.captures&.first
  end

  def extract_param(key, context)
    match = @markup.match(/#{key}:\s*(\S+?)(?:,|\s*$)/)
    return nil unless match

    val = match.captures.first
    context[val] || val
  end

  def variant_price(variant, symbol)
    return "#{symbol}0.00" unless variant

    if variant.respond_to?(:price)
      variant.price.to_s
    elsif variant.respond_to?(:[])
      variant["price"] || "#{symbol}0.00"
    else
      "#{symbol}0.00"
    end
  end

  def currency_symbol(code)
    { "GBP" => "£", "USD" => "$", "EUR" => "€" }.fetch(code, "#{code} ")
  end
end
