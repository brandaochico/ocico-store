# frozen_string_literal: true

require 'solidus_starter_frontend_spec_helper'

# "Pokémon na carta", in both admins (app/overrides/product_contained_pokemon.rb).
# Products are edited on the classic admin's page (config/routes.rb).
RSpec.describe "Setting a product's Pokémon in the admin", type: :request do
  let!(:store) { create(:store) }
  let(:product) { create(:product) }

  before { sign_in(create(:admin_user), scope: :spree_admin) }

  it "shows the field on the classic product form" do
    get spree.edit_admin_product_path(product), params: { solidus_admin: false }

    expect(response.body).to include("Pokémon on the card", 'name="product[contained_pokemon]"') # the admins run in English
    expect(response.body).not_to include("translation missing")
  end

  it "saves it lowercase and without accents, and clearing it sticks" do
    patch spree.admin_product_path(product), params: { product: { contained_pokemon: "Flabébé, Pikachu" } }
    expect(product.reload.contained_pokemon).to eq("flabebe, pikachu")

    patch spree.admin_product_path(product), params: { product: { contained_pokemon: "" } }
    expect(product.reload.contained_pokemon).to be_nil
  end
end
