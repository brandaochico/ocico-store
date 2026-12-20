# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"
require Rails.root.join("spec/support/banners")

# The home page's top banners (home/_top_banners, banner_carousel_controller.js):
# arrows that wrap around, and the band fading to each banner's colour.
RSpec.describe "Home page top banners", type: :system, js: true do
  let!(:store) { create(:store) }

  before do
    page.driver.browser.manage.window.resize_to(1440, 900)
    Banners.create(name: "Primeiro", background_color: "#7be38c")
    Banners.create(name: "Segundo", background_color: "#3fb0e8")
  end

  def band = find("section[aria-roledescription=carousel]", match: :first)
  def shown = band.all("[role=group]:not([aria-hidden])", visible: :all).map { it.find("img", visible: :all)["alt"] }
  def color = band.evaluate_script("getComputedStyle(this).backgroundColor")
  def arrow(direction) = band.find("button[aria-label='#{I18n.t("storefront.home.top_banners.#{direction}")}']")

  it "steps through the banners both ways, wrapping around, fading the band to each one's colour" do
    visit root_path
    expect(shown).to eq(%w[Primeiro])
    expect(color).to eq("rgb(123, 227, 140)")

    arrow(:next).click
    expect(shown).to eq(%w[Segundo])
    # The colour changes over half a second: partway there first, then all the way.
    expect(color).not_to eq("rgb(63, 176, 232)")
    expect(page).to have_css("section[aria-roledescription=carousel][style*='rgb(63, 176, 232)']")
    deadline = Time.current + 2
    sleep 0.05 until color == "rgb(63, 176, 232)" || Time.current > deadline
    expect(color).to eq("rgb(63, 176, 232)")

    arrow(:next).click
    expect(shown).to eq(%w[Primeiro])

    arrow(:previous).click
    expect(shown).to eq(%w[Segundo])
  end

  it "is as tall as the product banner further down from md, on any width" do
    product = create(:product, name: "No banner", show_on_banner: true)
    product.master.images.create!(attachment: Rack::Test::UploadedFile.new(Rails.root.join("spec/fixtures/files/banner_mobile.png"), "image/png"))
    pink = "section[aria-label='#{I18n.t("storefront.home.banner.label")}']"

    [ 768, 1000, 1280, 1920 ].each do |width|
      page.driver.browser.manage.window.resize_to(width, 900)
      visit root_path
      expect(page).to have_css(pink)
      heights = [ band, find(pink) ].map { it.evaluate_script("this.getBoundingClientRect().height") }
      expect(heights.first).to be_within(0.5).of(heights.last), "at #{width}px: #{heights.inspect}"
    end
  end
end
