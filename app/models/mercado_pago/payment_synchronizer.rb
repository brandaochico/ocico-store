# frozen_string_literal: true

module MercadoPago
  # Brings one pending Pix/Boleto Spree::Payment in line with its Mercado Pago
  # order: completes it once paid, fails it (and cancels the Spree order,
  # releasing its stock) once it can no longer be paid.
  #
  # Always reads the order's status from the API, never from a webhook body, so
  # a forged or stale notification can't move money state. Idempotent by
  # construction: the transition only runs on a payment that is still pending,
  # checked inside a row lock, so duplicate or concurrent webhook deliveries
  # and the periodic sweep can all call this for the same payment safely.
  class PaymentSynchronizer
    UNPAYABLE_STATUSES = %w[expired canceled failed].freeze

    def initialize(payment)
      @payment = payment
    end

    def call
      return unless @payment.pending? && @payment.response_code.present?

      mp_order = client.get_order(@payment.response_code)
      state_before = @payment.state

      @payment.with_lock do
        next unless @payment.pending?

        case mp_order["status"]
        when "processed" then complete(mp_order)
        when *UNPAYABLE_STATUSES then fail_and_release_stock
        end
      end

      refresh_open_order_pages if @payment.state != state_before
      notify_store_and_customer if @completed_here
    end

    private

    def complete(mp_order)
      paid = BigDecimal(mp_order["total_paid_amount"].presence || "0")

      if paid < @payment.amount
        Rails.logger.error(
          "[MercadoPago] order #{mp_order["id"]} processed with #{paid}, " \
          "less than payment #{@payment.number}'s #{@payment.amount}; leaving it pending"
        )
        return
      end

      @payment.capture_events.create!(amount: @payment.amount)
      @payment.complete!
      @completed_here = true
    end

    def fail_and_release_stock
      @payment.failure!

      order = @payment.order
      return if order.paid? || !order.can_cancel?

      # Cancelling restocks the order's inventory and emails the customer.
      order.cancel!
    end

    # The order page subscribes while a Pix/Boleto is pending (see
    # orders/payment_info/_mercado_pago_*.html.erb). The broadcast carries no
    # order data — it only tells the browser to re-fetch the page, which it
    # does with its own authorization — so the QR code turns into "Pagamento
    # confirmado" (or the cancellation) without the customer reloading.
    # After the lock's transaction, so the re-fetch already sees the new state.
    def refresh_open_order_pages
      Turbo::StreamsChannel.broadcast_refresh_to(@payment.order)
    end

    # Only when this call made the transition — `with_lock` reloads the
    # payment, so a concurrent sync that lost the race also sees it completed,
    # and must not email anyone a second time. The customer's confirmation was
    # waiting for this if they paid with Pix; with Boleto it went out already.
    def notify_store_and_customer
      MerchantMailer.order_paid_email(@payment.order).deliver_later
      OrderConfirmationMailerSubscriber.deliver(@payment.order)
    end

    def client
      Client.new(access_token: @payment.payment_method.preferred_access_token)
    end
  end
end
