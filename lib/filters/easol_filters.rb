# frozen_string_literal: true

# Adapted from Easol's app/filters/ — Rails dependencies removed.
module EasolFilters
  CURRENCY_SYMBOLS = {
    "GBP" => "£",
    "USD" => "$",
    "EUR" => "€",
    "AUD" => "A$",
    "CAD" => "C$",
    "CHF" => "CHF ",
    "JPY" => "¥",
    "SEK" => "kr",
    "NOK" => "kr",
    "DKK" => "kr"
  }.freeze

  # Money formatting — simplified implementation without the money gem.
  # @param input [Integer, String, Float] amount in cents/smallest unit
  # @param options [Hash]
  def money(input, options = {})
    options = {} unless options.is_a?(Hash)
    currency_code = @context.registers["currency_code"] || "GBP"
    symbol = CURRENCY_SYMBOLS[currency_code] || currency_code + " "

    amount = input.to_f / 100.0

    if options["no_cents_if_whole"] && amount == amount.to_i
      "#{symbol}#{amount.to_i}"
    else
      "#{symbol}#{"%.2f" % amount}"
    end
  end

  def extract_money_decimal(value)
    value = value.to_s
    value = value.gsub(",", "") unless value.include?(".")
    value.gsub(/[^0-9.]/, "").to_f
  rescue StandardError
    0.0
  end

  def apply_promotion(price, _promotion_drop = nil)
    price
  end

  # @param input [String]
  # @return [String] parameterized slug
  def parameterize(input)
    input.to_s
      .downcase
      .gsub(/[^a-z0-9\s-]/, "")
      .strip
      .gsub(/[\s_]+/, "-")
      .gsub(/-{2,}/, "-")
  end

  # @param number [Integer]
  # @param singular [String]
  # @param plural [String]
  def pluralize(number, singular, plural = nil)
    if number == 1
      singular
    else
      plural || simple_pluralize(singular)
    end
  end

  # @param input [Array<String>]
  def to_sentence(input)
    return input unless input.is_a?(Array)

    case input.length
    when 0 then ""
    when 1 then input[0].to_s
    when 2 then "#{input[0]} and #{input[1]}"
    else "#{input[0..-2].join(", ")}, and #{input[-1]}"
    end
  end

  # @param input [Enumerable]
  # @param property [String]
  def group_by(input, property)
    return input unless input.respond_to?(:group_by)

    input.group_by { |item|
      item.respond_to?(property) ? item.send(property) : item.dig(property)
    }.map { |name, items|
      { "name" => name, "items" => items, "size" => items.size }
    }
  end

  def group_by_exp(input, variable_name, expression)
    return input unless input.respond_to?(:group_by)

    parsed = Liquid::Variable.new(expression, Liquid::ParseContext.new)

    @context.stack {
      input.group_by { |item|
        @context[variable_name] = item
        parsed.render(@context)
      }.map { |name, items|
        { "name" => name, "items" => items, "size" => items.size }
      }
    }
  end

  def link_to(title, link)
    %(<a href="#{link}">#{title}</a>)
  end

  def default_pagination(paginate)
    return "" unless paginate.is_a?(Hash)

    html = []
    html << %(<span class="prev">#{link_to(paginate["previous"]["title"], paginate["previous"]["link"])}</span>) if paginate["previous"]

    paginate["parts"]&.each do |part|
      html << if part["is_link"]
        %(<span class="page">#{link_to(part["title"], part["link"])}</span>)
      elsif part["title"].to_i == paginate["current_page"].to_i
        %(<span class="page current">#{part["title"]}</span>)
      else
        %(<span class="deco">#{part["title"]}</span>)
      end
    end

    html << %(<span class="next">#{link_to(paginate["next"]["title"], paginate["next"]["link"])}</span>) if paginate["next"]
    html.join(" ")
  end

  def ab_test(_experiment)
    "control"
  end

  private

  def simple_pluralize(word)
    return word if word.nil? || word.empty?

    if word.end_with?("s", "x", "z", "ch", "sh")
      "#{word}es"
    elsif word.end_with?("y") && !%w[a e i o u].include?(word[-2])
      "#{word[0..-2]}ies"
    else
      "#{word}s"
    end
  end
end
