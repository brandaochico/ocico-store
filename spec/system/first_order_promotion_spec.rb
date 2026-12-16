# frozen_string_literal: true

require 'solidus_starter_frontend_spec_helper'

RSpec.describe 'First Order promotion', type: :system do
  include SolidusStarterFrontend::System::CheckoutHelpers

  let!(:promotion) do
    FactoryBot.create(
      :promotion_with_first_order_rule,
      :with_order_adjustment,
      code: "FIRSTONEFREE",
      per_code_usage_limit: 10
    )
  end

  before do
    create(:store)
    product = FactoryBot.create(:product_in_stock)
    visit products_path
    click_link product.name
    click_button I18n.t("spree.add_to_cart")
  end

  it 'Adding first order promotion to cart and checking out as guest' do
    fill_in I18n.t("spree.coupon_code"), with: "FIRSTONEFREE"
    click_button I18n.t("spree.apply_code")
    expect(page).to have_content("The coupon code was successfully applied to your order")

    within("#cart_adjustments") do
      expect(page).to have_content(Spree::Money.new(-10).to_s)
    end
  end

  it 'Trying to reuse first order promotion', js: true do
    previous_user = FactoryBot.create(
      :user,
      email: "sam@tom.com"
    )
    _previous_order = create(:completed_order_with_totals, user: previous_user)
    fill_in I18n.t("spree.coupon_code"), with: "FIRSTONEFREE"
    click_button I18n.t("spree.apply_code")
    expect(page).to have_content("The coupon code was successfully applied to your order")
    checkout_as_guest
    fill_in I18n.t("checkout.email.label"), with: "sam@tom.com"
    fill_in_address
    click_on I18n.t("spree.save_and_continue")
    expect(page).to_not have_content("#summary-order-charges")
  end

  def fill_in_address
    address = "order_bill_address_attributes"
    fill_in "#{address}_name", with: "Ryan Bigg"
    fill_in "#{address}_address1", with: "143 Swan Street"
    fill_in "#{address}_city", with: "Richmond"
    select Spree::Country.find_by!(iso: "US").localized_name, from: "#{address}_country_id"
    fill_in "#{address}_zipcode", with: "12345"
    fill_in "#{address}_phone", with: "(555) 555-5555"
  end
end
