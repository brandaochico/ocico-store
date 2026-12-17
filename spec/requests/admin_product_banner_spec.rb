# frozen_string_literal: true

require 'solidus_starter_frontend_spec_helper'

# The "Show on banner" checkbox, in both admins (app/overrides/product_home_banner.rb).
RSpec.describe "Picking a product for the home banner", type: :request do
  let!(:store) { create(:store) }
  let(:product) { create(:product) }

  before { sign_in(create(:admin_user)) }

  context "in the classic admin" do
    it "shows the checkbox on the product form" do
      get spree.edit_admin_product_path(product), params: { solidus_admin: false }

      expect(response.body).to include("Show on banner", 'name="product[show_on_banner]"') # both admins still run in English
      expect(response.body).not_to include("translation missing")
    end

    it "saves it" do
      cookies["solidus_admin"] = "false" # what the admin switch sets: without it, this PATCH goes to solidus_admin
      patch spree.admin_product_path(product), params: { product: { show_on_banner: "1" } }

      expect(product.reload.show_on_banner).to be(true)
    end
  end

  context "in solidus_admin" do
    it "shows the checkbox in the Publishing panel" do
      get solidus_admin.edit_product_path(product)

      expect(response.body).to include("Show on banner", 'name="product[show_on_banner]"')
      expect(response.body).not_to include("translation missing")
    end

    it "saves it, and unchecking sticks" do
      patch solidus_admin.product_path(product), params: { product: { show_on_banner: "1" } }
      expect(product.reload.show_on_banner).to be(true)

      patch solidus_admin.product_path(product), params: { product: { show_on_banner: "0" } }
      expect(product.reload.show_on_banner).to be(false)
    end
  end
end
