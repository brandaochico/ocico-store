# frozen_string_literal: true

class ProductCardComponent < ViewComponent::Base
  def initialize(
    product,
    locale: I18n.locale,
    pricing_options: Spree::Config.default_pricing_options,
    additional_classes: "",
    home_collection: false
  )
    @product = product
    @locale = locale
    @pricing_options = pricing_options
    @additional_classes = additional_classes
    @home_collection = home_collection
  end

  attr_reader :product, :locale, :pricing_options, :additional_classes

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

  # The price of the variant the product page opens on (Spree::Product#card_variant,
  # app/overrides/product_card_variant.rb), not the master's.
  def display_price
    @display_price ||= product.card_price(pricing_options)
  end

  # That variant's original price, struck through above it when it's on sale;
  # nil when it isn't.
  def original_price
    product.card_original_price(pricing_options) if display_price
  end
end
