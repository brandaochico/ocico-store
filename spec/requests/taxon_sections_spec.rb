# frozen_string_literal: true

require 'solidus_starter_frontend_spec_helper'

# The header's taxonomies are listed under their own prefix (TaxonSections);
# Solidus's /t/* stays only to send old links there.
RSpec.describe 'Category URLs', type: :request do
  def taxon_in(taxonomy_name, name)
    taxonomy = Spree::Taxonomy.find_by(name: taxonomy_name) || create(:taxonomy, name: taxonomy_name)
    create(:taxon, name:, taxonomy:, parent: taxonomy.root)
  end

  let!(:collection) { taxon_in(Collections::TAXONOMY_NAME, "Obsidian Flames") }
  let!(:boxes) { taxon_in("Tipo", "Booster Box") }
  let!(:japan) { taxon_in(LanguageOrigins::TAXONOMY_NAME, "Japão") }

  it "lists each taxonomy's taxons under its prefix" do
    { "/colecoes/obsidian-flames" => collection, "/produtos/booster-box" => boxes, "/pais/japao" => japan }.each do |path, taxon|
      get path

      expect(response).to have_http_status(:ok)
      expect(assigns(:taxon)).to eq(taxon)
    end
  end

  it "doesn't take a taxon from another taxonomy under a prefix" do
    get "/pais/booster-box"

    expect(response).to have_http_status(:not_found)
  end

  it "sends an old /t/ link to the new address, filters kept" do
    get "/t/#{collection.permalink}", params: { search: { artist_any: [ "OKUBO" ] } }

    expect(response).to have_http_status(:moved_permanently)
    location = URI(response.location)
    expect(location.path).to eq("/colecoes/obsidian-flames")
    expect(Rack::Utils.parse_nested_query(location.query)).to eq("search" => { "artist_any" => [ "OKUBO" ] })
  end

  it "sends a taxonomy's root, which lists every product, to the page listing that taxonomy" do
    get "/t/#{collection.taxonomy.root.permalink}"
    expect(response).to redirect_to(collections_path)

    get "/t/#{boxes.taxonomy.root.permalink}"
    expect(response).to redirect_to(products_path)
  end

  it "sends a collection's address from before a rename to the current one" do
    collection.update!(name: "Chamas Obsidianas", permalink_part: "chamas-obsidianas")

    get "/colecoes/obsidian-flames"

    expect(response).to redirect_to("/colecoes/chamas-obsidianas")
  end

  it "keeps /t/ for a taxonomy the header doesn't list" do
    other = taxon_in("Categories", "Clothing")

    get "/t/#{other.permalink}"

    expect(response).to have_http_status(:ok)
  end
end
