# frozen_string_literal: true

# The Sacolinha ("little bag"): a customer can pay for a purchase's items only
# and leave them held in the store, then later pay one freight to ship items
# from several such purchases together. See "Sacolinha" in
# docs/ARCHITECTURE.md for the whole flow; the pieces:
#
# - A *held purchase* is an ordinary completed order whose shipment uses the
#   "Guardar na Sacolinha" shipping method (Sacolinha::HoldCalculator, R$ 0).
#   Its stock is taken like any order's; it just isn't shipped.
# - Once its payment is confirmed it is held for HOLD_PERIOD
#   (spree_orders.sacolinha_held_until); whatever is still in the bag then goes
#   back to stock and is refunded (Sacolinha::Expiry), with a reminder email
#   REMINDER_BEFORE that.
# - A *dispatch* is an order whose total is the freight for a set of held
#   items (spree_orders.sacolinha_dispatch, Sacolinha::DispatchItem).
module Sacolinha
  HOLD_PERIOD = 60.days
  REMINDER_BEFORE = 7.days

  def self.table_name_prefix = "sacolinha_"

  # The "Guardar na Sacolinha" method, found by its calculator so that
  # renaming it in the admin changes nothing. Created by Sacolinha::Setup.
  def self.hold_shipping_method
    Spree::ShippingMethod.joins(:calculator)
      .find_by(spree_calculators: { type: "Sacolinha::HoldCalculator" })
  end

  def self.hold_method?(shipping_method)
    shipping_method&.calculator.is_a?(Sacolinha::HoldCalculator)
  end

  # "92020300" or "92020-300" → "92020-300"; nil for anything else.
  def self.normalize_cep(value)
    digits = value.to_s.gsub(/\D/, "")
    "#{digits[0, 5]}-#{digits[5, 3]}" if digits.length == 8
  end
end
