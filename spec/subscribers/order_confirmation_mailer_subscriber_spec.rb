# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe OrderConfirmationMailerSubscriber do
  let!(:store) { create(:store) }
  let(:order) { create(:completed_order_with_totals, store:).tap { _1.update_column(:confirmation_delivered, false) } }

  def finalize
    Spree::Bus.publish(:order_finalized, order:)
  end

  def pay_with(payment_method, **attributes)
    create(:payment, order:, payment_method:, amount: order.total, **attributes)
  end

  it "confirms an order paid by card as it completes, once" do
    create(:payment, order:, state: "pending", amount: order.total)

    expect { 2.times { finalize } }.to have_enqueued_mail(Spree::OrderMailer, :confirm_email).with(order).once
  end

  it "waits for a Pix to be paid" do
    pay_with(MercadoPago::PixPaymentMethod.create!(name: "Pix"), state: "pending")

    expect { finalize }.not_to have_enqueued_mail(Spree::OrderMailer, :confirm_email)
    expect(order.reload.confirmation_delivered).to be(false)
  end

  it "doesn't wait for a Boleto" do
    pay_with(MercadoPago::BoletoPaymentMethod.create!(name: "Boleto"), state: "pending")

    expect { finalize }.to have_enqueued_mail(Spree::OrderMailer, :confirm_email).with(order)
  end

  it "says the payment went through once the order is paid" do
    body = -> { Spree::OrderMailer.confirm_email(order).text_part.body.to_s }
    expect(body.call).to include("Recebemos o seu pedido.")

    order.update_column(:payment_state, "paid")
    expect(body.call).to include("Recebemos o seu pagamento e o seu pedido está confirmado.")
  end
end
