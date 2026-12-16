# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# The variant tabs' names list the options in the order of the admin's Option
# Types screen (app/overrides/variant_photos.rb, Spree::Variant#tab_label),
# including after the rows there are reordered — the product page is cached.
RSpec.describe "Variant tab order", type: :request, caching: true do
  let!(:store) { create(:store) }
  let!(:condition) { create(:option_type, name: "condition", presentation: "Condição") }
  let!(:language) { create(:option_type, name: "language", presentation: "Idioma") }
  let!(:holo) { create(:option_type, name: "holo", presentation: "Holo") }
  let(:nm) { create(:option_value, option_type: condition, name: "nm", presentation: "NM — Near Mint") }
  let(:eng) { create(:option_value, option_type: language, name: "eng", presentation: "Inglês") }
  let(:rf) { create(:option_value, option_type: holo, name: "rf", presentation: "RF — Reverse Foil") }
  let(:sp) { create(:option_value, option_type: condition, name: "sp", presentation: "SP — Levemente Jogada") }
  let(:product) { create(:product, option_types: [ holo, language, condition ]) }

  around do |example|
    original = ActionController::Base.cache_store
    ActionController::Base.cache_store = ActiveSupport::Cache::MemoryStore.new
    example.run
  ensure
    ActionController::Base.cache_store = original
  end

  before do
    # Given out of order on purpose: the admin's order wins, not this one.
    create(:variant, product:, option_values: [ rf, eng, nm ])
    create(:variant, product:, option_values: [ sp ])
  end

  def tab_names
    get product_path(product)
    Nokogiri::HTML(response.body).css("[role=tab]").map { |tab| tab.text.strip }
  end

  it "follows the Option Types screen's order, and its reordering" do
    expect(tab_names).to eq([ "NM / ENG / RF", "SP" ])

    holo.insert_at(1) # what dragging the row to the top in the admin does

    expect(tab_names).to eq([ "RF / NM / ENG", "SP" ])
  end
end
