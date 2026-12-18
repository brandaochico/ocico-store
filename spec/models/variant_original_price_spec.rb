# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# app/overrides/variant_original_price.rb
RSpec.describe "Variant original price" do
  let(:pricing_options) { Spree::Config.default_pricing_options }
  let(:variant) { create(:variant, price: 100) }

  it "puts the variant on sale when above its price" do
    variant.update!(original_price: 150)

    expect(variant.original_price_money(pricing_options).to_d).to eq(150)
  end

  it "isn't a sale when blank, or not above the price" do
    expect(variant.original_price_money(pricing_options)).to be_nil

    variant.update!(original_price: 100)
    expect(variant.original_price_money(pricing_options)).to be_nil

    variant.update!(original_price: 80)
    expect(variant.original_price_money(pricing_options)).to be_nil
  end

  it "must be positive" do
    variant.original_price = 0

    expect(variant).not_to be_valid
  end

  it "is the master's on the product, like price" do
    product = create(:product, price: 50)
    product.update!(original_price: 70)

    expect(product.master.reload.original_price).to eq(70)
  end

  it "never changes what's charged" do
    variant.update!(original_price: 150)
    order = create(:order)
    order.contents.add(variant, 2)

    expect(order.line_items.first.price).to eq(100)
    expect(order.reload.item_total).to eq(200)
  end
end
