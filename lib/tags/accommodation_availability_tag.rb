# frozen_string_literal: true

require "liquid"

# Stub for {% accommodation_availability variant_id: 101, number_of_months: 3 %}
# Renders a visual calendar grid with open/closed dates.
class AccommodationAvailabilityTag < Liquid::Block
  def initialize(tag_name, markup, options)
    super
    @markup = markup.strip
  end

  def render(context)
    inner = super
    months = extract_months(context)
    product = context["product"]
    slots = extract_slots(product)

    result_days = build_availability_days(slots)
    context["result"] = build_result(result_days)

    inner
  end

  private

  def extract_months(context)
    match = @markup.match(/number_of_months:\s*(\d+)/)
    match ? match[1].to_i : 3
  end

  def extract_slots(product)
    return [] unless product

    if product.respond_to?(:slots)
      product.slots.to_a
    elsif product.respond_to?(:[]) && product["slots"]
      product["slots"].to_a
    else
      []
    end
  end

  def build_availability_days(slots)
    today = Date.today
    days = []

    90.times do |i|
      date = today + i
      date_str = date.strftime("%Y-%m-%d")
      slot = slots.find { |s|
        s_date = s.respond_to?(:date) ? s.date : s["date"]
        s_date.to_s == date_str
      }

      available = if slot
        slot.respond_to?(:available) ? slot.available : slot["available"]
      else
        i % 7 != 0 # weekdays available by default
      end

      days << build_day(date, available)
    end

    days
  end

  def build_day(date, available)
    OpenStruct.new(
      date: date.strftime("%Y-%m-%d"),
      available: available,
      display_date: date.strftime("%d"),
      display_month: date.strftime("%b %Y")
    )
  end

  def build_result(days)
    OpenStruct.new(days: days)
  end
end
