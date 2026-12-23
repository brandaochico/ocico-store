# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# The admin's order page asks the API for the order and only shows its
# shipments, with the "Ship" button, once it answers.
RSpec.describe "An order in the API", type: :request do
  let(:order) { create(:order_ready_to_ship) }
  let(:admin) { create(:admin_user).tap(&:generate_spree_api_key!) }

  def fetch_order
    get "/api/orders/#{order.number}", headers: { "Authorization" => "Bearer #{admin.spree_api_key}" }, as: :json
  end

  [ MercadoPago::PixPaymentMethod, MercadoPago::BoletoPaymentMethod ].each do |payment_method_class|
    it "answers when paid with #{payment_method_class.name.demodulize}, without the payer's document" do
      payment_method = payment_method_class.create!(name: "Mercado Pago")
      source = MercadoPago::PaymentSource.create!(payment_method:, payer_document: "52998224725", mp_order_id: "ORD1")
      order.payments.first.update!(payment_method:, source:)

      fetch_order

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["shipments"].size).to eq(1)
      expect(response.parsed_body["payments"].first["source"]).to include("mp_order_id" => "ORD1")
      expect(response.body).not_to include("52998224725")
    end
  end

  # The same trap for whichever payment method comes next.
  it "has a source view for every payment method the store seeds" do
    [ MercadoPago::PixPaymentMethod, MercadoPago::BoletoPaymentMethod, SolidusStripe::PaymentMethod ].each do |payment_method_class|
      partial = "spree/api/payments/source_views/#{payment_method_class.new.partial_name}"
      expect(Spree::Api::OrdersController.new.lookup_context.exists?(partial, [], true, formats: [ :json ])).to be(true), partial
    end
  end
end
