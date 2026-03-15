# frozen_string_literal: true

require "liquid"

# Simple pass-through/stub tags for Easol-specific tags that don't need
# realistic output in the dev environment.

# {% cache ... %} ... {% endcache %} — just renders the inner content
class CacheTag < Liquid::Block
  def render(context)
    super
  end
end

# {% easol_badge %} — renders a simple attribution badge
class EasolBadgeTag < Liquid::Tag
  def render(_context)
    '<a href="https://easol.com" class="easol-badge" target="_blank" rel="noopener">Powered by Easol</a>'
  end
end

# {% json var_name %} { ... } {% endjson %} — parses JSON and sets context var
class JsonTag < Liquid::Block
  def initialize(tag_name, markup, options)
    super
    @var_name = markup.strip
  end

  def render(context)
    json_str = super
    parsed = JSON.parse(json_str.strip)
    context[@var_name] = parsed
    ""
  rescue JSON::ParserError
    ""
  end
end

# {% cart_timer ... %} — renders a countdown timer stub
class CartTimerTag < Liquid::Tag
  def render(_context)
    <<~HTML.strip
      <div class="cart-timer" data-controller="countdown-timer">
        <span class="cart-timer__time">14:59</span>
        <span class="cart-timer__label">remaining to complete your booking</span>
      </div>
    HTML
  end
end

# {% cart_timer_add_time ... %} — renders add time button stub
class CartTimerAddTimeTag < Liquid::Tag
  def render(_context)
    '<button class="cart-timer-add-time" data-controller="countdown-timer-add-time">Add more time</button>'
  end
end

# {% product_search ... %} ... {% endproduct_search %} — sets context with products
class ProductSearchTag < Liquid::Block
  def render(context)
    products = context.registers[:fixtures]&.dig("products") || []
    context["result"] = OpenStruct.new(
      items: products,
      size: products.length
    )
    context["paginate"] = build_paginate(products.length)
    super
  end

  private

  def build_paginate(total)
    OpenStruct.new(
      total_count: total,
      current_page: 1,
      total_pages: 1,
      items: total
    )
  end
end

# {% experience_slot_calendar ... %} ... {% endexperience_slot_calendar %}
class ExperienceSlotCalendarTag < Liquid::Block
  def render(context)
    today = Date.today
    dates = (0...30).map { |i|
      date = today + i
      OpenStruct.new(
        date: date.strftime("%Y-%m-%d"),
        available: i % 7 != 0,
        display: date.strftime("%d %b")
      )
    }
    context["calendar"] = OpenStruct.new(dates: dates)
    super
  end
end

# {% package_availability ... %} ... {% endpackage_availability %}
class PackageAvailabilityTag < Liquid::Block
  def render(context)
    context["result"] = OpenStruct.new(
      is_available: true,
      price: OpenStruct.new(amount: "£1,295", fractional: 129500),
      adult_counts: [1, 2, 3, 4]
    )
    super
  end
end

# {% package_price ... %} ... {% endpackage_price %}
class PackagePriceTag < Liquid::Block
  def render(context)
    context["result"] = OpenStruct.new(
      price: OpenStruct.new(amount: "£1,295", fractional: 129500),
      fees: OpenStruct.new(amount: "£0", fractional: 0),
      price_with_fees: OpenStruct.new(amount: "£1,295", fractional: 129500)
    )
    super
  end
end

# {% booking_summary_table %} — stub
class BookingSummaryTableTag < Liquid::Tag
  def render(_context)
    <<~HTML.strip
      <table class="booking-summary-table">
        <tr><th>Item</th><th>Qty</th><th>Price</th></tr>
        <tr><td>Arctic Northern Lights Adventure</td><td>2</td><td>£2,590</td></tr>
        <tfoot><tr><td colspan="2"><strong>Total</strong></td><td><strong>£2,590</strong></td></tr></tfoot>
      </table>
    HTML
  end
end

# {% dynamic_package_booking_price ... %} — stub
class DynamicPackageBookingPriceTag < Liquid::Tag
  def render(_context)
    '<span class="dynamic-price" data-controller="dynamic-package-price">£1,295</span>'
  end
end

# {% input field, ... %} — renders a form input
class InputTag < Liquid::Tag
  def initialize(tag_name, markup, options)
    super
    @markup = markup.strip
  end

  def render(context)
    field_name = @markup.split(/\s*,\s*/).first&.strip || "field"
    field = context[field_name]
    name = field.respond_to?(:name) ? field.name : field_name

    <<~HTML.strip
      <input type="text" name="#{name}" class="input">
    HTML
  end
end

# {% label field, ... %} — renders a form label
class LabelTag < Liquid::Tag
  def initialize(tag_name, markup, options)
    super
    @markup = markup.strip
  end

  def render(context)
    field_name = @markup.split(/\s*,\s*/).first&.strip || "field"
    field = context[field_name]
    label = field.respond_to?(:label) ? field.label : field_name.capitalize

    <<~HTML.strip
      <label class="label">#{label}</label>
    HTML
  end
end

# {% experience_slot_search ... %} ... {% endexperience_slot_search %}
class ExperienceSlotSearchTag < Liquid::Block
  def render(context)
    context["result"] = OpenStruct.new(items: [], size: 0)
    context["paginate"] = OpenStruct.new(total_count: 0, current_page: 1, total_pages: 0)
    super
  end
end

# {% packages_search_and_calendar ... %} ... {% endpackages_search_and_calendar %}
class PackagesSearchAndCalendarTag < Liquid::Block
  def render(context)
    today = Date.today
    context["calendar"] = OpenStruct.new(
      dates: (0...30).map { |i|
        date = today + i
        OpenStruct.new(date: date.strftime("%Y-%m-%d"), available: i % 7 != 0)
      }
    )
    context["result"] = OpenStruct.new(start_times: [], size: 0)
    super
  end
end

# {% package_step_product_search ... %} ... {% endpackage_step_product_search %}
class PackageStepProductSearchTag < Liquid::Block
  def render(context)
    products = context.registers[:fixtures]&.dig("products") || []
    context["result"] = OpenStruct.new(items: products, size: products.length)
    super
  end
end
