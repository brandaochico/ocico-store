# frozen_string_literal: true

# The line above a product's name on its page about the units on hand of the
# variant shown (products/_product_header; each variant radio carries its own,
# swapped in by variant_price_controller.js as the tabs change). One unit:
# "🔥 Última Unidade", in Vintage and the fire emoji's orange; more:
# "Unidades disponíveis: X", in Compagnon and the sale price's dark green.
# Nothing for a single card ("Cartas Avulsas" — almost always one of each, so
# it would say "last unit" on every card), a variant that's sold out (the page
# says so already) or one that doesn't track inventory. Units on hand, not
# minus this visitor's cart: it's what the store has. Owner's spec, 2026-12-18.
module StockNoticeHelper
  def stock_notice(product, variant)
    return if SinglesCatalog.single?(product)

    on_hand = stock_limit(variant) # QuantityStepperHelper
    return if on_hand.nil? || on_hand.zero?

    if on_hand == 1
      content_tag(:span, t("storefront.product.stock.last_unit"), class: "font-heading text-ember text-body-md lg:text-body-lg")
    else
      content_tag(:span, t("storefront.product.stock.available", count: on_hand), class: "font-body text-sale text-body-md lg:text-body-lg")
    end
  end
end
