# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# The admin's stock page saves through the API, which answers with the
# variant's images — every size's URL. On 2026-12-10 that 500'd in production
# for a product whose image sizes had not been generated yet (IOError, closed
# stream): see app/overrides/permanent_image_urls.rb.
RSpec.describe "Changing a product's stock in the admin", type: :request do
  let!(:store) { create(:store) }
  let(:admin) { create(:admin_user, spree_api_key: "admin-key") }
  let(:product) { create(:product) }
  let(:stock_item) { product.master.stock_items.first }
  let(:png_path) do
    Rails.root.join("tmp/spec-stock-#{Process.pid}.png").tap { Vips::Image.black(400, 600, bands: 4).write_to_file(it.to_s) }
  end

  before do
    Spree::Image.create!(viewable: product.master, attachment: Rack::Test::UploadedFile.new(png_path, "image/png"))
  end

  after { FileUtils.rm_f(png_path) }

  def update_stock(count)
    put "/api/stock_locations/#{stock_item.stock_location_id}/stock_items/#{stock_item.id}",
        params: { stock_item: { count_on_hand: count, backorderable: false, force: true } }.to_json,
        headers: { "Content-Type" => "application/json", "Authorization" => "Bearer #{admin.spree_api_key}" }
  end

  it "saves a product whose image sizes were never generated" do
    update_stock(7)

    expect(response).to have_http_status(:ok)
    expect(stock_item.reload.count_on_hand).to eq(7)
  end

  it "answers with image links that serve the image" do
    update_stock(3)

    url = response.parsed_body.dig("variant", "images", 0, "zoom_url")
    get url
    follow_redirect! while response.redirect?

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("image/png")
  end
end
