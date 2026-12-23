# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# Changing a variant's language on the classic admin's variant form moves the
# product to that language's country (LanguageOrigins).
RSpec.describe "A variant's origin in the admin", type: :request do
  let!(:store) { create(:store) }
  let(:origem) { create(:taxonomy, name: "Origem") }
  let!(:japao) { create(:taxon, taxonomy: origem, parent: origem.root, name: "Japão 🇯🇵") }
  let!(:brasil) { create(:taxon, taxonomy: origem, parent: origem.root, name: "Brasil 🇧🇷") }
  let(:language) { create(:option_type, name: "language", presentation: "Idioma") }
  let(:jpn) { create(:option_value, option_type: language, name: "jpn", presentation: "Japonês") }
  let(:por) { create(:option_value, option_type: language, name: "por", presentation: "Português") }
  let(:product) { create(:product, option_types: [ language ]) }
  let!(:variant) { create(:variant, product:, option_values: [ jpn ]) }

  before { sign_in(create(:admin_user), scope: :spree_admin) }

  it "follows the language picked on the variant form" do
    expect(product.reload.taxons).to eq([ japao ])

    patch spree.admin_product_variant_path(product, variant), params: { variant: { option_value_ids: [ por.id ] } }

    expect(variant.reload.option_values).to eq([ por ])
    expect(product.reload.taxons).to eq([ brasil ])
  end
end
