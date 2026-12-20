# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("spec/support/banners")

RSpec.describe Banner do
  it "needs a name, a hex background colour and both images" do
    banner = described_class.new(name: " ", background_color: "rosa")

    expect(banner).not_to be_valid
    expect(banner.errors.attribute_names).to include(:name, :background_color, :desktop_image, :mobile_image)
  end

  it "keeps the colour lowercase" do
    expect(Banners.create(background_color: " #FB7A98 ").background_color).to eq("#fb7a98")
  end

  it "takes only PNG or WebP art" do
    banner = described_class.new(name: "Banner", desktop_image: Banners.image, mobile_image: Banners.image("banner_mobile.png"))
    banner.mobile_image.attach(io: StringIO.new("GIF89a"), filename: "art.gif", content_type: "image/gif")

    expect(banner).not_to be_valid
    expect(banner.errors.details[:mobile_image]).to include(error: :invalid_image_type)
  end

  it "goes after the last one when added" do
    first = Banners.create
    second = Banners.create

    expect([ first.position, second.position ]).to eq([ 1, 2 ])
  end

  it "shows only the active ones, in order" do
    later = Banners.create(name: "Depois")
    Banners.create(name: "Inativo", active: false)
    sooner = Banners.create(name: "Antes")
    described_class.reposition!(sooner.id => "1")

    expect(described_class.shown).to eq([ sooner, later ])
  end

  describe ".reposition!" do
    let!(:a) { Banners.create(name: "A") }
    let!(:b) { Banners.create(name: "B") }
    let!(:c) { Banners.create(name: "C") }

    def order = described_class.ordered.map(&:name)

    it "puts a banner typed into another's place ahead of it" do
      described_class.reposition!(a.id => "1", b.id => "2", c.id => "1")

      expect(order).to eq(%w[C A B])
      expect(described_class.ordered.map(&:position)).to eq([ 1, 2, 3 ])
    end

    it "sorts by the numbers typed, gaps and all" do
      described_class.reposition!(a.id => "30", b.id => "10", c.id => "20")

      expect(order).to eq(%w[B C A])
      expect(described_class.ordered.map(&:position)).to eq([ 1, 2, 3 ])
    end

    it "keeps a blank or missing number where it was" do
      described_class.reposition!(a.id => "", c.id => "2")

      expect(order).to eq(%w[A C B])
    end
  end

  it "serves the art as WebP, keeping its transparency" do
    variant = Banners.create.display_image(:desktop_image).processed

    expect(variant.image.blob.content_type).to eq("image/webp")
    expect(Vips::Image.new_from_buffer(variant.image.blob.download, "").has_alpha?).to be(true)
  end
end
