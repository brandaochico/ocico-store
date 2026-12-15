# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# app/views/kaminari: the product listing's page links, in Portuguese.
RSpec.describe "Product listing pagination", type: :request do
  let!(:store) { create(:store) }

  before { create_list(:product, 3) }

  it "numbers the pages, marks the current one and links to the next in pt-BR" do
    get products_path, params: { per_page: 1 }

    nav = response.body[%r{<nav class="pagination".*?</nav>}m]
    expect(nav).to include('aria-label="Paginação"')
    expect(nav).to match(%r{<span class="pagination__page pagination__page--current" aria-current="page">1</span>})
    expect(nav).to include(">Próxima</a>")
    expect(nav).not_to include("Anterior", "Next", "Last")
  end

  it "links back from a later page" do
    get products_path, params: { per_page: 1, page: 3 }

    nav = response.body[%r{<nav class="pagination".*?</nav>}m]
    expect(nav).to include(">Anterior</a>")
    expect(nav).not_to include("Próxima")
  end
end
