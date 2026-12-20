# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# "Você também pode gostar" on the product page (SimilarProducts).
RSpec.describe "Similar products on the product page", type: :request do
  let!(:store) { create(:store) }
  let!(:stock_location) { create(:stock_location) }
  let(:types) { create(:taxonomy, name: "Tipo") }
  let(:singles) { create(:taxon, name: MainNavigationHelper::SINGLES_TAXON_NAME, taxonomy: types, parent: types.root) }
  let(:boxes) { create(:taxon, name: "Booster Box", taxonomy: types, parent: types.root) }
  let(:etbs) { create(:taxon, name: "ETB", taxonomy: types, parent: types.root) }
  let(:collections) { create(:taxonomy, name: Collections::TAXONOMY_NAME) }
  let(:flames) { create(:taxon, name: "Obsidian Flames", taxonomy: collections, parent: collections.root) }
  let(:rivals) { create(:taxon, name: "Destined Rivals", taxonomy: collections, parent: collections.root) }
  let(:origins) { create(:taxonomy, name: LanguageOrigins::TAXONOMY_NAME) }
  let(:japan) { create(:taxon, name: "Japão 🇯🇵", taxonomy: origins, parent: origins.root) }
  let(:brazil) { create(:taxon, name: "Brasil 🇧🇷", taxonomy: origins, parent: origins.root) }

  # Created in order, so later ones are the more recently registered.
  def product(name, *taxons, stock: 1, **attributes)
    create(:product, name:, **attributes).tap do |product|
      product.taxons << taxons
      product.master.stock_items.update_all(count_on_hand: stock)
    end
  end

  def names = assigns(:similar_products).map(&:name)

  describe "on a sealed product's page" do
    let!(:shown) { product("Shown box", boxes, flames, japan) }

    it "shows only sealed products: same collection, then type, then country" do
      product("Single, everything shared", singles, flames, japan)
      product("Nothing shared", etbs, rivals, brazil)
      product("Country only", etbs, rivals, japan)
      product("Type only", boxes, rivals, brazil)
      product("Type and country", boxes, rivals, japan)
      product("Collection only", etbs, flames, brazil)
      product("Collection and country", etbs, flames, japan)

      get product_path(shown)

      expect(names).to eq([ "Collection and country", "Collection only", "Type and country", "Type only", "Country only", "Nothing shared" ])
    end

    it "shows at most six, most recently registered first among equals, in a paged row" do
      8.times { product("Box #{it}", boxes, flames, japan) }

      get product_path(shown)

      expect(names).to eq((2..7).map { "Box #{it}" }.reverse)
      section = Nokogiri::HTML(response.body).css("[data-controller='row-pager']").last
      expect(section.css("[data-row-pager-target=track] > *").size).to eq(6)
      expect(section.css("[data-row-pager-target=previous], [data-row-pager-target=next]").size).to eq(2)
    end

    it "leaves out products with no stock or not on sale" do
      product("Sold out", boxes, flames, japan, stock: 0)
      product("Not yet on sale", boxes, flames, japan, available_on: 1.day.from_now)
      untracked = product("Untracked stock", boxes, flames, japan, stock: 0)
      untracked.master.update!(track_inventory: false)
      product("In stock", etbs, rivals, brazil)

      get product_path(shown)

      expect(names).to eq([ "Untracked stock", "In stock" ])
    end
  end

  describe "on a single card's page" do
    let!(:shown) { product("Pikachu & Zekrom", singles, flames, japan, contained_pokemon: "Pikachu, Zekrom") }

    it "shows only singles: a Pokémon in common, then collection, then country" do
      product("Sealed, same Pokémon", boxes, flames, japan, contained_pokemon: "pikachu")
      product("Nothing shared", singles, rivals, brazil, contained_pokemon: "eevee")
      product("Country only", singles, rivals, japan, contained_pokemon: "eevee")
      product("Collection only", singles, flames, brazil)
      product("Zekrom, nothing else", singles, rivals, brazil, contained_pokemon: "Zekrom")
      product("Pikachu, same collection", singles, flames, brazil, contained_pokemon: "pikachu, raichu")

      get product_path(shown)

      expect(names).to eq([ "Pikachu, same collection", "Zekrom, nothing else", "Collection only", "Country only", "Nothing shared" ])
      expect(Nokogiri::HTML(response.body).css("a").map { it[:href] }).to include("/cartas") # "Ver tudo"
    end

    it "matches whole names, not parts of them" do
      product("Pikachu ex", singles, rivals, brazil, contained_pokemon: "pikachu ex")
      product("Newer, plain", singles, rivals, brazil)

      get product_path(shown)

      expect(names).to eq([ "Newer, plain", "Pikachu ex" ])
    end
  end
end
