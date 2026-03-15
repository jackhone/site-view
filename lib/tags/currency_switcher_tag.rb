# frozen_string_literal: true

require "liquid"

# Stub for {% currency_switcher %}
# Renders a currency selector form.
class CurrencySwitcherTag < Liquid::Tag
  CURRENCY_NAMES = {
    "GBP" => "British Pound (£)",
    "USD" => "US Dollar ($)",
    "EUR" => "Euro (€)",
    "AUD" => "Australian Dollar (A$)",
    "CAD" => "Canadian Dollar (C$)",
    "CHF" => "Swiss Franc (CHF)",
    "JPY" => "Japanese Yen (¥)",
    "SEK" => "Swedish Krona (kr)",
    "NOK" => "Norwegian Krone (kr)",
    "DKK" => "Danish Krone (kr)"
  }.freeze

  def render(context)
    company = context["company"]
    current_currency = context.registers["currency_code"] || "GBP"

    currencies = extract_currencies(company)
    options = currencies.map { |code|
      selected = code == current_currency ? " selected" : ""
      %(<option value="#{code}"#{selected}>#{CURRENCY_NAMES[code] || code}</option>)
    }.join("\n      ")

    <<~HTML
      <form class="currency-switcher" action="/set_currency" method="post">
        <label class="currency-switcher__label" for="currency-select">Currency</label>
        <select id="currency-select" class="currency-switcher__select" name="currency" onchange="this.form.submit()">
          #{options}
        </select>
      </form>
    HTML
  end

  private

  def extract_currencies(company)
    return %w[GBP USD EUR] unless company

    if company.respond_to?(:currencies)
      Array(company.currencies)
    elsif company.respond_to?(:[])
      Array(company["currencies"])
    else
      %w[GBP USD EUR]
    end
  end
end
