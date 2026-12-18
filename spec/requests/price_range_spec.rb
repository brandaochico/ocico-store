# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# The price range (PriceRange): filtered on the server, by the card's price,
# on all products and on a category's page; and carried along by the links
# and the filter box that reload the page.
RSpec.describe "Price range", type: :request do
  let!(:store) { create(:store) }
  let(:types) { create(:taxonomy, name: "Tipo") }
  let!(:boxes) { create(:taxon, name: "Booster Box", taxonomy: types, parent: types.root) }

  before do
    { "cheap" => 39.9, "mid" => 300, "dear" => 1_500, "rare" => 12_000 }.each do |name, price|
      create(:product, name:, price:, taxons: [ boxes ])
    end
  end

  def names = assigns(:products).map(&:name)

  it "lists everything without a range" do
    get products_path

    expect(names).to contain_exactly("cheap", "mid", "dear", "rare")
  end

  it "keeps the products from the floor up, with no ceiling" do
    get products_path(preco_min: "300")

    expect(names).to contain_exactly("mid", "dear", "rare")
  end

  it "keeps the products up to the ceiling, with no floor" do
    get products_path(preco_max: "300")

    expect(names).to contain_exactly("cheap", "mid")
  end

  it "takes exact amounts, cents included" do
    get products_path(preco_min: "39.9", preco_max: "299.99")

    expect(names).to eq([ "cheap" ])
  end

  it "filters a category's page too, in the order picked" do
    get "/produtos/booster-box", params: { preco_min: "100", ordem: "maior-preco" }

    expect(names).to eq(%w[rare dear mid])
  end

  it "ignores a ceiling at or below the floor, and anything that isn't an amount" do
    get products_path(preco_min: "300", preco_max: "300")
    expect(names).to contain_exactly("mid", "dear", "rare")

    get products_path(preco_min: "abc", preco_max: "-5")
    expect(names.size).to eq(4)
  end

  it "lists 48 products a page" do
    expect(Spree::Config.products_per_page).to eq(48)
  end

  describe "the page" do
    let(:page) { Nokogiri::HTML(response.body) }

    it "starts the slider at the bounds in the address" do
      get products_path(preco_min: "300", preco_max: "2000")

      range = page.at_css("[data-controller=price-range]")
      expect(range["data-price-range-min-value"]).to eq("300")
      expect(range["data-price-range-max-value"]).to eq("2000")
      expect(JSON.parse(range["data-price-range-steps-value"]))
        .to eq([ 0, 100, 200, 300, 400, 500, 600, 700, 800, 900, 1000, 2000, 3000, 4000, 5000, 6000, 7000, 8000, 9000, 10000 ])
    end

    it "carries the range in Ordenar, the filter box's search and its Limpar Filtros" do
      get products_path(preco_min: "300", ordem: "z-a")

      sort_link = page.css("a[href*='ordem=a-z']").first[:href]
      expect(Rack::Utils.parse_nested_query(URI(sort_link).query)).to include("preco_min" => "300")

      box = page.at_css("#sidebar_products_search")
      expect(box.at_css("input[name=preco_min]")["value"]).to eq("300")
      expect(box.at_css("input[name=preco_max]")["disabled"]).to eq("disabled")
      clear = box.css("a").find { it.text.strip == "Limpar Filtros" }[:href]
      expect(Rack::Utils.parse_nested_query(URI(clear).query)).to eq("ordem" => "z-a", "preco_min" => "300")
    end
  end
end
