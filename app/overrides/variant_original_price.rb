# frozen_string_literal: true

# "Preço original" (spree_variants.original_price): a variant's price before a
# sale, in the store's currency. Higher than the price, it puts the variant on
# sale: the original is shown struck through in light gray and the price, in
# Vintage and dark green, under it — on the product page, the product cards,
# the home page's blocks and the cart (shared/_price_tag). Blank, or not above
# the price, shows the price alone.
#
# Only a display: the price is still what's charged, and checkout, the order
# summary and the order emails show it alone. To put a variant on sale, lower
# its price and keep the old one here. Not the cost price, which is the
# landed cost, for margins (docs/ARCHITECTURE.md, "Import duty").
#
# Per variant (each condition of a card can have its own sale); the product's
# own field is its master's, like price and cost price.
module VariantOriginalPrice
  def self.prepended(base)
    # This file can run twice (Deface `load`s it, Zeitwerk may require it
    # again), and a second pass would add the validation twice.
    return if base.validators_on(:original_price).any?

    base.validates :original_price, numericality: { greater_than: 0 }, allow_nil: true
  end

  # The struck-through price, or nil when the variant isn't on sale.
  def original_price_money(pricing_options)
    price = price_for_options(pricing_options)&.money or return
    return unless original_price && original_price > price.to_d

    Spree::Money.new(original_price, currency: pricing_options.currency)
  end

  ::Spree::Variant.prepend self
  ::Spree::Product.delegate :original_price, :original_price=, to: :find_or_build_master

  [ ::Spree::PermittedAttributes.product_attributes, ::Spree::PermittedAttributes.variant_attributes ].each do |permitted|
    permitted << :original_price unless permitted.include?(:original_price)
  end
end
