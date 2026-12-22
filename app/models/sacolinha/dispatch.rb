# frozen_string_literal: true

module Sacolinha
  # A dispatch: the order that ships held items together, its total being the
  # freight. Created from /sacolinha ("Ir para o pagamento") and checked out
  # like any order — address, delivery, payment, confirm — while the
  # customer's cart stays as it was (SacolinhaDispatchCheckout).
  #
  # Its one line item is the hidden, free Sacolinha::Setup.dispatch_variant;
  # what it ships are its #sacolinha_items, the held line items picked. They
  # are checked again, under lock, right before the dispatch completes
  # (#lock_items_available): another dispatch may have taken them, or they
  # may have expired, since the page was loaded.
  module Dispatch
    module_function

    # A new dispatch for these items, or `reuse` (the one already in checkout
    # this session) re-pointed at them.
    def prepare!(user:, line_items:, store:, currency:, reuse: nil)
      order = reuse if reuse&.sacolinha_dispatch? && !reuse.completed? && reuse.user_id == user.id
      order ||= Spree::Order.create!(
        user:, email: user.email, store:, currency:, created_by: user,
        # Never the customer's cart: Solidus finds the cart (and merges
        # orders on login) among frontend-viewable orders only.
        frontend_viewable: false,
        sacolinha_dispatch: true
      )

      Spree::Order.transaction do
        order.sacolinha_dispatch_items.delete_all
        line_items.each { |line_item| order.sacolinha_dispatch_items.create!(line_item:) }
        order.sacolinha_dispatch_items.reset
        order.sacolinha_items.reset

        variant = Sacolinha::Setup.dispatch_variant
        order.contents.add(variant, 1) unless order.line_items.any? { |item| item.variant_id == variant.id }
        # Back to the address step, whatever step a reused one had reached:
        # the CEP or the items may have changed.
        order.update_columns(state: "cart", updated_at: Time.current)
        order.next!
      end
      order
    end

    # When the dispatch's package ships (the admin's "Ship", SacolinhaSubscriber
    # on carton_shipped), its held items ship too, in their own orders: to the
    # dispatch's address, with its carrier and tracking number, without the
    # shipment email (the dispatch's is the one the customer gets). Their
    # shipments become "shipped" once nothing in them is left to ship.
    def ship_held_items!(order, carton)
      units = Spree::InventoryUnit.where(line_item_id: order.sacolinha_item_ids, state: "on_hand")
        .includes(:shipment, line_item: :order).to_a

      units.group_by { |unit| unit.line_item.order }.each do |held_order, held_units|
        held_order.shipping.ship(
          inventory_units: held_units,
          stock_location: held_units.first.shipment.stock_location,
          address: order.ship_address,
          shipping_method: carton.shipping_method,
          external_number: carton.external_number,
          tracking_number: carton.tracking,
          suppress_mailer: true
        )
      end
    end

    # Before completing: every item still held and free, the line items
    # locked so two dispatches completing at once can't both take one.
    def lock_items_available(order)
      items = order.sacolinha_items.to_a
      return false if items.empty?

      Spree::LineItem.where(id: items.map(&:id)).lock.load
      available = Sacolinha::Bag.new(order.user).available_line_items(items.map(&:id))
      return true if available

      order.errors.add(:base, I18n.t("checkout.sacolinha.items_unavailable"))
      false
    end
  end
end
