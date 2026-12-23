# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe "Terms of service", type: :request do
  let!(:store) { create(:store) }

  it "is its own page, in Portuguese" do
    get "/termos-de-servico"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(I18n.t("storefront.terms.title"))
    expect(response.body).to include("Direito de arrependimento")
  end

  it "describes every condition a card can be sold in" do
    get "/termos-de-servico"

    expect(response.body).to include("M (Mint):", "NM (Near Mint):", "SP (Slightly Played):", "MP (Moderately Played):", "HP (Heavily Played):", "D (Damaged):")
  end

  it "explains the Sacolinha, with the time the store really holds items for" do
    get "/termos-de-servico"

    expect(response.body).to include("6. Sacolinha", "#{Sacolinha::HOLD_PERIOD.in_days.to_i} dias corridos")
  end

  it "is linked from the footer" do
    get "/termos-de-servico"

    expect(response.body).to include(%(href="#{terms_path}"))
  end
end
