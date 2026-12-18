# frozen_string_literal: true

# The variant whose price a product shows wherever it's listed — the product
# cards, the home page's blocks and banner, the featured cards — and that the
# product page opens on: its first variant, as Solidus orders them (by
# position, among those with options and a price), or the master for a product
# without variants. A product with variants isn't sold as its master, so the
# master's price and "Preço original" mean nothing to a buyer there: cards
# used to show them, and a variant on sale showed on the cards at its old
# price, not struck through (Booster Gem Pack Vol. 6, 2026-12-18).
#
# ProductSort.card_price is the same pick in SQL, for sorting and the price
# range. ProductOptionsHelper#default_variant (the tab the page opens on) is
# this.
module ProductCardVariant
  # Every variant the product page has a tab for, in tab order — the ones a
  # listing card pages through (ProductCardComponent) — or just the master for
  # a product without variants.
  def card_variants(pricing_options = ::Spree::Config.default_pricing_options)
    @card_variants ||= {}
    @card_variants[pricing_options.cache_key] ||= variants_and_option_values_for(pricing_options).presence || [ master ]
  end

  def card_variant(pricing_options = ::Spree::Config.default_pricing_options)
    card_variants(pricing_options).first
  end

  def card_price(pricing_options = ::Spree::Config.default_pricing_options)
    card_variant(pricing_options).price_for_options(pricing_options)&.money
  end

  # Struck through above the price when that variant is on sale
  # (app/overrides/variant_original_price.rb); nil when it isn't.
  def card_original_price(pricing_options = ::Spree::Config.default_pricing_options)
    card_variant(pricing_options).original_price_money(pricing_options)
  end

  def reload(...)
    @card_variants = nil
    super
  end

  ::Spree::Product.prepend self
end
