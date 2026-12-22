# frozen_string_literal: true

# Keeps held purchases (see app/models/sacolinha.rb) moving. Registered in
# config/initializers/sacolinha.rb.
#
# - A held purchase paid by card is captured straight away: the card is only
#   authorized at checkout, the store normally captures when it ships, and
#   Stripe drops an authorization after 7 days — a held purchase may wait 45.
# - The 45 days start once the purchase is paid, which for a card is that
#   capture and for Pix/Boleto Mercado Pago's confirmation: both recalculate
#   the order.
# - A dispatch shipped ships the held items in it, in their own orders.
class SacolinhaSubscriber
  include Omnes::Subscriber

  handle :order_finalized, with: :order_finalized, id: :sacolinha_order_finalized
  handle :order_recalculated, with: :order_recalculated, id: :sacolinha_order_recalculated
  handle :carton_shipped, with: :carton_shipped, id: :sacolinha_carton_shipped

  def order_finalized(event)
    order = event[:order]
    return unless order.sacolinha_hold?

    order.start_sacolinha_hold!
    Sacolinha::CapturePaymentsJob.perform_later(order) if Sacolinha::CapturePaymentsJob.capturable(order).any?
  end

  # A dispatch shipped: so did the held items in it (Sacolinha::Dispatch.ship_held_items!).
  def carton_shipped(event)
    carton = event[:carton]
    carton.orders.select(&:sacolinha_dispatch?).each { |order| Sacolinha::Dispatch.ship_held_items!(order, carton) }
  end

  def order_recalculated(event)
    order = event[:order]
    order.start_sacolinha_hold! if order.completed? && order.sacolinha_held_until.nil?
  end
end
