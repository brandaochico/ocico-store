# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# The "Ordenar" dropdown (ProductSort), on all products and on a category's
# page — the latter eager-loads classifications, so Rails runs its ids-only
# DISTINCT subquery there, which is what the sort expressions must survive.
RSpec.describe "Sorting a listing", type: :request do
  let!(:store) { create(:store) }
  let(:types) { create(:taxonomy, name: "Tipo") }
  let!(:boxes) { create(:taxon, name: "Booster Box", taxonomy: types, parent: types.root) }
  let(:collections) { create(:taxonomy, name: Collections::TAXONOMY_NAME) }

  def collection(name, released_on)
    create(:taxon, name:, taxonomy: collections, parent: collections.root, released_on:)
  end

  before do
    old = collection("Base Set", Date.new(1999, 1, 9))
    mid = collection("Obsidian Flames", Date.new(2023, 8, 11))
    new = collection("Ascended Heroes", Date.new(2026, 1, 30))

    # name => [price, collections, in the order they're filed]
    {
      "banana" => [ 30, [ mid ] ],
      "Énergie" => [ 10, [ new, old ] ], # the first collection filed counts
      "abacaxi" => [ 20, [ old ] ],
      "zebra" => [ 40, [] ]              # no collection: last either way
    }.each do |name, (price, filed_under)|
      product = create(:product, name:, price:)
      product.taxons << boxes
      filed_under.each { |taxon| product.taxons << taxon }
    end
  end

  def names = assigns(:products).map(&:name)

  {
    "a-z" => %w[abacaxi banana Énergie zebra],
    "z-a" => %w[zebra Énergie banana abacaxi],
    "menor-preco" => %w[Énergie abacaxi banana zebra],
    "maior-preco" => %w[zebra banana abacaxi Énergie],
    "mais-novo" => %w[Énergie banana abacaxi zebra],
    "mais-antigo" => %w[abacaxi banana Énergie zebra]
  }.each do |slug, expected|
    it "orders all products #{slug}" do
      get products_path(ordem: slug)

      expect(names).to eq(expected)
    end

    it "orders a category's page #{slug}" do
      get "/produtos/booster-box", params: { ordem: slug }

      expect(response).to have_http_status(:ok)
      expect(names).to eq(expected)
    end
  end

  it "keeps the order across pages" do
    stub_spree_preferences(products_per_page: 2)

    get "/produtos/booster-box", params: { ordem: "maior-preco", page: 2 }

    expect(names).to eq(%w[abacaxi Énergie])
    expect(assigns(:products).total_pages).to eq(2)
  end

  it "combines with a ticked filter" do
    get products_path(ordem: "z-a", search: { collection_any: [ "Base Set" ] })

    expect(names).to eq(%w[Énergie abacaxi])
  end

  it "ignores an order it doesn't know" do
    get products_path(ordem: "nope")

    expect(names).to eq(%w[abacaxi banana Énergie zebra])
  end

  describe "the dropdown" do
    def sort_links
      Nokogiri::HTML(response.body).css("[data-controller=nav-dropdown] a[href*='ordem=']")
    end

    it "offers every order, keeping the ticked filters and leaving the page number out" do
      get "/produtos/booster-box", params: { page: 1, search: { collection_any: [ "Base Set" ] } }

      expect(sort_links.map(&:text).map(&:strip)).to eq([ "A-Z", "Z-A", "Menor preço", "Maior preço", "Mais novo", "Mais antigo" ])
      href = URI(sort_links.first[:href])
      expect(href.path).to eq("/produtos/booster-box")
      expect(Rack::Utils.parse_nested_query(href.query)).to eq("ordem" => "a-z", "search" => { "collection_any" => [ "Base Set" ] })
    end

    it "marks the order in use — A-Z on all products by default" do
      get products_path
      expect(sort_links.find { it["aria-current"] == "true" }.text.strip).to eq("A-Z")

      get products_path(ordem: "mais-novo")
      expect(sort_links.find { it["aria-current"] == "true" }.text.strip).to eq("Mais novo")
    end

    it "is kept by the filter box's search and its Limpar Filtros" do
      get "/produtos/booster-box", params: { ordem: "menor-preco" }

      box = Nokogiri::HTML(response.body).at_css("#sidebar_products_search")
      expect(box.at_css("input[type=hidden][name=ordem]")["value"]).to eq("menor-preco")
      expect(box.css("a").find { it.text.strip == "Limpar Filtros" }[:href]).to eq("/produtos/booster-box?ordem=menor-preco")
    end
  end
end
