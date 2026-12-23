# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe "The checkout's Brazilian address form", type: :system, js: true do
  let(:brazil) { create(:country, iso: "BR", states_required: true) }

  before do
    create(:store)
    create(:state, country: brazil, state_code: "RS")
    stub_spree_preferences(default_country_iso: "BR")
    create(:shipping_method, zones: [ create(:zone, name: "Brasil", countries: [ brazil ]) ])
    create(:check_payment_method)

    order = create(:order_with_line_items, state: "address", bill_address: nil, ship_address: nil, user: nil, email: "ana@example.com")
    allow_any_instance_of(CheckoutsController).to receive_messages(current_order: order, spree_current_user: nil, check_authorization: true)
  end

  it "requires the CPF or CNPJ and punctuates it as it's typed" do
    visit checkout_state_path(:address)

    field = find_field("order[bill_address_attributes][tax_document]")
    expect(field[:required]).to eq("true")

    field.send_keys("52998224725")
    expect(field.value).to eq("529.982.247-25")

    field.send_keys(*([ :backspace ] * 14), "11222333000181")
    expect(field.value).to eq("11.222.333/0001-81")
  end
end
