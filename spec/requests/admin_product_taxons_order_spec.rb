# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# The classic admin's category field shows a product's taxons in the order
# GET /api/taxons?ids= returns them (app/overrides/api_taxons_ids_order.rb).
RSpec.describe "A product's categories in the admin's category field", type: :request do
  let!(:store) { create(:store) }
  let!(:admin) { create(:admin_user, spree_api_key: "secret") }

  def taxon_in(taxonomy_name, name)
    taxonomy = Spree::Taxonomy.find_by(name: taxonomy_name) || create(:taxonomy, name: taxonomy_name)
    create(:taxon, taxonomy:, parent: taxonomy.root, name:)
  end

  it "come in the fixed order — Origem, Tipo, Coleções, then the rest — whatever order the ids are asked in" do
    taxons = [ taxon_in("Brands", "Pokémon"), taxon_in("Coleções", "Ascended Heroes"),
               taxon_in("Tipo", "Cartas Avulsas"), taxon_in("Origem", "Japão") ]

    get "/api/taxons", params: { ids: taxons.map(&:id).join(","), per_page: 4, without_children: true },
      headers: { "Authorization" => "Bearer secret" }

    expect(response.parsed_body["taxons"].map { it["name"] })
      .to eq([ "Japão", "Cartas Avulsas", "Ascended Heroes", "Pokémon" ])
  end

  it "leaves the search the field runs as you type in its own order" do
    taxon_in("Coleções", "Ascended Heroes")
    taxon_in("Origem", "Japão")

    get "/api/taxons", params: { q: { name_cont: "a" }, without_children: true },
      headers: { "Authorization" => "Bearer secret" }

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body["taxons"].map { it["name"] }).to include("Ascended Heroes", "Japão")
  end
end
