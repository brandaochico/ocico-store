# frozen_string_literal: true

# "Valor de mercado" (spree_products.market_value): what the card goes for
# elsewhere, in the store's currency. Only a product featured on the home page
# (product_home_featured.rb) has one — the featured card shows it struck
# through next to the price, as if on sale (products/_featured_product_card).
# Taking a product off the home page clears it; both admins' fields disable
# themselves while "Destaque na home" is unchecked.
module ProductMarketValue
  def self.prepended(base)
    # This file can run twice (Deface `load`s it, Zeitwerk may require it
    # again), and a second pass would add the callback and validation twice.
    return if base.validators_on(:market_value).any?

    base.before_validation :clear_market_value_unless_featured
    base.validates :market_value, numericality: { greater_than: 0 }, allow_nil: true
  end

  # The featured card shows it next to Spree::Product#card_price
  # (product_card_variant.rb) — or that variant's own original price instead,
  # when it's on sale.
  def market_value_money(pricing_options)
    Spree::Money.new(market_value, currency: pricing_options.currency) if market_value
  end

  private

  def clear_market_value_unless_featured
    self.market_value = nil unless featured?
  end

  permitted = ::Spree::PermittedAttributes.product_attributes
  permitted << :market_value unless permitted.include?(:market_value)

  ::Spree::Product.prepend self
end
