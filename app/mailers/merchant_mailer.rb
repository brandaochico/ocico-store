# frozen_string_literal: true

# Tells the store an order is paid and can be packed. Sent once per order,
# when its payment is approved: at checkout for a card (see
# MerchantOrderPaidMailerSubscriber), when Mercado Pago confirms it for Pix and
# Boleto (MercadoPago::PaymentSynchronizer).
#
# Goes to the inbox the store actually reads — the same address customers'
# replies go to (app/overrides/store_mailer_headers.rb) — and replying to it
# writes to the customer.
class MerchantMailer < Spree::BaseMailer
  def order_paid_email(order)
    @order = order
    @store = order.store
    # The approved payment: a card's is authorized (pending), a Pix/Boleto's
    # completed. None on an order paid off entirely by a promotion.
    @payment = order.payments.valid.where(state: %w[pending completed]).order(:id).last
    @address = order.ship_address
    @admin_link = spree.edit_admin_order_url(order)
    # Held in the Sacolinha: pack it away, don't ship it (app/models/sacolinha.rb).
    @held = order.sacolinha_hold?
    # A Sacolinha dispatch: the held items to take out and pack, from their own orders.
    @dispatch = order.sacolinha_dispatch?

    mail(to: StoreMailerHeaders.reply_to_address, reply_to: order.email, from: from_address(@store),
         subject: t(subject_key, number: order.number, total: order.display_total))
  end

  private

  def subject_key
    if @held then ".subject_held"
    elsif @dispatch then ".subject_dispatch"
    else ".subject"
    end
  end
end
