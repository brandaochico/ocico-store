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
class SacolinhaSubscriber
  include Omnes::Subscriber

  handle :order_finalized, with: :order_finalized, id: :sacolinha_order_finalized
  handle :order_recalculated, with: :order_recalculated, id: :sacolinha_order_recalculated

  def order_finalized(event)
    order = event[:order]
    return unless order.sacolinha_hold?

    order.start_sacolinha_hold!
    Sacolinha::CapturePaymentsJob.perform_later(order) if Sacolinha::CapturePaymentsJob.capturable(order).any?
  end

  def order_recalculated(event)
    order = event[:order]
    order.start_sacolinha_hold! if order.completed? && order.sacolinha_held_until.nil?
  end
end
