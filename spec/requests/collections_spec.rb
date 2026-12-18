# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# /colecoes — every collection, with its code, flags and sprite.
RSpec.describe "The collections page", type: :request do
  let!(:store) { create(:store) }
  let(:taxonomy) { create(:taxonomy, name: Collections::TAXONOMY_NAME) }

  it "shows each collection's code followed by its country's flag, or Brazil's and the US's when international" do
    create(:taxon, taxonomy:, parent: taxonomy.root, name: "Mega Symphonia", description: "M1S", country_iso: "JP")
    create(:taxon, taxonomy:, parent: taxonomy.root, name: "Destined Rivals", description: "DRI")

    get collections_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to match(/M1S\s*<span title="Japão"[^>]*>🇯🇵</)
    expect(response.body).to match(/DRI\s*<span title="Internacional"[^>]*>🇧🇷 🇺🇸</)
  end

  it "shows the uploaded sprite and its credit" do
    collection = create(:taxon, taxonomy:, parent: taxonomy.root, name: "151", description: "MEW",
      sprite_credit_name: "kiriaura", sprite_credit_url: "https://example.com/mew")
    collection.sprite.attach(io: file_fixture("sprite.png").open, filename: "151.png", content_type: "image/png")

    get collections_path

    expect(response.body).to include("/rails/active_storage/", "151.png")
    expect(response.body).to include("kiriaura", "https://example.com/mew")
  end

  describe "a collection's own page" do
    let!(:collection) { create(:taxon, taxonomy:, parent: taxonomy.root, name: "151") }

    def title_row
      Nokogiri::HTML(response.body).at_css("h1.products__taxon-title").parent
    end

    it "shows the sprite right of the collection's name" do
      collection.sprite.attach(io: file_fixture("sprite.png").open, filename: "151.png", content_type: "image/png")

      get "/colecoes/151"

      expect(title_row.at_css("h1").text).to eq("151")
      expect(title_row.css(".sprite-stack img").map { |img| img["src"] }).to all(include("151.png"))
    end

    it "shows the name alone when the collection has no sprite" do
      get "/colecoes/151"

      expect(title_row.css(".sprite-stack")).to be_empty
    end
  end
end
