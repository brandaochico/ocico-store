# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# app/overrides/variant_photos.rb
RSpec.describe "Variant photos and tab label" do
  let(:condition) { create(:option_type, name: "condition", presentation: "Condição", position: 1) }
  let(:language) { create(:option_type, name: "language", presentation: "Idioma", position: 2) }
  let(:nm) { create(:option_value, option_type: condition, name: "nm", presentation: "NM — Near Mint") }
  let(:sp) { create(:option_value, option_type: condition, name: "sp", presentation: "SP — Levemente Jogada") }
  let(:jpn) { create(:option_value, option_type: language, name: "jpn", presentation: "Japonês") }
  let(:product) { create(:product, option_types: [ condition, language ]) }
  let!(:first) { create(:variant, product:, option_values: [ nm ]) }
  let!(:second) { create(:variant, product:, option_values: [ jpn, sp ]) }

  let(:png_path) do
    Rails.root.join("tmp/spec-variant-photos-#{Process.pid}.png").tap { Vips::Image.black(40, 60, bands: 4).write_to_file(it.to_s) }
  end

  after { FileUtils.rm_f(png_path) }

  def upload = Rack::Test::UploadedFile.new(png_path, "image/png")

  describe "#tab_label" do
    it "is the option codes, uppercased, in option type order, joined by a slash" do
      expect(first.tab_label).to eq("NM")
      expect(second.reload.tab_label).to eq("SP / JPN")
    end

    it "says just Stamp for a stamp, whichever it is" do
      stamp = create(:option_type, name: "stamp", presentation: "Stamp", position: 3)
      league = create(:option_value, option_type: stamp, name: "league", presentation: "League")
      product.option_types << stamp
      stamped = create(:variant, product:, option_values: [ league, nm ])

      expect(stamped.tab_label).to eq("NM / Stamp")
    end
  end

  describe "#storefront_photos" do
    let!(:product_photo) { Spree::Image.create!(viewable: product.master, attachment: upload) }

    it "gives the product's photos to the first variant, before its own" do
      own = Spree::Image.create!(viewable: first, attachment: upload)

      expect(first.reload.storefront_photos).to eq([ product_photo, own ])
    end

    it "gives every other variant only its own" do
      expect(second.storefront_photos).to be_empty

      own = Spree::Image.create!(viewable: second, attachment: upload)
      expect(second.reload.storefront_photos).to eq([ own ])
    end
  end

  describe "uploading and removing from the variant form" do
    it "adds every uploaded file as a photo of the variant, ignoring blanks" do
      second.update!(new_images: [ "", upload, upload ])

      expect(second.reload.images.size).to eq(2)
    end

    it "rejects a file that isn't an image without saving anything" do
      text = Rack::Test::UploadedFile.new(StringIO.new("not an image"), "text/plain", original_filename: "notes.txt")

      expect(second.update(new_images: [ text ], sku: "CHANGED")).to be(false)
      expect(second.reload.sku).not_to eq("CHANGED")
      expect(second.images).to be_empty
    end

    it "removes only the ticked photos, and only the variant's own" do
      keep = Spree::Image.create!(viewable: second, attachment: upload)
      drop = Spree::Image.create!(viewable: second, attachment: upload)
      someone_elses = Spree::Image.create!(viewable: first, attachment: upload)

      second.update!(remove_image_ids: [ "", drop.id.to_s, someone_elses.id.to_s ])

      expect(second.reload.images).to eq([ keep ])
      expect(Spree::Image.exists?(someone_elses.id)).to be(true)
    end
  end
end
