# frozen_string_literal: true

# Held purchases ("Sacolinha") for specs. Include it in an example group:
# it builds on FactoryBot's methods. Require it where needed, like
# melhor_envio_api.rb.
module SacolinhaSpecHelpers
  def hold_shipping_method
    Sacolinha::Setup.hold_shipping_method
  end

  # Puts an order's shipments on "Guardar na Sacolinha", as choosing it at
  # the delivery step does.
  def hold!(order)
    method = hold_shipping_method
    order.shipments.each do |shipment|
      shipment.shipping_rates.update_all(selected: false)
      shipment.shipping_rates.create!(shipping_method: method, cost: 0, selected: true)
      shipment.update_columns(cost: 0)
    end
    order.shipments.reload
    order.recalculate
    order
  end

  # A completed held purchase; paid (by check, completed at once) unless
  # paid: false, which leaves it like a Pix still waiting to be paid.
  def create_held_order(user:, paid: true, line_items_count: 1, **attributes)
    order = create(:completed_order_with_totals, user:, line_items_count:, **attributes)
    hold!(order)
    create(:payment, order:, amount: order.total, state: "completed") if paid
    order.reload
  end
end
