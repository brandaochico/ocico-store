# frozen_string_literal: true

# The Sacolinha on Spree::Order (see app/models/sacolinha.rb):
#
# - #sacolinha_hold? — a purchase held in the bag: its shipment uses the
#   "Guardar na Sacolinha" method. `sacolinha_holds` finds the completed ones.
# - #sacolinha_dispatch? (a column) — the order ships held items; its
#   #sacolinha_items are those items' line items, from their own orders.
module SacolinhaOrder
  def self.prepended(base)
    # This file can run twice (Deface `load`s it, Zeitwerk may require it
    # again), and a second pass would declare everything twice.
    return if base.reflect_on_association(:sacolinha_dispatch_items)

    base.has_many :sacolinha_dispatch_items, class_name: "Sacolinha::DispatchItem",
      foreign_key: :dispatch_order_id, inverse_of: :dispatch_order, dependent: :destroy
    base.has_many :sacolinha_items, through: :sacolinha_dispatch_items, source: :line_item

    base.scope :sacolinha_holds, -> {
      hold_methods = Spree::ShippingMethod.joins(:calculator)
        .where(spree_calculators: { type: "Sacolinha::HoldCalculator" }).select(:id)
      held_shipments = Spree::Shipment.joins(:shipping_rates)
        .where(spree_shipping_rates: { selected: true, shipping_method_id: hold_methods }).select(:order_id)

      complete.where.not(state: "canceled").where(id: held_shipments)
    }
  end

  def sacolinha_hold?
    shipments.any? && shipments.all? { |shipment| Sacolinha.hold_method?(shipment.shipping_method) }
  end

  # The line items to show for the order: a dispatch's own is a placeholder
  # (Sacolinha::Setup.dispatch_variant), what it ships are the held items.
  def displayed_line_items
    sacolinha_dispatch? ? sacolinha_items.includes(:order, variant: [ :images, :product ]) : line_items
  end

  # Starts the 45 days once the purchase is paid (a card once captured, a
  # Pix/Boleto once Mercado Pago confirms it). Called on every recalculation
  # and on completion (SacolinhaSubscriber); only the first paid one counts.
  def start_sacolinha_hold!
    return if sacolinha_held_until || !completed? || canceled? || !paid? || !sacolinha_hold?

    update_column(:sacolinha_held_until, Sacolinha::HOLD_PERIOD.from_now)
  end

  private

  # The first check before an order completes, before any payment is
  # processed: a dispatch's held items must still be there to ship.
  def validate_line_item_availability
    return false if sacolinha_dispatch? && !Sacolinha::Dispatch.lock_items_available(self)

    super
  end

  ::Spree::Order.prepend self
end
