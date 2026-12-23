# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe "Checkout with a Brazilian address", type: :request, with_signed_in_user: true do
  let(:user) { order.user }
  let(:order) { create(:order_with_line_items, state: "address", bill_address: nil, ship_address: nil) }
  let(:brazil) { create(:country, iso: "BR") }
  let(:sao_paulo) { create(:state, country: brazil, state_code: "SP") }

  before do
    zone = create(:zone, name: "Brasil", countries: [ brazil ])
    order.shipments.first&.shipping_method&.update!(zones: [ zone ])
    create(:shipping_method, zones: [ zone ])
  end

  def address_params(**overrides)
    {
      tax_document: "529.982.247-25", name: "Ana Maria Silva", address1: "Av. Paulista", street_number: "1000", address2: "Apto 5",
      neighborhood: "Bela Vista", city: "São Paulo", zipcode: "01310100", phone: "11999999999",
      country_id: brazil.id, state_id: sao_paulo.id
    }.merge(overrides)
  end

  it "asks for CEP, number and neighbourhood, wired to the CEP lookup" do
    get checkout_state_path("address")

    expect(response.body).to include(
      'data-controller="address-lookup"',
      "order[bill_address_attributes][street_number]",
      "order[bill_address_attributes][neighborhood]",
      "Número", "Bairro", "Complemento"
    )
  end

  it "saves the number and neighbourhood and moves on to delivery" do
    patch update_checkout_path(state: "address"),
      params: { order: { bill_address_attributes: address_params, use_billing: "1" } }

    order.reload
    expect(order.state).to eq("delivery")
    expect(order.bill_address).to have_attributes(street_number: "1000", neighborhood: "Bela Vista", zipcode: "01310-100")
    expect(order.ship_address).to have_attributes(street_number: "1000", neighborhood: "Bela Vista")
  end

  it "asks for the CPF or CNPJ before anything else in the address" do
    get checkout_state_path("address")

    names = Nokogiri::HTML(response.body).css("#billing input:not([type=hidden]), #billing select").map { _1[:name] }
    expect(names.first).to eq("order[bill_address_attributes][tax_document]")
  end

  it "saves the CPF on both addresses" do
    patch update_checkout_path(state: "address"),
      params: { order: { bill_address_attributes: address_params, use_billing: "1" } }

    order.reload
    expect([ order.bill_address, order.ship_address ].map(&:tax_document)).to all(eq("52998224725"))
  end

  it "stays on the address step without a valid CPF or CNPJ" do
    { "" => "não pode ficar em branco", "529.982.247-24" => "não é válido" }.each do |document, message|
      patch update_checkout_path(state: "address"),
        params: { order: { bill_address_attributes: address_params(tax_document: document), use_billing: "1" } }

      expect(order.reload.state).to eq("address")
      expect(response.body).to include("CPF ou CNPJ (endereço de cobrança) #{message}")
    end
  end

  it "starts from an address saved before the CPF was asked for, but still requires the CPF" do
    old_address = Spree::Address.new(address_params(tax_document: nil)).tap { _1.save!(validate: false) }
    user.user_addresses.create!(address: old_address, default: true, default_billing: true)

    get checkout_state_path("address")
    expect(response.body).to include("Av. Paulista")

    patch update_checkout_path(state: "address"),
      params: { order: { bill_address_attributes: address_params(tax_document: "", zipcode: old_address.zipcode), use_billing: "1" } }
    expect(order.reload.state).to eq("address")
  end

  it "stays on the address step without a street number" do
    patch update_checkout_path(state: "address"),
      params: { order: { bill_address_attributes: address_params(street_number: ""), use_billing: "1" } }

    expect(order.reload.state).to eq("address")
    expect(response.body).to include("Número (endereço de cobrança) não pode ficar em branco")
  end
end
