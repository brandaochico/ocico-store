# frozen_string_literal: true

# A price as the storefront shows it beside a product's photo: alone, or — on
# sale (app/overrides/variant_original_price.rb) — the original price struck
# through in light gray, in the surrounding font, above the price in Vintage
# and dark green. Checkout, the order summary and the emails show the price
# alone, never this.
module PriceTagHelper
  ORIGINAL_CLASS = "text-gray-400 decoration-gray-400"
  SALE_CLASS = "font-heading text-sale"

  # price, original: Spree::Money; original nil when not on sale.
  # price_class: the price's classes off sale (on sale it takes SALE_CLASS).
  # align_class: which side the two lines line up on (items-start/items-end).
  # original_class/sale_class: the colours, for a background they don't suit.
  def price_tag(price, original: nil, price_class: nil, align_class: "items-start",
                original_class: ORIGINAL_CLASS, sale_class: SALE_CLASS, **options)
    extra_class = options.delete(:class)
    return content_tag(:span, price.to_html, class: class_names(price_class, extra_class), **options) unless original

    content_tag(:span, class: class_names("inline-flex flex-col leading-tight", align_class, extra_class), **options) do
      safe_join([
        content_tag(:s, class: original_class) do
          content_tag(:span, t("storefront.product.original_price"), class: "sr-only") + original.to_html
        end,
        content_tag(:span, class: sale_class) do
          content_tag(:span, t("storefront.product.sale_price"), class: "sr-only") + price.to_html
        end
      ])
    end
  end

  # A cart line's struck-through prices — [each, line total] — when its
  # variant is on sale against the price the line was added at; nil otherwise.
  def line_item_original_prices(line_item)
    original = line_item.variant.original_price
    return unless original && original > line_item.price

    each = Spree::Money.new(original, currency: line_item.currency)
    [ each, Spree::Money.new(original * line_item.quantity, currency: line_item.currency) ]
  end
end
