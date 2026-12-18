# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe ProductCardComponent, type: :component do
  include FactoryBot::Syntax::Methods

  it "renders the product with its main image and price" do
    product = build(:product, name: "The best product", id: 123, price: 19.99)
    rendered_component = render_inline(described_class.new(product))

    aggregate_failures do
      expect(rendered_component.css("li .product-card_header a").to_html).to include("The best product")
      expect(rendered_component.css("li .product-card_header a").first[:href]).to eq('/produtos/outros/123')
      expect(rendered_component.css("li .product-card_image a").first[:href]).to eq('/produtos/outros/123')
      expect(rendered_component.css(".product-card_price").text).to include("R$19,99")
    end
  end

  describe "browsing" do
    let(:condition) { create(:option_type, name: "condition", presentation: "Condição") }
    let(:product) { create(:product, price: 7.5) }

    before do
      [ [ "nm", 7.5 ], [ "sp", 7 ] ].each_with_index do |(code, price), position|
        create(:variant, product:, price:, option_values: [ create(:option_value, option_type: condition, name: code) ])
          .update!(position: position + 1)
      end
    end

    it "gives a listing's card every variant's link and price, the first shown" do
      card = render_inline(described_class.new(product.reload, browsable: true))
      variants = JSON.parse(card.at_css("li")["data-product-card-variants-value"])

      expect(card.at_css("li")["data-controller"]).to eq("product-card")
      expect(card.at_css(".product-card__count").text.squish).to eq("2")
      expect(variants.map { it["url"] }).to eq([ "/produtos/outros/#{product.slug}", "/produtos/outros/#{product.slug}?variante=#{product.variants.second.id}" ])
      prices = card.css("[data-product-card-target=price]")
      expect(prices.map { it.text.squish }).to eq([ "R$7,50", "R$7,00" ])
      expect(prices.map { it.key?("hidden") }).to eq([ false, true ])
    end

    it "leaves the other cards plain" do
      card = render_inline(described_class.new(product.reload, home_collection: true))

      expect(card.at_css("li")["data-controller"]).to be_nil
      expect(card.css(".product-card__count, .product-card__arrow, [data-product-card-target=price][hidden]")).to be_empty
    end
  end
end
