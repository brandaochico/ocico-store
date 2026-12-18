# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe PriceTagHelper, type: :helper do
  let(:price) { Spree::Money.new(79.9, currency: "BRL") }

  it "keeps the price's own classes alongside any extra ones, off sale" do
    tag = Nokogiri::HTML.fragment(helper.price_tag(price, price_class: "font-body text-body-lg", class: "price selling")).at_css("span")

    expect(tag["class"].split).to include("font-body", "text-body-lg", "price", "selling")
  end

  it "on sale, strikes the original above the price in the sale look" do
    tag = Nokogiri::HTML.fragment(helper.price_tag(price, original: Spree::Money.new(99.9, currency: "BRL"), class: "price"))

    expect(tag.at_css("s").text).to include("R$99,90")
    expect(tag.at_css("span.text-sale").text).to include("R$79,90")
    expect(tag.at_css("span")["class"].split).to include("price")
  end
end
