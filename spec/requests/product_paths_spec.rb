# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# Products in Portuguese (ProductPaths): /produtos, a product under its type,
# the singles at /cartas, and the old English addresses redirecting.
RSpec.describe "Product URLs", type: :request do
  let!(:store) { create(:store) }
  let(:types) { create(:taxonomy, name: "Tipo") }
  let!(:singles) { create(:taxon, name: MainNavigationHelper::SINGLES_TAXON_NAME, taxonomy: types, parent: types.root) }
  let!(:boxes) { create(:taxon, name: "Booster Box", taxonomy: types, parent: types.root) }
  let!(:box) { create(:product, name: "Obsidian Flames Booster Box", slug: "obsidian-flames-bb", taxons: [ boxes ]) }
  let!(:card) { create(:product, name: "Charizard ex", slug: "charizard-ex", taxons: [ singles ]) }

  def get_and_expect_redirect(from, to)
    get from
    expect(response).to have_http_status(:moved_permanently)
    expect(URI(response.location).request_uri).to eq(to)
  end

  it "builds each product's address from its type" do
    expect(product_path(box)).to eq("/produtos/booster-box/obsidian-flames-bb")
    expect(product_path(card)).to eq("/cartas/charizard-ex")
    expect(product_path(create(:product, slug: "sem-tipo"))).to eq("/produtos/outros/sem-tipo")
  end

  it "serves the listings and the product pages there" do
    { "/produtos" => "products#index", "/produtos/booster-box" => "taxons#show", "/cartas" => "taxons#show",
      "/produtos/booster-box/obsidian-flames-bb" => "products#show", "/cartas/charizard-ex" => "products#show" }.each do |path, action|
      get path

      expect(response).to have_http_status(:ok), path
      expect("#{controller.controller_name}##{controller.action_name}").to eq(action)
    end
    get "/cartas"
    expect(assigns(:taxon)).to eq(singles)
  end

  it "links the header and the cards to the new addresses" do
    get "/produtos"

    expect(response.body).to include(%(href="/cartas"), %(href="/produtos/booster-box"), %(href="/produtos/booster-box/obsidian-flames-bb"))
    expect(response.body).not_to match(%r{href="/(products|tipo)[/"]})
  end

  it "sends the old English and /tipo addresses to the new ones, query kept" do
    get_and_expect_redirect "/products?keywords=box", "/produtos?keywords=box"
    get_and_expect_redirect "/products/obsidian-flames-bb", "/produtos/booster-box/obsidian-flames-bb"
    get_and_expect_redirect "/products/charizard-ex?variant_id=1", "/cartas/charizard-ex?variant_id=1"
    get_and_expect_redirect "/tipo/booster-box", "/produtos/booster-box"
    get_and_expect_redirect "/tipo/cartas-avulsas", "/cartas"
    get_and_expect_redirect "/produtos/cartas-avulsas", "/cartas"
  end

  it "sends a product under the wrong type, or a card under /produtos, to its own address" do
    get_and_expect_redirect "/produtos/etb/obsidian-flames-bb", "/produtos/booster-box/obsidian-flames-bb"
    get_and_expect_redirect "/produtos/booster-box/charizard-ex", "/cartas/charizard-ex"
    get_and_expect_redirect "/cartas/obsidian-flames-bb", "/produtos/booster-box/obsidian-flames-bb"
  end

  it "points both admins' store links at the new address" do
    expect(SolidusAdmin::Config.storefront_product_path(card)).to eq("/cartas/charizard-ex")
    expect(Spree::Backend::Config.frontend_product_path.call(nil, box)).to eq("/produtos/booster-box/obsidian-flames-bb")
  end
end
