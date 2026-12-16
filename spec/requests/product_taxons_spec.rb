# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# "Veja também" on the product page: the product's categories, separated by •.
RSpec.describe "The product page's related categories", type: :request do
  let!(:store) { create(:store) }

  it "separates the categories with a bullet, with none before the first or after the last" do
    taxonomy = create(:taxonomy)
    china = create(:taxon, taxonomy:, parent: taxonomy.root, name: "China")
    booster = create(:taxon, taxonomy:, parent: taxonomy.root, name: "Booster Unitário")
    product = create(:product, taxons: [ china, booster ])

    get product_path(product)

    list = response.body[/<ul class="product-taxons__list.*?<\/ul>/m]
    expect(list.scan(/<li[^>]*>/).size).to eq(3)
    # The product's taxons come in no guaranteed order.
    expect(list).to match(/China.*•.*Booster Unitário|Booster Unitário.*•.*China/m)
    expect(list.scan("•").size).to eq(1)
  end
end
