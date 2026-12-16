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

  private

  def cart_quantity(variant)
    @cart_quantities ||=
      current_order&.line_items&.to_h { |item| [ item.variant_id, item.quantity ] } || {}
    @cart_quantities.fetch(variant.id, 0)
  end
end
