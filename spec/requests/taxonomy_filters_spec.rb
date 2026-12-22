# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# The País, Tipo and Coleções filters (TaxonomyProductFilters) on a category's
# page, whose own query already narrows the products to one taxon.
RSpec.describe "Taxonomy filters on a category's page", type: :request do
  let!(:store) { create(:store) }

  def taxon(name, taxonomy_name)
    taxonomy = Spree::Taxonomy.find_by(name: taxonomy_name) || create(:taxonomy, name: taxonomy_name)
    taxonomy.taxons.find_by(name:) || create(:taxon, name:, taxonomy:, parent: taxonomy.root)
  end

  before do
    {
      "Pikachu" => [ MainNavigationHelper::SINGLES_TAXON_NAME, "Japão 🇯🇵", "Base Set" ],
      "Charizard" => [ MainNavigationHelper::SINGLES_TAXON_NAME, "EUA 🇺🇸", "Base Set" ],
      "Gengar" => [ MainNavigationHelper::SINGLES_TAXON_NAME, "Japão 🇯🇵", "Fossil" ],
      "Caixa Japonesa" => [ "Booster Box", "Japão 🇯🇵", "Base Set" ]
    }.each do |name, (type, origin, collection)|
      product = create(:product, name:)
      product.taxons << [ taxon(type, "Tipo"), taxon(origin, LanguageOrigins::TAXONOMY_NAME),
                          taxon(collection, Collections::TAXONOMY_NAME) ]
    end
  end

  def names_at(path, **search)
    get path, params: { search: }
    expect(response).to have_http_status(:ok)
    assigns(:products).map(&:name)
  end

  it "filters the singles by country" do
    expect(names_at("/cartas", origin_any: [ "Japão 🇯🇵" ])).to contain_exactly("Pikachu", "Gengar")
  end

  it "lists the singles of any of the ticked countries" do
    expect(names_at("/cartas", origin_any: [ "Japão 🇯🇵", "EUA 🇺🇸" ])).to contain_exactly("Pikachu", "Gengar", "Charizard")
  end

  it "combines the country with the collection" do
    expect(names_at("/cartas", origin_any: [ "Japão 🇯🇵" ], collection_any: [ "Base Set" ])).to eq([ "Pikachu" ])
  end

  it "filters a country's page by product type" do
    expect(names_at("/pais/japao", product_type_any: [ "Booster Box" ])).to eq([ "Caixa Japonesa" ])
  end
end
