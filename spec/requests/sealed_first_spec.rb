# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# A country's page lists its sealed products before its singles (SealedFirst),
# with the page's order — the taxon's own, or the "Ordenar" one — kept within
# each group. Other categories don't split.
RSpec.describe "Sealed products first on a country's page", type: :request do
  let!(:store) { create(:store) }
  let(:types) { create(:taxonomy, name: "Tipo") }
  let(:boxes) { create(:taxon, name: "Booster Box", taxonomy: types, parent: types.root) }
  let(:singles) { create(:taxon, name: MainNavigationHelper::SINGLES_TAXON_NAME, taxonomy: types, parent: types.root) }
  let(:origins) { create(:taxonomy, name: LanguageOrigins::TAXONOMY_NAME) }
  let(:japan) { create(:taxon, name: "Japão 🇯🇵", taxonomy: origins, parent: origins.root) }

  before do
    # Filed under Japão in this order, alternating singles and sealed.
    {
      "Pikachu" => [ 5, singles ],
      "Caixa B" => [ 40, boxes ],
      "Charizard" => [ 50, singles ],
      "Caixa A" => [ 30, boxes ]
    }.each do |name, (price, type)|
      product = create(:product, name:, price:)
      product.taxons << japan
      product.taxons << type
    end
  end

  def names = assigns(:products).map(&:name)

  it "lists the sealed products first, each group in the order they were filed" do
    get "/pais/japao"

    expect(response).to have_http_status(:ok)
    expect(names).to eq([ "Caixa B", "Caixa A", "Pikachu", "Charizard" ])
  end

  it "keeps the picked order within each group" do
    get "/pais/japao", params: { ordem: "maior-preco" }

    expect(names).to eq([ "Caixa B", "Caixa A", "Charizard", "Pikachu" ])
  end

  it "keeps the split across pages" do
    stub_spree_preferences(products_per_page: 3)

    get "/pais/japao", params: { ordem: "a-z", page: 2 }

    expect(names).to eq([ "Pikachu" ])
  end

  it "leaves other categories' order alone" do
    get "/produtos/booster-box", params: { ordem: "a-z" }

    expect(names).to eq([ "Caixa A", "Caixa B" ])
  end
end
