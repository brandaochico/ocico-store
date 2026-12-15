# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# A photo (JPEG) fills its square frame; a cut-out (PNG) sits whole in it
# (app/overrides/image_frame_fit.rb).
RSpec.describe "Product images in their frames", type: :request do
  let!(:store) { create(:store) }
  let(:photo_path) do
    Rails.root.join("tmp/spec-fit-photo-#{Process.pid}.jpg").tap { Vips::Image.black(300, 300, bands: 3).new_from_image([ 200, 200, 200 ]).cast(:uchar).write_to_file(it.to_s) }
  end
  let(:cutout_path) do
    Rails.root.join("tmp/spec-fit-cutout-#{Process.pid}.png").tap { Vips::Image.black(200, 300, bands: 4).write_to_file(it.to_s) }
  end

  after { FileUtils.rm_f([ photo_path, cutout_path ]) }

  def product_with(*images)
    create(:product).tap do |product|
      images.each do |path, type|
        Spree::Image.create!(viewable: product.master, attachment: Rack::Test::UploadedFile.new(path, type))
      end
    end
  end

  def html = Nokogiri::HTML(response.body)

  it "fills the listing card's square with a photo" do
    product = product_with([ photo_path, "image/jpeg" ])

    get products_path

    image = html.at_css("#product_#{product.id} .product-card_image img")
    expect(image["class"]).to include("object-cover")
    expect(image["class"]).not_to include("object-contain")
  end

  it "shows a cut-out whole in the listing card, with room around it" do
    product = product_with([ cutout_path, "image/png" ])

    get products_path

    image = html.at_css("#product_#{product.id} .product-card_image img")
    expect(image["class"]).to include("object-contain", "p-6")
  end

  it "fits each gallery image by its kind, and tells the thumbnails which" do
    product = product_with([ photo_path, "image/jpeg" ], [ cutout_path, "image/png" ])

    get product_path(product)

    expect(html.at_css("[data-product-gallery-target='main']")["class"]).to include("object-cover")
    fits = html.css("[data-product-gallery-target='thumbnail']").map { it["data-fit"] }
    expect(fits).to eq([ "object-cover", "object-contain" ])
  end
end
