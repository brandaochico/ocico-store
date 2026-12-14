# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe MerchantOrderPaidMailerSubscriber do
  let!(:store) { create(:store) }
  let(:order) { create(:completed_order_with_totals, store:) }

  def finalize
    Spree::Bus.publish(:order_finalized, order:)
  end

  it "emails the store when an order paid by card completes" do
    create(:payment, order:, state: "pending", amount: order.total)

    expect { finalize }.to have_enqueued_mail(MerchantMailer, :order_paid_email).with(order)
  end

  it "waits for Mercado Pago to confirm a Pix/Boleto — completing the order only creates the charge" do
    pix = MercadoPago::PixPaymentMethod.create!(name: "Pix", preferences: { access_token: "APP_USR-spec" })
    create(:payment, order:, payment_method: pix, state: "pending", amount: order.total)

    expect { finalize }.not_to have_enqueued_mail(MerchantMailer, :order_paid_email)
  end
end
