# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# The line above a product's name about its units on hand (StockNoticeHelper).
RSpec.describe "Stock notice on the product page", type: :request do
  let!(:store) { create(:store) }
  let(:types) { create(:taxonomy, name: "Tipo") }
  let(:boxes) { create(:taxon, name: "Booster Box", taxonomy: types, parent: types.root) }
  let(:singles) { create(:taxon, name: MainNavigationHelper::SINGLES_TAXON_NAME, taxonomy: types, parent: types.root) }
  let(:product) { create(:product, name: "Obsidian Flames Booster Box", taxons: [ boxes ]) }

  def stock(variant, count) = variant.stock_items.update_all(count_on_hand: count, backorderable: true) && variant.touch
  def page = Nokogiri::HTML(response.body)
  def notice = page.at_css("[data-variant-price-target=stockNotice]")

  it "says it's the last unit, in Vintage and orange, right above the name" do
    stock(product.master, 1)

    get product_path(product)

    expect(notice.text.squish).to eq("🔥 Última Unidade")
    expect(notice.at_css("span")["class"]).to include("font-heading", "text-ember")
    expect(notice.next_element.name).to eq("h1")
  end

  it "says how many units there are when there are more, in Compagnon and dark green" do
    stock(product.master, 3)

    get product_path(product)

    expect(notice.text.squish).to eq("Unidades disponíveis: 3")
    expect(notice.at_css("span")["class"]).to include("font-body", "text-sale")
  end

  it "says nothing for a single card" do
    product.update!(taxons: [ singles ])
    stock(product.master, 1)

    get product_path(product)

    expect(notice.text).to be_empty
  end

  it "says nothing when sold out" do
    stock(product.master, 0)

    get product_path(product)

    expect(notice.text).to be_empty
  end

  it "gives each variant its own, for the tabs to swap in" do
    language = create(:option_type, name: "language", presentation: "Idioma")
    english = create(:variant, product:, option_values: [ create(:option_value, option_type: language, name: "eng") ])
    japanese = create(:variant, product:, option_values: [ create(:option_value, option_type: language, name: "jpn") ])
    stock(english, 4)
    stock(japanese, 1)

    get product_path(product)

    expect(notice.text.squish).to eq("Unidades disponíveis: 4")
    radios = page.css("[data-js=variant-radio]").index_by { it["value"].to_i }
    expect(Nokogiri::HTML.fragment(radios[japanese.id]["data-stock-notice"]).text).to eq("🔥 Última Unidade")
  end
end
