# frozen_string_literal: true

module Sacolinha
  # Captures a held purchase's card payment right after checkout (see
  # SacolinhaSubscriber). Pix and Boleto are never captured here: they are
  # "pending" until paid, and Mercado Pago's confirmation completes them.
  class CapturePaymentsJob < ApplicationJob
    queue_as :critical

    # A gateway hiccup is retried; a card that can't be captured after that
    # is left authorized, for the store to capture (or void) in the admin.
    retry_on Spree::Core::GatewayError, wait: :polynomially_longer, attempts: 5

    def self.capturable(order)
      order.payments.pending.reject do |payment|
        payment.payment_method.is_a?(MercadoPago::PaymentMethod) || payment.response_code.blank?
      end
    end

    def perform(order)
      self.class.capturable(order).each(&:capture!)
    end
  end
end
