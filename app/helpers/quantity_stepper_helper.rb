# frozen_string_literal: true

# Stock limits for the quantity stepper (shared/_quantity_stepper) on the
# product page and in the cart. The store's stock items are backorderable,
# so `can_supply?` is always true and says nothing about what's on the
# shelf — the stepper caps at the units actually on hand instead.
module QuantityStepperHelper
  # Units of the variant on hand, or nil when it doesn't track inventory
  # (no cap at all).
  def stock_limit(variant)
    return unless variant.should_track_inventory?

    [ variant.total_on_hand, 0 ].max
  end

  # What the product page may still add: on hand minus what's already in the
  # cart, so adding twice can't push the cart past the stock either.
  def addable_quantity(variant)
    limit = stock_limit(variant)
    return if limit.nil?

    [ limit - cart_quantity(variant), 0 ].max
  end

  # data-* attributes the product page's stepper reads off the selected
  # variant (its radio, or the hidden master field) whenever it changes.
  def quantity_stepper_stock_data(variant)
    {
      stock: addable_quantity(variant).to_s,
      sold_out: stock_limit(variant)&.zero?.to_s
    }
  end

  # The product page is fragment-cached per product (products/show), but the
  # counter's limit subtracts what's in *this* visitor's cart — so the cart's
  # quantities of the product's variants must be part of the key, or the first
  # visitor's cart decides everyone's limit. Stock changes need nothing extra:
  # they touch the variant, which touches the product.
  def cart_quantities_cache_key(product)
    product.variants_including_master.ids.filter_map do |id|
      quantity = cart_quantity_by_id(id)
      "#{id}x#{quantity}" if quantity.positive?
    end.join(",")
  end

  private

  def cart_quantity_by_id(variant_id)
    cart_quantities.fetch(variant_id, 0)
  end

  def cart_quantities
    @cart_quantities ||=
      current_order&.line_items&.to_h { |item| [ item.variant_id, item.quantity ] } || {}
  end

  def cart_quantity(variant)
    cart_quantity_by_id(variant.id)
  end
end
