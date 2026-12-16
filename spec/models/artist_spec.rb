# frozen_string_literal: true

require 'solidus_starter_frontend_spec_helper'

RSpec.describe Artist do
  let!(:property) { create(:property, name: Artist::PROPERTY_NAME, presentation: "Artista") }

  it "lists names alphabetically ignoring case, spelled as typed" do
    [ "tayu", "OKUBO", "Asako Ito", "kamonabe", "Gemi" ].each { |name| described_class.create!(name:) }

    expect(described_class.names).to eq([ "Asako Ito", "Gemi", "kamonabe", "OKUBO", "tayu" ])
  end

  it "rejects a name already taken in another case" do
    described_class.create!(name: "OKUBO")

    expect(described_class.new(name: "Okubo")).not_to be_valid
  end

  it "renames itself on the products credited to it" do
    artist = described_class.create!(name: "Shibuzoh")
    product = create(:product)
    product.set_property(Artist::PROPERTY_NAME, "Shibuzoh")
    other = create(:product)
    other.set_property(Artist::PROPERTY_NAME, "Gemi")

    expect { artist.update!(name: "Shibuzoh.") }.to(change { product.reload.updated_at })

    expect(product.property(Artist::PROPERTY_NAME)).to eq("Shibuzoh.")
    expect(other.property(Artist::PROPERTY_NAME)).to eq("Gemi")
  end
end
