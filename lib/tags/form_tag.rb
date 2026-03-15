# frozen_string_literal: true

require "liquid"

# Stub for {% form "form_type" resource %} ... {% endform %}
# Renders a real <form> with correct HTML structure based on form type.
class FormTag < Liquid::Block
  FORM_TYPES = %w[
    create_line_item remove_line_item clear_cart
    add_package_to_cart enquiry_form item_selections
  ].freeze

  def initialize(tag_name, markup, options)
    super
    parts = markup.strip.split(/\s+/, 2)
    @form_type = parts[0]&.gsub(/['"]/, "")
    @resource = parts[1]
  end

  def render(context)
    inner = super

    product = context["product"]
    variant = context["variant"]

    case @form_type
    when "create_line_item"
      render_add_to_cart_form(inner, product, variant)
    when "remove_line_item"
      render_remove_from_cart_form(inner)
    when "clear_cart"
      render_clear_cart_form(inner)
    when "enquiry_form"
      render_enquiry_form(inner, product)
    when "item_selections"
      render_item_selections_form(inner)
    else
      render_generic_form(inner, @form_type)
    end
  end

  private

  def render_add_to_cart_form(inner, product, variant)
    product_id = product&.respond_to?(:id) ? product.id : "1"
    variant_id = variant&.respond_to?(:id) ? variant.id : "101"

    <<~HTML
      <form action="/cart/add" method="post" data-controller="add-to-cart">
        <input type="hidden" name="product_id" value="#{product_id}">
        <input type="hidden" name="variant_id" value="#{variant_id}">
        <input type="hidden" name="quantity" value="1">
        #{inner}
      </form>
    HTML
  end

  def render_remove_from_cart_form(inner)
    <<~HTML
      <form action="/cart/remove" method="post">
        <input type="hidden" name="line_item_id" value="item-1">
        #{inner}
      </form>
    HTML
  end

  def render_clear_cart_form(inner)
    <<~HTML
      <form action="/cart/clear" method="post">
        #{inner}
      </form>
    HTML
  end

  def render_enquiry_form(inner, product)
    product_id = product&.respond_to?(:id) ? product.id : "1"

    <<~HTML
      <form action="/enquiry" method="post" data-controller="enquiry-form">
        <input type="hidden" name="product_id" value="#{product_id}">
        #{inner}
      </form>
    HTML
  end

  def render_item_selections_form(inner)
    <<~HTML
      <form action="/selections" method="post">
        #{inner}
      </form>
    HTML
  end

  def render_generic_form(inner, form_type)
    <<~HTML
      <form action="/#{form_type}" method="post">
        #{inner}
      </form>
    HTML
  end
end
