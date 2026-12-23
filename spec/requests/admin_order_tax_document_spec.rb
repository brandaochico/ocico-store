# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe "The CPF/CNPJ on an order's admin pages", type: :request do
  let(:order) { create(:completed_order_with_totals, ship_address: create(:address, tax_document: "52998224725")) }

  before { sign_in(create(:admin_user), scope: :spree_admin) }

  it "shows in the summary of the order page" do
    get spree.edit_admin_order_path(order)

    expect(Nokogiri::HTML(response.body).at_css("#order_tab_summary #order_tax_document")&.text).to eq("529.982.247-25")
  end

  it "can be edited with the customer's addresses" do
    get spree.edit_admin_order_customer_path(order)

    field = Nokogiri::HTML(response.body).at_css("input[name='order[ship_address_attributes][tax_document]']")
    expect(field&.[](:value)).to eq("529.982.247-25")
  end

  it "is left out for an order from before it was asked for" do
    order.update!(ship_address: create(:address))
    get spree.edit_admin_order_path(order)

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include("order_tax_document")
  end
end
