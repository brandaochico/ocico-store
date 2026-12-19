# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# "Veja também" on the product page: the product's categories, separated by •.
RSpec.describe "The product page's related categories", type: :request do
  let!(:store) { create(:store) }

  def taxon_in(taxonomy_name, name)
    taxonomy = Spree::Taxonomy.find_by(name: taxonomy_name) || create(:taxonomy, name: taxonomy_name)
    create(:taxon, taxonomy:, parent: taxonomy.root, name:)
  end

  def related_list
    response.body[/<ul class="product-taxons__list.*?<\/ul>/m]
  end

  it "separates the categories with a bullet, with none before the first or after the last" do
    product = create(:product, taxons: [ taxon_in("Origem", "China"), taxon_in("Tipo", "Booster Unitário") ])

    get product_path(product)

    expect(related_list.scan(/<li[^>]*>/).size).to eq(3)
    expect(related_list.scan("•").size).to eq(1)
  end

  # ProductTaxonOrder: Solidus keeps no order of its own for a product's taxons.
  it "lists Origem, then Tipo, then Coleções, then any other taxonomy, whatever order they were saved in" do
    product = create(:product, taxons: [
      taxon_in("Brands", "Pokémon"), taxon_in("Coleções", "Ascended Heroes"),
      taxon_in("Tipo", "Cartas Avulsas"), taxon_in("Origem", "Japão")
    ])

    get product_path(product)

    names = related_list.scan(/<a [^>]*>([^<]+)<\/a>/).flatten
    expect(names).to eq([ "Japão", "Cartas Avulsas", "Ascended Heroes", "Pokémon" ])
  end
end
