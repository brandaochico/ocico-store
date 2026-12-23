# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# Products → Collections (Spree::Admin::CollectionsController).
RSpec.describe "Collections in the admin", type: :request do
  let!(:store) { create(:store) }
  let(:taxonomy) { create(:taxonomy, name: Collections::TAXONOMY_NAME) }
  let!(:symphonia) do
    create(:taxon, taxonomy:, parent: taxonomy.root, name: "Mega Symphonia", description: "M1S",
      released_on: Date.new(2025, 8, 1), country_iso: "JP")
  end

  before { sign_in(create(:admin_user), scope: :spree_admin) }

  it "lists them, with their flags, under Products in solidus_admin's menu" do
    get spree.admin_collections_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Mega Symphonia", "M1S 🇯🇵", spree.edit_admin_collection_path(symphonia.id))
    expect(response.body).not_to include("translation missing")

    get solidus_admin.products_path
    expect(response.body).to include(%(href="#{spree.admin_collections_path}"))
  end

  it "is under Products in the classic admin's menu too" do
    get spree.admin_taxonomies_path, params: { solidus_admin: false }

    expect(response.body).to include(%(href="#{spree.admin_collections_path}"))
  end

  it "offers every country, with Internacional (no country) first" do
    create(:country, iso: "JP", name: "Japan")

    get spree.new_admin_collection_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to match(%r{<option value="">🇧🇷 🇺🇸 Internacional</option>\s*<option})
    expect(response.body).to include(%(<option value="JP">🇯🇵 Japan</option>))
    expect(response.body).to include('type="date"', 'type="file"')
    expect(response.body).not_to include("translation missing")
  end

  it "creates one, with a release date, a country and a sprite" do
    post spree.admin_collections_path, params: {
      collection: {
        name: "Inferno X", description: "M2", released_on: "2025-09-26", country_iso: "JP",
        sprite: fixture_file_upload("sprite.png", "image/png"), sprite_credit_name: "ocico"
      }
    }

    expect(response).to redirect_to(spree.admin_collections_path)
    collection = Spree::Taxon.collections.find_by!(name: "Inferno X")
    expect(collection).to have_attributes(description: "M2", released_on: Date.new(2025, 9, 26), country_iso: "JP",
      sprite_credit_name: "ocico", parent: taxonomy.root)
    expect(collection.sprite).to be_attached
    # The 1x1 fixture, outlined: a PNG one pixel bigger on every side.
    expect(collection.sprite.blob).to have_attributes(content_type: "image/png", filename: "sprite.png")
    expect(Vips::Image.new_from_buffer(collection.sprite.download, "")).to have_attributes(width: 3, height: 3)
  end

  it "outlines a sprite that replaces another" do
    symphonia.sprite.attach(io: file_fixture("sprite.png").open, filename: "old.png", content_type: "image/png")

    patch spree.admin_collection_path(symphonia.id),
      params: { collection: { sprite: fixture_file_upload("sprite.png", "image/png") } }

    expect(Vips::Image.new_from_buffer(symphonia.reload.sprite.download, "").width).to eq(3)
  end

  it "rejects a file that claims to be a PNG but isn't an image" do
    upload = Rack::Test::UploadedFile.new(StringIO.new("not an image"), "image/png", original_filename: "fake.png")

    patch spree.admin_collection_path(symphonia.id), params: { collection: { sprite: upload } }

    expect(response).to have_http_status(:unprocessable_content)
    expect(symphonia.reload.sprite).not_to be_attached
  end

  it "makes one international by picking Internacional" do
    patch spree.admin_collection_path(symphonia.id), params: { collection: { country_iso: "" } }

    expect(symphonia.reload).to be_international
  end

  it "removes the sprite when asked" do
    symphonia.sprite.attach(io: file_fixture("sprite.png").open, filename: "s.png", content_type: "image/png")

    get spree.edit_admin_collection_path(symphonia.id)
    expect(response.body).to include("/rails/active_storage/", 'value="Mega Symphonia"', 'value="2025-08-01"')

    patch spree.admin_collection_path(symphonia.id), params: { collection: { remove_sprite: "1" } }
    expect(symphonia.reload.sprite).not_to be_attached
  end

  it "re-renders the form when something is invalid" do
    patch spree.admin_collection_path(symphonia.id), params: { collection: { name: "" } }

    expect(response).to have_http_status(:unprocessable_content)
    expect(symphonia.reload.name).to eq("Mega Symphonia")
  end

  it "deletes one, leaving its products in the catalog" do
    product = create(:product, taxons: [ symphonia ])

    delete spree.admin_collection_path(symphonia.id)

    expect(response).to redirect_to(spree.admin_collections_path)
    expect(Spree::Taxon.exists?(symphonia.id)).to be(false)
    expect(product.reload.taxons).to be_empty
  end

  it "won't touch a taxon of another taxonomy" do
    origin = create(:taxonomy, name: "Origem")
    japan = create(:taxon, taxonomy: origin, parent: origin.root, name: "Japão")

    delete spree.admin_collection_path(japan.id)

    expect(response).to have_http_status(:not_found)
    expect(Spree::Taxon.exists?(japan.id)).to be(true)
  end
end
