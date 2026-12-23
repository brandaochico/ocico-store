# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"
require Rails.root.join("spec/support/sacolinha")
require Rails.root.join("spec/support/sacolinha_freight")

# "Ir para o pagamento" on /sacolinha: a dispatch order for the picked items,
# checked out like any order while the cart stays as it was.
RSpec.describe "Checking out a Sacolinha dispatch", type: :request do
  include SacolinhaSpecHelpers
  include SacolinhaFreightSpecHelpers

  let(:user) { create(:user) }
  let!(:first) { create_held_order(user:, line_items_count: 2) }
  let!(:second) { create_held_order(user:) }
  let(:picked) { first.line_items + second.line_items }
  let!(:check) { create(:check_payment_method) }
  let(:brazil) { Spree::Country.find_by!(iso: "BR") }
  let(:dispatch) { Spree::Order.where(sacolinha_dispatch: true).order(:id).first! }

  before do
    set_up_melhor_envio(stock_location: first.shipments.first.stock_location)
    stub_melhor_envio_quote
    sign_in(user)
  end

  def go_to_payment(ids: picked.map(&:id), method: @sedex, zipcode: "90010-000")
    post sacolinha_dispatch_path, params: { line_item_ids: ids.join(","), shipping_method_id: method&.id, zipcode: }
  end

  def address_params(zipcode: "90010-000")
    build(:address, country: brazil, state: nil, state_name: "RS", zipcode:, tax_document: "52998224725", street_number: "100", neighborhood: "Centro")
      .attributes.except("id", "created_at", "updated_at")
  end

  def submit_address(zipcode: "90010-000")
    patch update_checkout_path(state: "address"), params: {
      order: { bill_address_attributes: address_params(zipcode:), use_billing: "1" }
    }
  end

  def pay_and_confirm
    patch update_checkout_path(state: "payment"), params: { order: { payments_attributes: [ { payment_method_id: check.id } ] } }
    patch update_checkout_path(state: "confirm")
  end

  it "creates a dispatch for the picked items and starts its checkout" do
    go_to_payment

    expect(response).to redirect_to(checkout_state_path("address"))
    expect(dispatch).to have_attributes(user:, state: "address", frontend_viewable: false)
    expect(dispatch.sacolinha_items).to match_array(picked)
    expect(dispatch.line_items.map(&:variant)).to eq([ Sacolinha::Setup.dispatch_variant ])
    expect(dispatch.item_total).to eq(0)
  end

  it "starts the address from the CEP the freight was priced for, and lists the items" do
    go_to_payment
    get checkout_state_path("address")

    html = Nokogiri::HTML(response.body)
    expect(html.at_css("#shipping input[name='order[ship_address_attributes][zipcode]']")["value"]).to eq("90010-000")
    summary = html.at_css("#checkout-summary")
    picked.each { |item| expect(summary.text).to include(item.name, "pago no pedido #{item.order.number}") }
    expect(summary.at_css("#item-total dd").text).to eq("Já pagos")
  end

  it "keeps the freight picked on /sacolinha and goes straight on to payment" do
    go_to_payment
    submit_address

    dispatch.reload
    expect(response).to redirect_to(checkout_state_path("payment"))
    expect(dispatch.shipments.map(&:shipping_method)).to eq([ @sedex ])
    expect(dispatch.ship_total).to eq(41.90)
    expect(dispatch.total).to eq(41.90)
  end

  it "quotes the held items, not the dispatch's placeholder line" do
    go_to_payment
    submit_address

    expect(a_request(:post, MelhorEnvioApi::SANDBOX_URL).with { |req|
      JSON.parse(req.body)["products"].sum { _1["quantity"] } == picked.sum(&:quantity)
    }).to have_been_made.at_least_once
  end

  it "stops at the delivery step when the address is at another CEP, to show its prices" do
    go_to_payment
    submit_address(zipcode: "01001-000")

    expect(response).to redirect_to(checkout_state_path("delivery"))
    get checkout_state_path("delivery")
    expect(response.body).to include("Correios SEDEX", "pago no pedido #{first.number}")
    expect(response.body).not_to include("Guardar na Sacolinha")
  end

  it "completes, taking the items out of the bag, and gives the cart back" do
    cart = create(:order_with_line_items, user:, state: "cart", store: first.store)
    go_to_payment
    submit_address
    pay_and_confirm

    expect(dispatch.reload).to be_complete
    expect(response).to redirect_to(order_path(dispatch))
    expect(Sacolinha::Bag.new(user).available_entries).to be_empty
    expect(session[SacolinhaDispatchCheckout::SESSION_KEY]).to be_nil

    get cart_path
    expect(assigns(:order)).to eq(cart)
  end

  it "shows the dispatch's own page with the items it ships" do
    go_to_payment
    submit_address
    pay_and_confirm

    get order_path(dispatch)
    page = Nokogiri::HTML(response.body).at_css(".order-items")
    picked.each { |item| expect(page.text).to include(item.name, "pago no pedido #{item.order.number}") }
    expect(page.text).not_to include(Sacolinha::Setup::DISPATCH_PRODUCT_NAME)
  end

  it "won't complete when an item went into another dispatch meanwhile" do
    go_to_payment
    submit_address
    dispatch

    other = create(:completed_order_with_totals, user:, sacolinha_dispatch: true)
    other.sacolinha_dispatch_items.create!(line_item: first.line_items.first)

    pay_and_confirm

    expect(dispatch.reload).not_to be_complete
    expect(dispatch.payments.valid.map(&:state)).not_to include("completed")
    expect(flash[:error]).to include("não está mais disponível")
  end

  it "leaves the cart alone while the dispatch is checked out" do
    cart = create(:order_with_line_items, user:, state: "cart", store: first.store)
    go_to_payment

    get cart_path
    expect(assigns(:order)).to eq(cart)

    # …and heading to checkout from the cart checks out the cart.
    patch cart_path, params: { checkout: "" }
    get checkout_state_path("address")
    expect(assigns(:order)).to eq(cart)
  end

  it "reuses the dispatch when the customer goes back and picks again" do
    go_to_payment
    go_to_payment(ids: [ second.line_items.first.id ], method: @pac)

    expect(Spree::Order.where(sacolinha_dispatch: true).count).to eq(1)
    expect(dispatch.sacolinha_items).to eq(second.line_items)
    submit_address
    expect(dispatch.reload.shipments.map(&:shipping_method)).to eq([ @pac ])
  end

  it "refuses items that aren't free in the customer's bag, or no freight" do
    go_to_payment(ids: [ create_held_order(user: create(:user)).line_items.first.id ])
    expect(response).to redirect_to(sacolinha_path)

    go_to_payment(method: hold_shipping_method)
    expect(response).to redirect_to(sacolinha_path)

    go_to_payment(zipcode: "123")
    expect(response).to redirect_to(sacolinha_path)
    expect(Spree::Order.where(sacolinha_dispatch: true)).to be_empty
  end

  it "lets Stripe's return from the card confirmation complete the dispatch too" do
    expect(SolidusStripe::IntentsController.ancestors).to include(SacolinhaDispatchCheckout)
  end
end
