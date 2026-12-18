# frozen_string_literal: true

class ProductCardComponent < ViewComponent::Base
  def initialize(
    product,
    locale: I18n.locale,
    price: product.master.default_price,
    additional_classes: "",
    home_collection: false
  )
    @product = product
    @locale = locale
    @price = price
    @additional_classes = additional_classes
    @home_collection = home_collection
  end

  attr_reader :product, :locale, :price, :additional_classes

  # Part of the key of every fragment cache wrapped around product cards
  # (products grid, home rows). Rails digests the views a template renders
  # with `render "partial"`, not ViewComponent templates, so without this a
  # changed card kept being served from cache — on 2026-12-15 the old markup
  # outlived the CSS classes it relied on, and every listing card showed up
  # empty in production until the cache was cleared by hand.
  def self.cache_version
    @cache_version ||= Digest::SHA256.hexdigest(
      [ __FILE__, __FILE__.sub(/\.rb\z/, ".html.erb"), ImageComponent.instance_method(:call).source_location.first ]
        .map { File.read(it) }.join
    ).first(12)
  end

  def main_image
    product.gallery.images.first
  end

  def display_price
    @display_price ||= price&.money
  end

  # The card's price is its master's, so is the struck-through one
  # (app/overrides/variant_original_price.rb): nil when not on sale.
  def original_price
    amount = product.master.original_price
    Spree::Money.new(amount, currency: price.currency) if display_price && amount && amount > price.amount
  end
end
