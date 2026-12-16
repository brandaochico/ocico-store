# frozen_string_literal: true

require 'solidus_starter_frontend_spec_helper'

# products/show is fragment-cached; the quantity counter's limit depends on
# the visitor's own cart, so one visitor's cart must not leak into another's
# cached page.
RSpec.describe 'Product page cache', type: :request, caching: true do
  let!(:store) { create(:store) }
  let!(:product) { create(:product, name: "Solidus mug set") }

  around do |example|
    original = ActionController::Base.cache_store
    ActionController::Base.cache_store = ActiveSupport::Cache::MemoryStore.new
    example.run
  ensure
    ActionController::Base.cache_store = original
  end

  before { product.master.stock_items.update_all(count_on_hand: 2) }

  it "doesn't serve one visitor's cart-based limit to another" do
    post cart_line_items_path, params: { variant_id: product.master.id, quantity: 2 }
    get product_path(product)
    expect(response.body).to include(I18n.t("storefront.quantity_stepper.all_in_cart"))
    expect(response.body).to match(/data-stock="0"/)

    reset! # a different visitor, with no cart

    get product_path(product)
    expect(response.body).to match(/data-stock="2"/)
    expect(response.body).to match(/data-quantity-stepper-max-value="2"/)
  end
end
