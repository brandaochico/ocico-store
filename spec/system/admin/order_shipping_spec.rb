# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe "Shipping an order from its admin page", type: :system, js: true do
  include Devise::Test::IntegrationHelpers

  it "ships an order paid with Pix" do
    order = create(:order_ready_to_ship)
    payment_method = MercadoPago::PixPaymentMethod.create!(name: "Pix")
    source = MercadoPago::PaymentSource.create!(payment_method:, mp_order_id: "ORD1")
    order.payments.first.update!(payment_method:, source:)
    sign_in(create(:admin_user).tap(&:generate_spree_api_key!), scope: :spree_admin)

    visit spree.edit_admin_order_path(order)
    find(".ship-shipment-button").click

    expect(page).to have_css("#shipment_status", text: /enviado|shipped/i)
    expect(order.reload.shipment_state).to eq("shipped")
  end
end
