# frozen_string_literal: true

# Emails the customer their order's confirmation, in place of Solidus's
# Spree::OrderConfirmationMailerSubscriber (swapped in config/initializers/spree.rb).
#
# Same as Solidus's, on completion, except for Pix: completing the order only
# creates the charge, and "order confirmed" before paying was confusing —
# there's no separate payment email. MercadoPago::PaymentSynchronizer sends it
# once Mercado Pago confirms the payment. The stock is held meanwhile, as ever.
class OrderConfirmationMailerSubscriber
  include Omnes::Subscriber

  handle :order_finalized,
    with: :send_confirmation_email,
    id: :order_confirmation_mailer_send_confirmation_email

  # Once per order.
  def self.deliver(order)
    return if order.confirmation_delivered?

    Spree::Config.order_mailer_class.confirm_email(order).deliver_later
    order.update_column(:confirmation_delivered, true)
  end

  def send_confirmation_email(event)
    order = event[:order]
    return if awaiting_pix?(order)

    self.class.deliver(order)
  end

  private

  def awaiting_pix?(order)
    order.payments.valid.any? { |payment| payment.pending? && payment.payment_method.is_a?(MercadoPago::PixPaymentMethod) }
  end
end
