# frozen_string_literal: true

require 'solidus_starter_frontend_spec_helper'

# The variant tabs over the product gallery are how the variant to buy is
# picked (variant_tabs_controller.js), so what's in the cart is the variant
# whose photos were on screen.
RSpec.describe 'Variant tabs', type: :system, js: true do
  let!(:store) { create(:store) }
  let(:condition) { create(:option_type, name: "condition", presentation: "Condição", position: 1) }
  let(:language) { create(:option_type, name: "language", presentation: "Idioma", position: 2) }
  let(:nm) { create(:option_value, option_type: condition, name: "nm", presentation: "NM — Near Mint") }
  let(:sp) { create(:option_value, option_type: condition, name: "sp", presentation: "SP — Levemente Jogada") }
  let(:eng) { create(:option_value, option_type: language, name: "eng", presentation: "Inglês") }
  let(:jpn) { create(:option_value, option_type: language, name: "jpn", presentation: "Japonês") }
  let(:product) { create(:product, name: "Charizard ex", option_types: [ condition, language ]) }
  let!(:nm_eng) { create(:variant, product:, option_values: [ nm, eng ]) }
  let!(:sp_jpn) { create(:variant, product:, option_values: [ sp, jpn ]) }

  before { Spree::StockItem.update_all(count_on_hand: 5) }

  def selected_tab = find("[role=tab][aria-selected=true]").text

  it "selects a tab's variant for purchase when the tab is picked" do
    visit product_path(product)
    expect(selected_tab).to eq("NM / ENG")

    click_button "SP / JPN"

    expect(selected_tab).to eq("SP / JPN")
    expect(page).to have_css("#variant-panel-#{sp_jpn.id}:not([hidden])")
    expect(page).to have_css("#variant-panel-#{nm_eng.id}[hidden]", visible: :hidden)
    expect(find("#variant_id_#{sp_jpn.id}", visible: :hidden)).to be_checked

    add_to_cart
    expect(page).to have_content("SP — Levemente Jogada")
    expect(Spree::Order.last.line_items.map(&:variant)).to eq([ sp_jpn ])
  end

  it "has no other option selector, and spells out the selected variant's options" do
    visit product_path(product)

    expect(page).not_to have_css("label.selection-items")
    within(".variant-summary") do
      expect(page).to have_content("Condição: NM — Near Mint")
      expect(page).to have_content("Idioma: Inglês")
    end

    click_button "SP / JPN"

    within(".variant-summary") do
      expect(page).to have_content("Condição: SP — Levemente Jogada")
      expect(page).to have_content("Idioma: Japonês")
    end
  end

  it "hides the options the selected variant doesn't have" do
    grading = create(:option_type, name: "grading", presentation: "Grading", position: 3)
    psa10 = create(:option_value, option_type: grading, name: "psa10", presentation: "PSA 10")
    product.option_types << grading
    nm_eng.option_values << psa10

    visit product_path(product)
    expect(page).to have_css(".variant-summary", text: "Grading: PSA 10")

    click_button "SP / JPN"

    within(".variant-summary") do
      expect(page).to have_content("Condição: SP — Levemente Jogada")
      expect(page).not_to have_content("Grading")
    end

    click_button "NM / ENG / PSA10"
    expect(page).to have_css(".variant-summary", text: "Grading: PSA 10")
  end

  it "shows the selected variant's country, from its language" do
    origem = create(:taxonomy, name: "Origem")
    create(:taxon, taxonomy: origem, parent: origem.root, name: "Japão 🇯🇵")
    create(:taxon, taxonomy: origem, parent: origem.root, name: "EUA 🇺🇸")
    nm_eng.save! # syncs the product's Origem now that the taxons exist

    visit product_path(product)
    expect(page).to have_css(".variant-summary", text: "Origem: EUA 🇺🇸")

    click_button "SP / JPN"

    expect(page).to have_css(".variant-summary", text: "Origem: Japão 🇯🇵")
    expect(page).to have_content("Japão 🇯🇵")
  end

  it "shows the picked variant's price, under the name and on the button" do
    nm_eng.default_price.update!(amount: 40)
    sp_jpn.default_price.update!(amount: 25)

    visit products_path # then in through a link, as a Turbo visit
    click_link product.name, match: :first

    expect(page).to have_css("#product-price", text: "40,00")
    expect(page).to have_css("#cta_price", text: "40,00")

    click_button "SP / JPN"

    expect(page).to have_css("#product-price", text: "25,00")
    expect(page).to have_css("#cta_price", text: "25,00")
  end

  it "shows the struck-through original price only on the tabs whose variant is on sale" do
    nm_eng.update!(original_price: nm_eng.price + 50)
    visit product_path(product)

    within("#product-price") do
      expect(page).to have_css("s", visible: true)
      expect(page).to have_css(".text-sale")
    end

    click_button "SP / JPN"

    within("#product-price") do
      expect(page).to have_no_css("s", visible: true)
      expect(page).to have_no_css(".text-sale")
    end

    click_button "NM / ENG"

    within("#product-price") { expect(page).to have_css("s", visible: true) }
  end

  it "says how many units the picked tab's variant has left" do
    sp_jpn.stock_items.update_all(count_on_hand: 1)
    sp_jpn.touch
    visit product_path(product)
    expect(page).to have_css("[data-variant-price-target=stockNotice]", text: "Unidades disponíveis: 5")

    click_button "SP / JPN"

    expect(page).to have_css("[data-variant-price-target=stockNotice]", text: "🔥 Última Unidade")
  end
end
