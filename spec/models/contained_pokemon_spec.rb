# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# "Pokémon na carta" (ContainedPokemon, app/overrides/product_contained_pokemon.rb).
RSpec.describe ContainedPokemon do
  it "keeps a name lowercase, without accents and single-spaced" do
    expect(described_class.normalize("  Flabébé   ")).to eq("flabebe")
    expect(described_class.normalize("Mr.  Mime")).to eq("mr. mime")
  end

  it "keeps several, comma-separated, each once" do
    expect(described_class.normalize("Pikachu,Zekrom , pikachu,, ")).to eq("pikachu, zekrom")
    expect(described_class.names("pikachu, zekrom")).to eq(%w[pikachu zekrom])
  end

  it "is nil when it names no Pokémon" do
    expect(described_class.normalize(" , ")).to be_nil
    expect(described_class.normalize(nil)).to be_nil
  end

  it "is how a product saves it" do
    product = create(:product, contained_pokemon: "Pokémon Pikachu, ZEKROM")

    expect(product.reload.contained_pokemon).to eq("pokemon pikachu, zekrom")
    expect(product.contained_pokemon_names).to eq([ "pokemon pikachu", "zekrom" ])
  end
end
