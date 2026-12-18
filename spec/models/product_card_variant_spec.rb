# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# app/overrides/product_card_variant.rb: the price a product is listed at is
# the one its page opens on, never its master's when it has variants.
RSpec.describe "A product's card variant" do
  let(:condition) { create(:option_type, name: "condition", presentation: "Condição") }

  def variant(product, price:, position:, original_price: nil)
    create(:variant, product:, price:, original_price:,
           option_values: [ create(:option_value, option_type: condition) ]).tap { it.update!(position:) }
  end

  it "is the first variant, by position" do
    product = create(:product, price: 10)
    variant(product, price: 25, position: 2)
    first = variant(product, price: 20, position: 1)

    expect(product.reload.card_variant).to eq(first)
    expect(product.card_price.to_s).to eq(Spree::Money.new(20).to_s)
  end

  it "is the master for a product without variants" do
    product = create(:product, price: 10)

    expect(product.card_variant).to eq(product.master)
    expect(product.card_price.to_s).to eq(Spree::Money.new(10).to_s)
  end

  it "shows the variant's sale, not the master's price" do
    product = create(:product, price: 25)
    variant(product, price: 21, position: 1, original_price: 25)

    expect(product.reload.card_price.to_s).to eq(Spree::Money.new(21).to_s)
    expect(product.card_original_price.to_s).to eq(Spree::Money.new(25).to_s)
  end

  it "ignores the master's original price when the product has variants" do
    product = create(:product, price: 25, original_price: 40)
    variant(product, price: 25, position: 1)

    expect(product.reload.card_original_price).to be_nil
  end

  it "is the page's default tab" do
    product = create(:product, price: 25)
    variant(product, price: 30, position: 2)
    first = variant(product, price: 21, position: 1)
    helper = Object.new.extend(ProductOptionsHelper)
    def helper.current_pricing_options = Spree::Config.default_pricing_options

    expect(helper.default_variant(product.reload)).to eq(first)
  end
end
