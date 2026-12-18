# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# app/overrides/product_market_value.rb
RSpec.describe "Product market value" do
  it "is kept on a featured product" do
    product = create(:product, featured: true, market_value: 149.9)

    expect(product.reload.market_value).to eq(149.9)
  end

  it "is cleared on a product that isn't featured, and when it stops being" do
    expect(create(:product, featured: false, market_value: 149.9).reload.market_value).to be_nil

    product = create(:product, featured: true, market_value: 149.9)
    product.update!(featured: false)
    expect(product.reload.market_value).to be_nil
  end

  it "must be positive" do
    product = build(:product, featured: true, market_value: 0)

    expect(product).not_to be_valid
    expect(product.errors).to include(:market_value)
  end
end
