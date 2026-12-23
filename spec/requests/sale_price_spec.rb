# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# A variant on sale (app/overrides/variant_original_price.rb): the original
# price struck through above the price, in Vintage and dark green, wherever
# the product shows with its photo — and nowhere it's being paid for.
RSpec.describe "Sale prices", type: :request do
  let!(:store) { create(:store) }
  let(:types) { create(:taxonomy, name: "Tipo") }
  let!(:boxes) { create(:taxon, name: "Booster Box", taxonomy: types, parent: types.root) }
  let(:product) { create(:product, name: "Obsidian Flames Booster Box", price: 899.9, taxons: [ boxes ]) }

  def struck = Nokogiri::HTML(response.body).css("s").map { it.text.squish }

  context "on sale" do
    before { product.update!(original_price: 999.9) }

    it "shows the original price struck through above the price on the product page" do
      get product_path(product)

      header = Nokogiri::HTML(response.body).at_css("#product-price")
      expect(header.at_css("s")["class"]).not_to include("hidden")
      expect(header.at_css("s").text.squish).to include("R$999,90")
      expect(header.at_css("[itemprop=price]")["class"]).to include("font-heading", "text-sale")
    end

    it "shows it on the product cards" do
      get "/produtos/booster-box"

      expect(struck).to include(a_string_including("R$999,90"))
      expect(Nokogiri::HTML(response.body).at_css(".product-card_price .text-sale").text).to include("R$899,90")
    end

    it "shows it in the cart, but the cart's total is the price paid" do
      post cart_line_items_path, params: { variant_id: product.master.id, quantity: 2 }
      get cart_path

      expect(struck).to include(a_string_including("R$999,90"), a_string_including("R$1.999,80"))
      summary = Nokogiri::HTML(response.body).css("s").map { it.ancestors("[class*=summary]").any? }
      expect(summary).to all(be(false))
      expect(Spree::Order.last.item_total).to eq(1_799.8)
    end
  end

  it "shows a variant's sale only for that variant, tab by tab" do
    condition = create(:option_type, name: "condition", presentation: "Condição")
    nm = create(:variant, product:, price: 100, original_price: 130,
                option_values: [ create(:option_value, option_type: condition, name: "nm", presentation: "NM") ])
    sp = create(:variant, product:, price: 80,
                option_values: [ create(:option_value, option_type: condition, name: "sp", presentation: "SP") ])

    get product_path(product)

    radios = Nokogiri::HTML(response.body).css("[data-js=variant-radio]").index_by { it["value"].to_i }
    expect(Nokogiri::HTML.fragment(radios[nm.id]["data-original-price"]).text).to eq("R$130,00")
    expect(radios[sp.id]["data-original-price"]).to eq("")
  end

  # Booster Gem Pack Vol. 6, 2026-12-18: the master at R$25, its one variant
  # on sale at R$21 (was R$25). The cards showed the master's R$25, no sale.
  context "a product sold through its variants, one on sale" do
    before do
      product.update!(price: 25)
      language = create(:option_type, name: "language", presentation: "Idioma")
      create(:variant, product:, price: 21, original_price: 25,
             option_values: [ create(:option_value, option_type: language, name: "chs", presentation: "Chinês") ])
    end

    it "shows the variant's sale on the product cards" do
      get "/produtos/booster-box"

      expect(struck).to include(a_string_including("R$25,00"))
      expect(Nokogiri::HTML(response.body).at_css(".product-card_price .text-sale").text).to include("R$21,00")
    end

    it "sorts and filters it by the variant's price" do
      create(:product, name: "Other box", price: 23, taxons: [ boxes ])

      get products_path(ordem: "menor-preco")
      expect(assigns(:products).map(&:name)).to eq([ product.name, "Other box" ])

      get products_path(preco_max: 22)
      expect(assigns(:products).map(&:name)).to eq([ product.name ])
    end
  end

  it "shows the price alone off sale" do
    get product_path(product)

    header = Nokogiri::HTML(response.body).at_css("#product-price")
    expect(header.at_css("s")["class"]).to include("hidden")
    expect(header.at_css("[itemprop=price]")["class"]).to include("font-body", "text-body-lg")
  end

  context "in the admins" do
    before { sign_in(create(:admin_user), scope: :spree_admin) }

    it "edits the master's on the classic product form" do
      get spree.edit_admin_product_path(product), params: { solidus_admin: false }
      expect(response.body).to include('name="product[original_price]"')
      expect(response.body).not_to include("translation missing")

      patch spree.admin_product_path(product), params: { product: { original_price: "999.90" } }
      expect(product.master.reload.original_price).to eq(999.9)
    end

    it "edits a variant's on the classic variant form" do
      variant = create(:variant, product:)
      get spree.edit_admin_product_variant_path(product, variant)
      expect(response.body).to include('name="variant[original_price]"')

      patch spree.admin_product_variant_path(product, variant), params: { variant: { original_price: "120.00" } }
      expect(variant.reload.original_price).to eq(120)
    end

    it "has the master's field on solidus_admin's product page" do
      get solidus_admin.edit_product_path(product)

      expect(response.body).to include('name="product[original_price]"')
    end
  end
end
