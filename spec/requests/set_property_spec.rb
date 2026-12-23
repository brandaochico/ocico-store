# frozen_string_literal: true

require 'solidus_starter_frontend_spec_helper'

# The "set" product property: picked from the collections in the admin, shown
# as a link to the collection on the product page.
RSpec.describe "The set product property", type: :request do
  let!(:store) { create(:store) }
  let(:taxonomy) { create(:taxonomy, name: Collections::TAXONOMY_NAME) }
  let!(:perfect_order) { create(:taxon, name: "Perfect Order", parent: taxonomy.root, taxonomy:) }
  let!(:ascended_heroes) { create(:taxon, name: "Ascended Heroes", parent: taxonomy.root, taxonomy:) }
  let!(:black_bolt) { create(:taxon, name: "Black Bolt (JP)", parent: taxonomy.root, taxonomy:) }
  let(:product) { create(:product) }

  before { create(:property, name: "set", presentation: "Coleção") }

  def select_html(body)
    body[/<select[^>]*data-property-value="set".*?<\/select>/m]
  end

  def text_input(body, value)
    body[/<input[^>]*data-property-value="text"[^>]*value="#{Regexp.escape(value)}"[^>]*>/]
  end

  context "in the classic admin" do
    before { sign_in(create(:admin_user), scope: :spree_admin) }

    it "offers the collections, alphabetically, for the set property" do
      product.set_property("set", "Black Bolt (JP)")

      get spree.admin_product_product_properties_path(product)

      select = select_html(response.body)
      expect(select).not_to include("disabled")
      expect(select.scan(/<option[^>]* value="([^"]+)"/).flatten).to eq([ "Ascended Heroes", "Black Bolt (JP)", "Perfect Order" ])
      expect(select).to include('selected="selected" value="Black Bolt (JP)"')
      expect(text_input(response.body, "Black Bolt (JP)")).to include("disabled")
    end

    it "keeps a typed value for any other property" do
      product.set_property("rarity", "Art Rare")

      get spree.admin_product_product_properties_path(product)

      expect(text_input(response.body, "Art Rare")).not_to include("disabled")
      expect(select_html(response.body)).to include("disabled")
    end

    it "keeps a value naming no current collection selectable" do
      product.set_property("set", "Old Name")

      get spree.admin_product_product_properties_path(product)

      expect(select_html(response.body)).to include('selected="selected" value="Old Name"')
    end
  end

  context "on the product page" do
    it "links to the collection" do
      product.set_property("set", "Ascended Heroes")

      get product_path(product)

      expect(response.body).to include("Coleção")
      expect(response.body).to include(%(href="/colecoes/ascended-heroes"))
    end

    it "shows a value naming no collection as plain text" do
      product.set_property("set", "Old Name")

      get product_path(product)

      expect(response.body).to include("Old Name")
      expect(response.body).not_to include(%(>Old Name</a>))
    end
  end
end
