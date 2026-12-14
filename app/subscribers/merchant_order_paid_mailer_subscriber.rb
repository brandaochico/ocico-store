# frozen_string_literal: true

# Emails the store when a completed order is already paid — a card's
# authorization happens before Solidus completes the order, so completion is
# its approval. Registered in config/initializers/spree.rb.
#
# Pix and Boleto are skipped here: completing the order only creates the
# charge, and the customer may never pay it. MercadoPago::PaymentSynchronizer
# sends the email when Mercado Pago confirms the payment instead.
class MerchantOrderPaidMailerSubscriber
  include Omnes::Subscriber

  handle :order_finalized,
    with: :notify_store,
    id: :merchant_order_paid_mailer_notify_store

  def notify_store(event)
    order = event[:order]
    return if awaiting_mercado_pago_payment?(order)

    MerchantMailer.order_paid_email(order).deliver_later
  end

  private

  def awaiting_mercado_pago_payment?(order)
    order.payments.valid.any? { |payment| payment.payment_method.is_a?(MercadoPago::PaymentMethod) }
  end
end
