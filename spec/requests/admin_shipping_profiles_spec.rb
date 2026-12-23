# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# Settings → Shipping → Shipping Profiles, and the dropdown that uses them on
# the classic admin's product and variant forms.
RSpec.describe "Shipping profiles in the admin", type: :request do
  let!(:store) { create(:store) }
  let!(:booster_box) { ShippingProfile.create!(name: "Booster Box", weight: 1, height: 12, width: 20, depth: 25) }

  before { sign_in(create(:admin_user), scope: :spree_admin) }

  describe "managing them" do
    it "lists them, with a tab among the shipping settings" do
      get spree.admin_shipping_profiles_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Booster Box", "25.00", spree.admin_shipping_profiles_path)
      expect(response.body).to include("Shipping Profiles") # the admin still runs in English
      expect(response.body).not_to include("translation missing")
    end

    it "has a tab among solidus_admin's shipping settings, which the admin shows by default" do
      get solidus_admin.shipping_categories_path

      # solidus_admin runs in pt-BR; its own strings fall back to English for lack of a translation.
      expect(response.body).to include("Perfis de envio", %(href="#{spree.admin_shipping_profiles_path}"))
    end

    it "has a tab among the classic admin's shipping settings too" do
      get spree.admin_shipping_categories_path, params: { solidus_admin: false }

      expect(response.body).to include(%(href="#{spree.admin_shipping_profiles_path}"))
    end

    it "renders the new and edit forms" do
      get spree.new_admin_shipping_profile_path
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("translation missing")

      get spree.edit_admin_shipping_profile_path(booster_box)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('value="Booster Box"')
    end

    it "creates one" do
      post spree.admin_shipping_profiles_path,
        params: { shipping_profile: { name: "ETB", weight: "1.2", height: "12", width: "22", depth: "30" } }

      expect(response).to redirect_to(spree.admin_shipping_profiles_path)
      expect(ShippingProfile.find_by!(name: "ETB")).to have_attributes(weight: 1.2, depth: 30)
    end

    it "doesn't create one with a measurement missing" do
      post spree.admin_shipping_profiles_path,
        params: { shipping_profile: { name: "ETB", weight: "", height: "12", width: "22", depth: "30" } }

      expect(ShippingProfile.where(name: "ETB")).to be_empty
    end

    it "updates one" do
      patch spree.admin_shipping_profile_path(booster_box), params: { shipping_profile: { weight: "1.1" } }

      expect(booster_box.reload.weight).to eq(1.1)
    end

    it "deletes one, leaving products that used it as they were" do
      variant = create(:variant, weight: 1, height: 12, width: 20, depth: 25)

      delete spree.admin_shipping_profile_path(booster_box)

      expect(ShippingProfile.exists?(booster_box.id)).to be(false)
      expect(variant.reload).to have_attributes(weight: 1, height: 12, width: 20, depth: 25)
    end
  end

  describe "the dropdown on the product form" do
    let(:product) { create(:product) }

    it "offers every profile, with its measurements for the form to copy" do
      get spree.edit_admin_product_path(product), params: { solidus_admin: false }

      expect(response.body).to include('id="product_shipping_profile"', 'data-shipping-profile-prefix="product"')
      expect(response.body).to include("Booster Box", 'data-weight="1.0"', 'data-depth="25.0"')
      expect(response.body).not_to include("translation missing")
    end

    it "isn't submitted with the product" do
      get spree.edit_admin_product_path(product), params: { solidus_admin: false }

      expect(response.body).not_to match(/name="[^"]*shipping_profile/)
    end

    it "starts on the profile whose measurements the product has" do
      product.master.update!(weight: 1, height: 12, width: 20, depth: 25)

      get spree.edit_admin_product_path(product), params: { solidus_admin: false }

      expect(response.body).to match(/<option [^>]*selected="selected" value="#{booster_box.id}">Booster Box</)
    end

    it "is on the new product form too" do
      get spree.new_admin_product_path, params: { solidus_admin: false }

      expect(response.body).to include('id="product_shipping_profile"')
    end
  end

  it "is on the variant form, where a product with variants keeps its measurements" do
    variant = create(:variant)

    get spree.edit_admin_product_variant_path(variant.product, variant)

    expect(response.body).to include('id="variant_shipping_profile"', "Booster Box")
  end
end
