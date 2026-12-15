# frozen_string_literal: true

require "rails_helper"

# The fields a "Coleções" taxon gets from app/overrides/collection_taxon.rb.
RSpec.describe "A collection taxon" do
  let(:taxonomy) { create(:taxonomy, name: Collections::TAXONOMY_NAME) }
  let(:collection) { create(:taxon, taxonomy:, parent: taxonomy.root, name: "Mega Symphonia") }

  describe "#country_flags" do
    it "is the country's flag" do
      collection.country_iso = "JP"

      expect(collection.country_flags).to eq([ "🇯🇵" ])
    end

    it "is Brazil's and the US's for an international collection (no country)" do
      expect(collection).to be_international
      expect(collection.country_flags).to eq([ "🇧🇷", "🇺🇸" ])
    end
  end

  it "normalizes the country, a blank one meaning international" do
    collection.update!(country_iso: " cn ")
    expect(collection.country_iso).to eq("CN")

    collection.update!(country_iso: "")
    expect(collection.country_iso).to be_nil
  end

  it "rejects a country that isn't a two-letter code" do
    collection.country_iso = "JPN"

    expect(collection).not_to be_valid
  end

  it "rejects a credit link that isn't a web address" do
    collection.sprite_credit_url = "javascript:alert(1)"

    expect(collection).not_to be_valid
  end

  it "accepts a PNG sprite and rejects anything that isn't an image" do
    collection.sprite.attach(io: file_fixture("sprite.png").open, filename: "sprite.png", content_type: "image/png")
    expect(collection).to be_valid

    collection.sprite.attach(io: StringIO.new("text"), filename: "sprite.txt", content_type: "text/plain")
    expect(collection).not_to be_valid
    expect(collection.errors[:sprite]).to be_present
  end

  it "lists only the Coleções taxonomy's sets, not its root nor other taxonomies' taxons" do
    origin = create(:taxonomy, name: "Origem")
    create(:taxon, taxonomy: origin, parent: origin.root, name: "Japão")

    expect(Spree::Taxon.collections).to contain_exactly(collection)
  end
end
