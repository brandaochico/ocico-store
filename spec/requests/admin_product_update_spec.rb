# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# Saving the product edit page — the classic admin's, whichever admin the
# switch is on (config/routes.rb). With solidus_admin's controller answering
# instead, these fields were dropped without an error (production, 2026-12-17).
RSpec.describe "Saving a product in the admin", type: :request do
  let!(:store) { create(:store) }
  let(:condition) { create(:option_type, name: "condition", presentation: "Condição") }
  let(:stamp) { create(:option_type, name: "stamp", presentation: "Stamp") }
  let(:language) { create(:option_type, name: "language", presentation: "Idioma") }
  let(:singles) { create(:taxon, name: "Cartas Avulsas") }
  let(:collection) { create(:taxon, name: "Ascended Heroes") }
  let(:product) { create(:product, option_types: [ condition, language ]) }

  before { sign_in(create(:admin_user), scope: :spree_admin) }

  # What the classic form posts: ids as comma-separated text.
  def save(**fields)
    patch spree.admin_product_path(product), params: { product: fields }
  end

  it "is answered by the classic admin, the one whose page has the form" do
    save(name: product.name)

    expect(response).to redirect_to(spree.edit_admin_product_path(product))
  end

  it "adds and removes option types" do
    save(option_type_ids: "#{condition.id},#{language.id},#{stamp.id}")
    expect(product.reload.option_types).to contain_exactly(condition, language, stamp)

    save(option_type_ids: "#{stamp.id}")
    expect(product.reload.option_types).to contain_exactly(stamp)
  end

  it "saves categories, the main one, measurements and inventory tracking" do
    save(taxon_ids: "#{singles.id},#{collection.id}", primary_taxon_id: collection.id.to_s,
         weight: "0.05", height: "2", width: "11", depth: "16", track_inventory: "0")

    product.reload
    expect(product.taxons).to contain_exactly(singles, collection)
    expect(product.primary_taxon).to eq(collection)
    expect(product.master).to have_attributes(weight: 0.05, height: 2, width: 11, depth: 16, track_inventory: false)
  end

  # The product properties tab posts to the same address with PUT, not PATCH.
  it "saves product properties, sent with PUT" do
    put spree.admin_product_path(product), params: {
      product: { product_properties_attributes: { "0" => { property_name: "artist", value: "tayu" } } }
    }

    expect(product.reload.product_properties.map { [ it.property_name, it.value ] }).to eq([ [ "artist", "tayu" ] ])
  end

  it "keeps solidus_admin's other product actions (the listing's discontinue and activate)" do
    put solidus_admin.discontinue_products_path, params: { id: [ product.id ] }
    expect(product.reload.discontinue_on).to be_present

    put solidus_admin.activate_products_path, params: { id: [ product.id ] }
    expect(product.reload.discontinue_on).to be_nil
  end
end
