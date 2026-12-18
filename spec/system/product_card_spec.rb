# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# A listing's browsable card (ProductCardComponent, product_card_controller.js).
# The swipe is touch-only and isn't driven here.
RSpec.describe "Browsing a product card", type: :system, js: true do
  let!(:store) { create(:store) }
  let(:condition) { create(:option_type, name: "condition", presentation: "Condição") }
  let(:product) { create(:product, name: "Sliggoo", price: 7.5) }
  let!(:near_mint) { variant("nm", price: 7.5, position: 1) }
  let!(:played) { variant("sp", price: 7, position: 2, original_price: 9) }
  let(:png_path) do
    Rails.root.join("tmp/spec-card-#{Process.pid}.png").tap { Vips::Image.black(300, 400).write_to_file(it.to_s) }
  end

  before do
    Spree::StockItem.update_all(count_on_hand: 5)
    %w[Frente Verso].each { |alt| add_photo(product.master, alt) }
    add_photo(played, "SP")
  end

  after { FileUtils.rm_f(png_path) }

  def variant(code, price:, position:, original_price: nil)
    create(:variant, product:, price:, original_price:,
           option_values: [ create(:option_value, option_type: condition, name: code, presentation: code.upcase) ])
      .tap { it.update!(position:) }
  end

  def add_photo(viewable, alt)
    Spree::Image.create!(viewable:, alt:, attachment: Rack::Test::UploadedFile.new(png_path, "image/png"))
  end

  def card = find("#product_#{product.id}")
  def shown_price = card.find("[data-product-card-target=price]:not([hidden])").text.squish
  def link = card.find("a[itemprop=url]", visible: :all)[:href]

  it "shows how many variants there are and goes through them round and round" do
    visit products_path

    expect(card.find(".product-card__count")).to have_text("2")
    expect(shown_price).to include("R$7,50")

    card.find("button[aria-label='Próxima variante']").click
    expect(shown_price).to include("R$9,00", "R$7,00")
    expect(link).to end_with("?variante=#{played.id}")
    expect(card).to have_css("img.product-card__photo[alt='SP']", visible: :all)

    card.find("button[aria-label='Próxima variante']").click
    expect(shown_price).to include("R$7,50")
    expect(link).not_to include("variante")

    card.find("button[aria-label='Variante anterior']").click
    expect(link).to end_with("?variante=#{played.id}")
  end

  it "opens the product page on the variant the card was left on" do
    visit products_path
    card.find("button[aria-label='Próxima variante']").click
    card.find("a.info").click

    expect(page).to have_css("[role=tab][aria-selected=true]", text: "SP")
    expect(find("[data-js=variant-radio][value='#{played.id}']", visible: :hidden)).to be_checked
  end

  it "lifts on hover and shows the variant's photos in turn, with a dot each" do
    visit products_path

    card.hover
    expect(card[:class]).to include("product-card--hovered")
    expect(card).to have_css(".product-card__dot", count: 2)
    expect(card).to have_css(".product-card__dot:first-child.product-card__dot--current")
    expect(card).to have_css(".product-card__dot:last-child.product-card__dot--current", wait: 3)
    expect(card).to have_css("img.product-card__photo[alt='Verso'][style*='opacity: 1']", visible: :all)

    find("footer").hover
    expect(card[:class]).not_to include("product-card--hovered")
    expect(card).to have_no_css(".product-card__dot")
  end

  it "has no count or arrows for a product with one variant" do
    single = create(:product, name: "Booster")
    visit products_path

    expect(find("#product_#{single.id}")).to have_no_css(".product-card__count, .product-card__arrow")
  end
end
