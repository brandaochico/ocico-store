# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# The product photo viewer (products/_lightbox, lightbox_controller.js).
# Pinching is touch-only and isn't driven here; the desktop zoom is.
RSpec.describe "Product photo viewer", type: :system, js: true do
  let!(:store) { create(:store) }
  let(:product) { create(:product, name: "Charizard ex") }
  let(:png_path) do
    Rails.root.join("tmp/spec-lightbox-#{Process.pid}.png").tap { Vips::Image.black(400, 600).write_to_file(it.to_s) }
  end

  before do
    %w[Frente Verso Detalhe].each do |alt|
      Spree::Image.create!(viewable: product.master, alt:, attachment: Rack::Test::UploadedFile.new(png_path, "image/png"))
    end
  end

  after { FileUtils.rm_f(png_path) }

  def viewer = find("dialog.lightbox")
  def shown_alt = find(".lightbox__image")["alt"]
  def current_thumbnail = find("[data-product-gallery-target='thumbnail'][aria-current='true']")["data-alt"]

  # The viewer's buttons are icons, named by aria-label, which Capybara's
  # button finder doesn't read.
  def previous_arrow = "button[aria-label='Foto anterior']"
  def next_arrow = "button[aria-label='Próxima foto']"

  # The gallery turns on only once its photos have loaded (data-loading).
  def visit_product
    visit product_path(product)
    expect(page).to have_css("[data-controller='product-gallery']:not([data-loading])")
  end

  # Holds every image decode (the gallery's and the viewer's way of waiting
  # for a photo) until release_photos, so the loading state can be looked at.
  HOLD_PHOTOS = <<~JS
    window.heldPhotos = []
    const decode = HTMLImageElement.prototype.decode
    HTMLImageElement.prototype.decode = function () {
      return new Promise((resolve, reject) => window.heldPhotos.push(() => decode.call(this).then(resolve, reject)))
    }
    window.releasePhotos = () => {
      HTMLImageElement.prototype.decode = decode
      window.heldPhotos.splice(0).forEach((release) => release())
    }
  JS

  def hold_photos = page.execute_script(HOLD_PHOTOS)
  def release_photos = page.execute_script("window.releasePhotos()")

  def open_viewer
    find("[data-product-gallery-target='stage']").click
    expect(page).to have_css("dialog.lightbox[open]")
    expect(page).to have_no_css("dialog.lightbox.lightbox--loading")
  end

  it "keeps the gallery hidden and off until its photos load" do
    # Held from before the page's own scripts run. The browser is shared by
    # every spec and would keep injecting it, so it's taken out right after.
    script = page.driver.browser.execute_cdp("Page.addScriptToEvaluateOnNewDocument", source: HOLD_PHOTOS)
    visit product_path(product)
    page.driver.browser.execute_cdp("Page.removeScriptToEvaluateOnNewDocument", identifier: script["identifier"])

    expect(page).to have_css("[data-product-gallery-target='stage']", text: "Carregando fotos...")
    expect(page).to have_css("[data-product-gallery-target='main'].invisible", visible: :all)
    expect(page).to have_css("[data-product-gallery-target='thumbnail'][disabled]", count: 3)
    find("[data-product-gallery-target='stage']").click
    expect(page).to have_no_css("dialog.lightbox[open]")

    release_photos

    expect(page).to have_no_text("Carregando fotos")
    expect(page).to have_css("[data-product-gallery-target='main']:not(.invisible)")
    expect(page).to have_no_css("[data-product-gallery-target='thumbnail'][disabled]")
    open_viewer
  end

  it "opens on the loading screen, with no photo and no paging, until the photos load at full size" do
    visit_product
    hold_photos
    find("[data-product-gallery-target='stage']").click

    expect(page).to have_css("dialog.lightbox.lightbox--loading", text: "Carregando fotos...")
    expect(page).to have_no_css(".lightbox__image", visible: :visible)
    expect(viewer).to have_no_css(next_arrow)
    viewer.send_keys(:right)

    release_photos

    expect(page).to have_no_css("dialog.lightbox.lightbox--loading")
    expect(page).to have_css(".lightbox__image", visible: :visible)
    expect(shown_alt).to eq("Frente")
    expect(viewer).to have_css(next_arrow)
  end

  it "opens the photo shown, over a page that can't scroll" do
    visit_product
    find("[data-product-gallery-target='thumbnail'][data-alt='Verso']").click

    open_viewer

    expect(shown_alt).to eq("Verso")
    expect(page).to have_css("html.overflow-hidden")
  end

  it "goes through the photos, hiding each arrow at its end, and leaves the gallery on the last one seen" do
    visit_product
    open_viewer

    expect(viewer).to have_no_css(previous_arrow)
    find(next_arrow).click
    expect(shown_alt).to eq("Verso")
    expect(viewer).to have_css(previous_arrow)
    find(next_arrow).click
    expect(shown_alt).to eq("Detalhe")
    expect(viewer).to have_no_css(next_arrow)

    viewer.send_keys(:left)
    expect(shown_alt).to eq("Verso")

    find("button[aria-label='Fechar foto']").click
    expect(page).to have_no_css("dialog.lightbox[open]")
    expect(page).to have_no_css("html.overflow-hidden")
    expect(current_thumbnail).to eq("Verso")
  end

  it "zooms in on a click on the photo and back out on another" do
    visit_product
    open_viewer

    find(".lightbox__image").click
    expect(page).to have_css("dialog.lightbox.lightbox--zoomed")

    find(".lightbox__image").click
    expect(page).to have_no_css("dialog.lightbox.lightbox--zoomed")
  end

  it "zooms in and out with the mouse wheel" do
    visit_product
    open_viewer

    page.driver.browser.action.scroll_by(0, -300).perform
    expect(page).to have_css("dialog.lightbox.lightbox--zoomed")
    expect(page.evaluate_script("document.querySelector('html').scrollTop")).to eq(0)

    page.driver.browser.action.scroll_by(0, 600).perform
    expect(page).to have_no_css("dialog.lightbox.lightbox--zoomed")
  end

  it "closes on a click outside the photo, and on Esc" do
    visit_product
    open_viewer

    page.driver.browser.action.move_to_location(5, 300).click.perform
    expect(page).to have_no_css("dialog.lightbox[open]")

    open_viewer
    viewer.send_keys(:escape)
    expect(page).to have_no_css("dialog.lightbox[open]")
  end
end
