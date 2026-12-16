# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# The product page keeps the description's line breaks as typed in the admin
# (app/views/products/_product_info.html.erb).
RSpec.describe "Product description", type: :request do
  let!(:store) { create(:store) }

  def description_html
    Nokogiri::HTML(response.body).at_css("[itemprop='description']")
  end

  it "keeps a single line break and starts a paragraph after a blank line" do
    product = create(:product, description: "Primeira linha\r\nSegunda linha\r\n\r\nNovo parágrafo")

    get product_path(product)

    paragraphs = description_html.css("p")
    expect(paragraphs.size).to eq(2)
    expect(paragraphs.first.css("br").size).to eq(1)
    expect(paragraphs.first.text).to include("Primeira linha", "Segunda linha")
    expect(paragraphs.last.text).to eq("Novo parágrafo")
  end

  it "doesn't render markup typed into the description" do
    product = create(:product, description: "Texto <script>alert(1)</script>")

    get product_path(product)

    expect(description_html.css("script")).to be_empty
  end

  it "shows nothing when there's no description" do
    product = create(:product, description: "")

    get product_path(product)

    expect(description_html).to be_nil
    expect(response.body).not_to include("descrição")
  end
end
