# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"
require Rails.root.join("spec/support/sacolinha")

# Choosing the Sacolinha: the cart's "Adicionar itens à Sacolinha" (checkout
# without the freight step) and the delivery step's "Guardar na Sacolinha".
RSpec.describe "Holding a purchase in the Sacolinha at checkout", type: :request do
  include SacolinhaSpecHelpers

  let(:user) { create(:user) }
  let!(:order) { create(:order_with_line_items, user:, state: "cart") }
  let!(:payment_method) { create(:check_payment_method) }
  let(:address_params) { build(:address).attributes.except("id", "created_at", "updated_at") }

  before { hold_shipping_method }

  def post_billing_address
    patch update_checkout_path(state: "address"), params: {
      order: { bill_address_attributes: address_params, use_billing: "1" }
    }
  end

  describe "the cart" do
    before { sign_in(user) }

    it "offers it under the checkout button, with the help beside it" do
      get cart_path

      html = Nokogiri::HTML(response.body)
      button = html.at_css("#sacolinha-link")
      expect(button.text.strip).to eq("Adicionar itens à Sacolinha")
      expect(button["name"]).to eq("sacolinha")
      expect(html.at_css(".cart-footer__sacolinha .sacolinha-help [role=tooltip]").text)
        .to include("45 dias", "reembolso integral", "Uma semana antes")
    end
  end

  context "when asked for in the cart" do
    before do
      sign_in(user)
      patch cart_path, params: { sacolinha: "" }
    end

    it "goes to the checkout's address step" do
      expect(response).to redirect_to(checkout_state_path("address"))
      expect(order.reload.state).to eq("address")
    end

    it "asks for the billing address only" do
      get checkout_state_path("address")

      html = Nokogiri::HTML(response.body)
      expect(html.at_css("#shipping")).to be_nil
      expect(html.at_css("input[type=hidden][name='order[use_billing]']")["value"]).to eq("1")
      expect(html.at_css(".address-step__sacolinha").text).to include("nada é enviado agora")
    end

    it "skips the freight step, holding every shipment" do
      post_billing_address

      order.reload
      expect(response).to redirect_to(checkout_state_path("payment"))
      expect(order.state).to eq("payment")
      expect(order).to be_sacolinha_hold
      expect(order.ship_total).to eq(0)
      expect(order.ship_address.address1).to eq(order.bill_address.address1)
    end

    it "says Sacolinha, not freight, in the order summary" do
      post_billing_address
      get checkout_state_path("payment")

      summary = Nokogiri::HTML(response.body).at_css("#summary-shipping")
      expect(summary.at_css("dt").text).to eq("Sacolinha:")
      expect(summary.at_css("dd").text).to include("0,00")
    end

    it "completes as a held purchase" do
      post_billing_address
      patch update_checkout_path(state: "payment"), params: {
        order: { payments_attributes: [ { payment_method_id: payment_method.id } ] }
      }
      patch update_checkout_path(state: "confirm")

      expect(order.reload).to be_complete
      expect(Spree::Order.sacolinha_holds).to eq([ order ])
    end

    it "is forgotten when the customer checks out normally instead" do
      patch cart_path, params: { checkout: "" }
      get checkout_state_path("address")

      expect(Nokogiri::HTML(response.body).at_css("#shipping")).to be_present

      post_billing_address
      expect(order.reload.state).to eq("delivery")
      expect(order).not_to be_sacolinha_hold
    end
  end

  context "with a guest's cart", with_guest_session: true do
    let!(:order) { create(:order_with_line_items, user: nil, state: "cart") }

    it "sends the guest to log in first, back to the cart" do
      patch cart_path, params: { sacolinha: "" }

      expect(response).to redirect_to(login_path)
      expect(flash[:notice]).to eq("Entre na sua conta para guardar itens na Sacolinha.")
      expect(session["spree_user_return_to"]).to eq(cart_path)
      expect(order.reload.state).to eq("cart")
    end
  end

  describe "the delivery step" do
    before do
      sign_in(user)
      patch cart_path, params: { checkout: "" }
      post_billing_address
    end

    it "offers it last, set apart, with the help — and pre-selects a freight" do
      get checkout_state_path("delivery")

      html = Nokogiri::HTML(response.body)
      hold = html.at_css(".shipping-methods__sacolinha")
      expect(hold.text).to include("Guardar na Sacolinha", "Pague só os itens agora")
      expect(hold.at_css(".sacolinha-help")).to be_present
      expect(hold.at_css("input[type=radio]")["checked"]).to be_nil
      expect(html.css(".shipping-methods__rate input[type=radio][checked]").size).to eq(1)
    end

    it "holds the purchase when picked" do
      rate = order.reload.shipments.first.shipping_rates.detect { Sacolinha.hold_method?(_1.shipping_method) }

      patch update_checkout_path(state: "delivery"), params: {
        order: { shipments_attributes: [ { id: order.shipments.first.id, selected_shipping_rate_id: rate.id } ] }
      }

      expect(order.reload.state).to eq("payment")
      expect(order).to be_sacolinha_hold
      expect(order.ship_total).to eq(0)
    end
  end
end
