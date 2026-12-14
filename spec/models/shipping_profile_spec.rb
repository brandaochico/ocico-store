# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe ShippingProfile do
  def profile(**attributes)
    described_class.new(name: "Booster Box", weight: 1, height: 12, width: 20, depth: 25, **attributes)
  end

  it "needs a name and every measurement, above zero" do
    expect(profile).to be_valid
    expect(profile(name: "")).not_to be_valid
    expect(profile(weight: nil)).not_to be_valid
    expect(profile(depth: 0)).not_to be_valid
  end

  it "doesn't allow two profiles with the same name, whatever the case" do
    profile.save!

    expect(profile(name: "booster box")).not_to be_valid
  end

  describe "#matches?" do
    let(:variant) { build(:variant, weight: 1, height: 12, width: 20, depth: 25) }

    it "is true for a variant with exactly its measurements" do
      expect(profile.matches?(variant)).to be(true)
    end

    it "is false when one differs, or is missing" do
      expect(profile(weight: 1.2).matches?(variant)).to be(false)

      variant.depth = nil
      expect(profile.matches?(variant)).to be(false)
    end
  end
end
