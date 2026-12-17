# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# The dropdown's JavaScript: picking a profile fills the measurements in, and
# typing one by hand shows which profile (if any) still matches.
RSpec.describe "Shipping profile dropdown on the product form", type: :system, js: true do
  include Devise::Test::IntegrationHelpers

  let!(:store) { create(:store) }
  let!(:etb) { ShippingProfile.create!(name: "ETB", weight: 1.2, height: 12, width: 22, depth: 30) }
  let(:product) { create(:product) }

  before do
    sign_in(create(:admin_user))

    # In the classic admin, as its switch leaves you: with only
    # ?solidus_admin=false the form would be saved by solidus_admin's controller.
    visit spree.admin_path(solidus_admin: false)
    page.driver.browser.manage.add_cookie(name: "solidus_admin", value: "false", path: "/")
  end

  it "fills in the measurements, which then save with the product" do
    visit spree.edit_admin_product_path(product, solidus_admin: false)

    select "ETB", from: "product_shipping_profile"

    expect(page).to have_field("product_weight", with: "1.20")
    expect(page).to have_field("product_height", with: "12.00")
    expect(page).to have_field("product_width", with: "22.00")
    expect(page).to have_field("product_depth", with: "30.00")

    click_button "Update"

    expect(page).to have_content("successfully updated")
    expect(product.master.reload).to have_attributes(weight: 1.2, height: 12, width: 22, depth: 30)
  end

  it "goes back to custom measurements when one is changed by hand" do
    visit spree.edit_admin_product_path(product, solidus_admin: false)
    select "ETB", from: "product_shipping_profile"

    fill_in "product_weight", with: "1.5"

    expect(page).to have_select("product_shipping_profile", selected: "Custom measurements")
  end
end
