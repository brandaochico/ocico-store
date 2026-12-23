# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# Photos per variant: uploaded on the classic admin's variant form
# (app/overrides/admin_variant_photos_field.rb), shown as one tab per variant
# on the product page (products/_product_gallery).
RSpec.describe "Variant photos", type: :request do
  let!(:store) { create(:store) }
  let(:condition) { create(:option_type, name: "condition", presentation: "Condição", position: 1) }
  let(:language) { create(:option_type, name: "language", presentation: "Idioma", position: 2) }
  let(:nm) { create(:option_value, option_type: condition, name: "nm", presentation: "NM — Near Mint") }
  let(:sp) { create(:option_value, option_type: condition, name: "sp", presentation: "SP — Levemente Jogada") }
  let(:eng) { create(:option_value, option_type: language, name: "eng", presentation: "Inglês") }
  let(:product) { create(:product, option_types: [ condition, language ]) }
  let!(:first) { create(:variant, product:, option_values: [ nm, eng ]) }
  let!(:second) { create(:variant, product:, option_values: [ sp, eng ]) }

  let(:png_path) do
    Rails.root.join("tmp/spec-variant-photos-#{Process.pid}.png").tap { Vips::Image.black(40, 60, bands: 4).write_to_file(it.to_s) }
  end

  after { FileUtils.rm_f(png_path) }

  def upload = Rack::Test::UploadedFile.new(png_path, "image/png")

  def page = Nokogiri::HTML(response.body)

  describe "in the classic admin" do
    before { sign_in(create(:admin_user), scope: :spree_admin) }

    it "offers the upload on the variant form, as multipart" do
      get spree.edit_admin_product_variant_path(product, second), params: { solidus_admin: false }

      expect(page.at_css("form[enctype='multipart/form-data'] input[type=file][name='variant[new_images][]'][multiple]")).to be_present
      expect(response.body).not_to include("translation missing")
    end

    it "tells the first variant it also gets the product's photos" do
      get spree.edit_admin_product_variant_path(product, first)
      expect(response.body).to include(ERB::Util.html_escape(I18n.t("admin.variant.first_variant_hint")))

      get spree.edit_admin_product_variant_path(product, second)
      expect(response.body).not_to include(ERB::Util.html_escape(I18n.t("admin.variant.first_variant_hint")))
    end

    it "saves uploads and removals" do
      patch spree.admin_product_variant_path(product, second), params: { variant: { new_images: [ "", upload, upload ] } }
      expect(second.reload.images.size).to eq(2)

      patch spree.admin_product_variant_path(product, second), params: { variant: { remove_image_ids: [ second.images.first.id ] } }
      expect(second.reload.images.size).to eq(1)
    end
  end

  describe "on the product page" do
    def tabs = page.css("[role=tab]")

    def panel(variant) = page.at_css("#variant-panel-#{variant.id}")

    it "shows a tab per variant, named by its option codes" do
      get product_path(product)

      expect(tabs.map { it.text.strip }).to eq([ "NM / ENG", "SP / ENG" ])
      expect(tabs.map { it["aria-selected"] }).to eq(%w[true false])
      expect(panel(second)["hidden"]).not_to be_nil
    end

    it "shows the product's photos under the first variant and each variant's own under its tab" do
      Spree::Image.create!(viewable: product.master, alt: "Produto", attachment: upload)
      Spree::Image.create!(viewable: second, alt: "Foto SP", attachment: upload)

      get product_path(product)

      expect(panel(first).at_css("[data-product-gallery-target='main']")["alt"]).to eq("Produto")
      expect(panel(second).at_css("[data-product-gallery-target='main']")["alt"]).to eq("Foto SP")
      expect(page.text).not_to include(I18n.t("storefront.product.gallery.illustrative"))
    end

    it "falls back to the product's photos, marked as illustrative, for a variant without its own" do
      Spree::Image.create!(viewable: product.master, alt: "Produto", attachment: upload)

      get product_path(product)

      expect(panel(second).at_css("[data-product-gallery-target='main']")["alt"]).to eq("Produto")
      expect(panel(second).text).to include(I18n.t("storefront.product.gallery.illustrative"))
      expect(panel(first).text).not_to include(I18n.t("storefront.product.gallery.illustrative"))
    end

    it "shows no tabs for a product with a single variant" do
      second.discard

      get product_path(product)

      expect(tabs).to be_empty
    end
  end
end
