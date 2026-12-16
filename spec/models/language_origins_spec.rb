# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# A variant's country follows its language, and the product's Origem taxons
# follow its variants (LanguageOrigins, app/overrides/variant_origin.rb).
RSpec.describe LanguageOrigins do
  let(:origem) { create(:taxonomy, name: "Origem") }
  let!(:brasil) { create(:taxon, taxonomy: origem, parent: origem.root, name: "Brasil 🇧🇷") }
  let!(:japao) { create(:taxon, taxonomy: origem, parent: origem.root, name: "Japão 🇯🇵") }
  let!(:eua) { create(:taxon, taxonomy: origem, parent: origem.root, name: "EUA 🇺🇸") }
  let(:tipo) { create(:taxonomy, name: "Tipo") }
  let!(:singles) { create(:taxon, taxonomy: tipo, parent: tipo.root, name: "Cartas Avulsas") }

  let(:language) { create(:option_type, name: "language", presentation: "Idioma") }
  let(:eng) { create(:option_value, option_type: language, name: "eng", presentation: "Inglês") }
  let(:jpn) { create(:option_value, option_type: language, name: "jpn", presentation: "Japonês") }
  let(:fra) { create(:option_value, option_type: language, name: "fra", presentation: "Francês") }
  let(:condition) { create(:option_type, name: "condition", presentation: "Condição") }
  let(:nm) { create(:option_value, option_type: condition, name: "nm", presentation: "NM — Near Mint") }

  let(:product) { create(:product, option_types: [ condition, language ], taxons: [ brasil, singles ]) }

  def origins = product.reload.taxons.select { |taxon| taxon.taxonomy == origem }.map(&:name).sort

  it "gives a variant the country of its language" do
    variant = create(:variant, product:, option_values: [ nm, jpn ])

    expect(variant.origin_taxon).to eq(japao)
  end

  it "makes the product's Origem its variants' countries, keeping its other taxons" do
    create(:variant, product:, option_values: [ nm, jpn ])
    create(:variant, product:, option_values: [ eng ])

    expect(origins).to eq([ "EUA 🇺🇸", "Japão 🇯🇵" ])
    expect(product.taxons).to include(singles)
  end

  it "follows a variant's language when it's changed, as the admin's variant form does" do
    variant = create(:variant, product:, option_values: [ nm, jpn ])
    expect(origins).to eq([ "Japão 🇯🇵" ])

    variant.update!(option_value_ids: [ nm.id, eng.id ])

    expect(origins).to eq([ "EUA 🇺🇸" ])
  end

  it "drops a removed variant's country" do
    create(:variant, product:, option_values: [ jpn ])
    english = create(:variant, product:, option_values: [ eng ])

    english.discard

    expect(origins).to eq([ "Japão 🇯🇵" ])
  end

  it "leaves the hand-picked Origem alone when no variant maps to a country" do
    create(:variant, product:, option_values: [ nm, fra ])

    expect(origins).to eq([ "Brasil 🇧🇷" ])
  end
end
