# frozen_string_literal: true

class ProductCardComponent < ViewComponent::Base
  def initialize(
    product,
    locale: I18n.locale,
    pricing_options: Spree::Config.default_pricing_options,
    additional_classes: "",
    home_collection: false,
    browsable: false
  )
    @product = product
    @locale = locale
    @pricing_options = pricing_options
    @additional_classes = additional_classes
    @home_collection = home_collection
    @browsable = browsable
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

  # A listing's card (products/_products_grid) can be browsed in place
  # (product_card_controller.js): arrows and a swipe go through the product's
  # variants — photos, price and link following — and hovering it lifts it
  # and shows the variant's photos in turn. The "Você também pode gostar" row
  # (home/_collection) keeps a plain card.
  def browsable? = @browsable

  # The variants the card goes through: the product page's tabs, in order, or
  # the master alone (Spree::Product#card_variants).
  def variants
    @variants ||= product.card_variants(pricing_options)
  end

  def several_variants? = variants.size > 1

  # A variant's photos, as its tab on the product page shows them
  # (Spree::Variant#storefront_photos); one with none of its own shows the
  # first variant's, as the page does, then any of the product's.
  def photos(variant)
    @photos ||= {}
    @photos[variant.id] ||=
      own_photos(variant).presence || own_photos(variants.first).presence || product.gallery.images.to_a
  end

  def main_image
    photos(variants.first).first
  end

  # The product page, open on that variant's tab (?variante=, read by
  # variant_tabs_controller.js); the first variant's is the plain address.
  def variant_path(variant)
    variant == variants.first ? product_path(product) : product_path(product, variante: variant.id)
  end

  # What product_card_controller.js swaps in per variant: the link, and the
  # photos (only the first one shown loads with the page; the rest load when
  # they're about to show).
  def variants_data
    variants.map do |variant|
      {
        url: variant_path(variant),
        photos: photos(variant).map { |image| { src: image.url(:product), alt: image.alt.to_s, fit: image_fit(image) } }
      }
    end.to_json
  end

  def image_fit(image)
    image.frame_fit_classes(padding: image_padding_classes)
  end

  # A cut-out keeps the room it always had around it; a photo has none: it
  # fills its square.
  def image_padding_classes
    @home_collection ? "p-3 md:p-6" : "p-6"
  end

  def variant_price(variant)
    variant.price_for_options(pricing_options)&.money
  end

  def variant_original_price(variant)
    variant.original_price_money(pricing_options)
  end

  # The price of the variant the product page opens on (Spree::Product#card_variant,
  # app/overrides/product_card_variant.rb), not the master's.
  def display_price
    @display_price ||= product.card_price(pricing_options)
  end

  private

  def own_photos(variant)
    variant.is_master? ? variant.images.to_a : variant.storefront_photos
  end
end
