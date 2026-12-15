# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# Fragment caches around product cards carry the card's own digest
# (ProductCardComponent.cache_version): Rails doesn't digest ViewComponent
# templates, and a changed card once kept being served from cache.
RSpec.describe ProductCardComponent do
  after { described_class.instance_variable_set(:@cache_version, nil) }

  def version_with_template(content)
    described_class.instance_variable_set(:@cache_version, nil)
    template = Rails.root.join("app/components/product_card_component.html.erb").to_s
    allow(File).to receive(:read).and_call_original
    allow(File).to receive(:read).with(template).and_return(content)
    described_class.cache_version
  end

  it "changes its cache version when its template changes" do
    expect(version_with_template("<li>old</li>")).not_to eq(version_with_template("<li>new</li>"))
  end

  it "is part of the products grid's and the home rows' cache keys" do
    %w[app/views/products/_products_grid.html.erb app/views/home/_collection.erb].each do |view|
      expect(Rails.root.join(view).read).to include("ProductCardComponent.cache_version"), view
    end
  end
end
