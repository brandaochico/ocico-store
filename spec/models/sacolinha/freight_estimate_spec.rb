# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"
require Rails.root.join("spec/support/sacolinha")
require Rails.root.join("spec/support/sacolinha_freight")

RSpec.describe Sacolinha::FreightEstimate do
  include SacolinhaSpecHelpers
  include SacolinhaFreightSpecHelpers

  let(:user) { create(:user) }
  let!(:order) { create_held_order(user:, line_items_count: 2) }
  let(:estimate) { described_class.new(line_items: order.line_items, zipcode: "90010-000") }

  before { set_up_melhor_envio(stock_location: order.shipments.first.stock_location) }

  it "offers each carrier Melhor Envio prices, cheapest first, with delivery times" do
    stub_melhor_envio_quote

    expect(estimate.rates.map { |rate| [ rate.shipping_method.name, rate.cost, rate.min_days, rate.max_days ] })
      .to eq([ [ "Correios PAC", 25.40.to_d, 5, 7 ], [ "Correios SEDEX", 41.90.to_d, 1, 2 ] ])
  end

  it "quotes the held items from their stock location's CEP, with the price paid as declared value" do
    request = stub_melhor_envio_quote
    estimate.rates

    expect(request.with { |req|
      body = JSON.parse(req.body)
      body["from"]["postal_code"] == "01310100" && body["to"]["postal_code"] == "90010000" &&
        body["products"].map { _1["insurance_value"] }.sort == order.line_items.map { _1.price.to_f }.sort
    }).to have_been_made.once
  end

  it "falls back to the flat rate when Melhor Envio can't quote" do
    stub_request(:post, MelhorEnvioApi::SANDBOX_URL).to_return(status: 500)

    expect(estimate.rates.map { [ _1.shipping_method.name, _1.cost ] }).to eq([ [ "Entrega padrão", 20 ] ])
  end

  it "never offers holding in the Sacolinha again" do
    hold_shipping_method
    stub_melhor_envio_quote

    expect(estimate.rates.map(&:shipping_method)).not_to include(Sacolinha.hold_shipping_method)
  end
end
