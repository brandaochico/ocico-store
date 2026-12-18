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

  def open_viewer
    find("[data-product-gallery-target='stage']").click
    expect(page).to have_css("dialog.lightbox[open]")
  end

  it "opens the photo shown, over a page that can't scroll" do
    visit product_path(product)
    find("[data-product-gallery-target='thumbnail'][data-alt='Verso']").click

    open_viewer

    expect(shown_alt).to eq("Verso")
    expect(page).to have_css("html.overflow-hidden")
  end

  it "goes through the photos, hiding each arrow at its end, and leaves the gallery on the last one seen" do
    visit product_path(product)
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
    visit product_path(product)
    open_viewer

    find(".lightbox__image").click
    expect(page).to have_css("dialog.lightbox.lightbox--zoomed")

    find(".lightbox__image").click
    expect(page).to have_no_css("dialog.lightbox.lightbox--zoomed")
  end

  it "zooms in and out with the mouse wheel" do
    visit product_path(product)
    open_viewer

    page.driver.browser.action.scroll_by(0, -300).perform
    expect(page).to have_css("dialog.lightbox.lightbox--zoomed")
    expect(page.evaluate_script("document.querySelector('html').scrollTop")).to eq(0)

    page.driver.browser.action.scroll_by(0, 600).perform
    expect(page).to have_no_css("dialog.lightbox.lightbox--zoomed")
  end

  it "closes on a click outside the photo, and on Esc" do
    visit product_path(product)
    open_viewer

    page.driver.browser.action.move_to_location(5, 300).click.perform
    expect(page).to have_no_css("dialog.lightbox[open]")

    open_viewer
    viewer.send_keys(:escape)
    expect(page).to have_no_css("dialog.lightbox[open]")
  end
end
