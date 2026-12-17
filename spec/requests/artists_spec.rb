# frozen_string_literal: true

require 'solidus_starter_frontend_spec_helper'

# Artists (Artist): managed in the admin, picked for the "artist" product
# property, filtered by on the singles and collection pages, and linked from
# the product page to that filter.
RSpec.describe "Artists", type: :request do
  let!(:store) { create(:store) }
  let!(:property) { create(:property, name: Artist::PROPERTY_NAME, presentation: "Artista") }
  let!(:okubo) { Artist.create!(name: "OKUBO") }
  let!(:kamonabe) { Artist.create!(name: "kamonabe") }
  let!(:asako) { Artist.create!(name: "Asako Ito") }

  let(:types) { create(:taxonomy, name: "Tipo") }
  let!(:singles) { create(:taxon, name: MainNavigationHelper::SINGLES_TAXON_NAME, taxonomy: types, parent: types.root) }
  let!(:boxes) { create(:taxon, name: "Booster Box", taxonomy: types, parent: types.root) }
  let(:collections) { create(:taxonomy, name: Collections::TAXONOMY_NAME) }
  let!(:collection) { create(:taxon, name: "Ascended Heroes", taxonomy: collections, parent: collections.root) }

  def filter_titles
    Nokogiri::HTML(response.body).css("#sidebar_products_search .filter__title").map(&:text)
  end

  def artist_options
    Nokogiri::HTML(response.body).css("input[name='search[artist_any][]']").map { |input| input["value"] }
  end

  context "in the classic admin" do
    before { sign_in(create(:admin_user)) }

    it "lists them alphabetically, under Products in both admins' menus" do
      get spree.admin_artists_path

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("translation missing")
      expect(response.body.index("Asako Ito")).to be < response.body.index("kamonabe")
      expect(response.body.index("kamonabe")).to be < response.body.index("OKUBO")

      get solidus_admin.products_path
      expect(response.body).to include(%(href="#{spree.admin_artists_path}"))
      get spree.admin_taxonomies_path, params: { solidus_admin: false }
      expect(response.body).to include(%(href="#{spree.admin_artists_path}"))
    end

    it "creates, renames and deletes one" do
      get spree.new_admin_artist_path
      expect(response).to have_http_status(:ok)

      post spree.admin_artists_path, params: { artist: { name: " tayu " } }
      tayu = Artist.find_by!(name: "tayu")

      get spree.edit_admin_artist_path(tayu)
      expect(response).to have_http_status(:ok)

      patch spree.admin_artist_path(tayu), params: { artist: { name: "Tayu" } }
      expect(tayu.reload.name).to eq("Tayu")

      delete spree.admin_artist_path(tayu)
      expect(Artist.exists?(tayu.id)).to be(false)
    end

    it "offers them, alphabetically, as the artist property's value" do
      product = create(:product)
      product.set_property(Artist::PROPERTY_NAME, "kamonabe")

      get spree.admin_product_product_properties_path(product)

      select = response.body[/<select[^>]*data-property-value="artist".*?<\/select>/m]
      expect(select).not_to include("disabled")
      expect(select.scan(/<option[^>]* value="([^"]+)"/).flatten).to eq([ "Asako Ito", "kamonabe", "OKUBO" ])
      expect(select).to include('selected="selected" value="kamonabe"')
    end
  end

  context "the artist filter" do
    # The filter offers only artists credited on a product the page lists.
    def credited(name, *taxons)
      create(:product, taxons:).tap { |product| product.set_property(Artist::PROPERTY_NAME, name) }
    end

    it "is last on the singles page, alphabetically" do
      [ "OKUBO", "kamonabe", "Asako Ito" ].each { |name| credited(name, singles) }

      get "/tipo/cartas-avulsas"

      expect(filter_titles.last).to eq("Artista")
      expect(artist_options).to eq([ "Asako Ito", "kamonabe", "OKUBO" ])
    end

    it "is on a collection's page" do
      credited("OKUBO", singles, collection)

      get "/colecoes/ascended-heroes"

      expect(filter_titles.last).to eq("Artista")
      expect(artist_options).to eq([ "OKUBO" ])
    end

    it "isn't on other pages" do
      get "/tipo/booster-box"
      expect(filter_titles).not_to include("Artista")

      get products_path
      expect(filter_titles).not_to include("Artista")
    end

    it "lists only the picked artists' products" do
      by_okubo = create(:product, name: "Card by Okubo", taxons: [ singles ])
      by_okubo.set_property(Artist::PROPERTY_NAME, "OKUBO")
      by_asako = create(:product, name: "Card by Asako", taxons: [ singles ])
      by_asako.set_property(Artist::PROPERTY_NAME, "Asako Ito")
      create(:product, name: "Card by nobody", taxons: [ singles ])

      get "/tipo/cartas-avulsas", params: { search: { artist_any: [ "OKUBO" ] } }

      expect(response.body).to include("Card by Okubo")
      expect(response.body).not_to include("Card by Asako", "Card by nobody")
      expect(response.body).to match(/<input[^>]*checked[^>]*value="OKUBO"|<input[^>]*value="OKUBO"[^>]*checked/)
    end
  end

  context "on the product page" do
    it "links the artist to the singles page filtered by them" do
      product = create(:product)
      product.set_property(Artist::PROPERTY_NAME, "OKUBO")

      get product_path(product)

      href = "/tipo/cartas-avulsas?#{{ search: { artist_any: [ "OKUBO" ] } }.to_query}"
      expect(response.body).to include("Artista", %(href="#{ERB::Util.html_escape(href)}"))
    end

    it "shows a name that's no longer an artist as plain text" do
      product = create(:product)
      product.set_property(Artist::PROPERTY_NAME, "Someone Else")

      get product_path(product)

      expect(response.body).to include("Someone Else")
      expect(response.body).not_to include(">Someone Else</a>")
    end
  end
end
