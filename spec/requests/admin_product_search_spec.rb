# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# solidus_admin's product listing (app/overrides/solidus_admin_product_search.rb).
RSpec.describe "Searching products in the admin", type: :request do
  let!(:store) { create(:store) }
  let(:condition) { create(:option_type, name: "condition", presentation: "Condição") }
  let(:nm) { create(:option_value, option_type: condition, name: "nm") }
  let(:lp) { create(:option_value, option_type: condition, name: "lp") }
  let!(:glaceon) { create(:product, name: "Glaceon ex (026/131)", option_types: [ condition ]) }

  before do
    create(:variant, product: glaceon, option_values: [ nm ], sku: "GLACEON-NM")
    create(:variant, product: glaceon, option_values: [ lp ], sku: "GLACEON-LP")
    create(:product, name: "Pikachu (39/99)")
    sign_in(create(:admin_user), scope: :spree_admin)
  end

  def listed_names = Nokogiri::HTML(response.body).css("table tbody tr").map { it.text.squish[/Glaceon ex \(026\/131\)|Pikachu \(39\/99\)/] }

  it "lists a product once however many of its variants match the search" do
    get solidus_admin.products_path, params: { q: { name_or_variants_including_master_sku_cont: "glace" } }

    expect(listed_names).to eq([ "Glaceon ex (026/131)" ])
  end

  it "lists it once when filtering by option values too" do
    get solidus_admin.products_path, params: { q: { option_values_id_in: [ nm.id, lp.id ] } }

    expect(listed_names).to eq([ "Glaceon ex (026/131)" ])
  end

  it "still lists everything, by name, without a search" do
    get solidus_admin.products_path

    expect(listed_names).to eq([ "Glaceon ex (026/131)", "Pikachu (39/99)" ])
  end
end
