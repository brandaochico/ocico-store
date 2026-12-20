# frozen_string_literal: true

class ProductCardComponent < ViewComponent::Base
  def initialize(
    product,
    locale: I18n.locale,
    pricing_options: Spree::Config.default_pricing_options,
    additional_classes: "",
    layout: :listing,
    browsable: false
  )
    @product = product
    @locale = locale
    @pricing_options = pricing_options
    @additional_classes = additional_classes
    @layout_name = layout
    @layout = LAYOUTS.fetch(layout)
    @browsable = browsable
  end

  attr_reader :product, :locale, :pricing_options, :additional_classes, :layout

  # Where the card sits, which sets its band (name and price) and spacing:
  #
  #   listing  products/_products_grid — the listings; a 2-column grid on
  #            phones and tablets, 4 columns from lg up
  #   row      home/_collection — the home page's rows, "Você também pode
  #            gostar"; a 2-column grid on phones, a sideways-scrolling row
  #            from md up
  #   cta      home/_collections_with_call_to_action — the three cards beside
  #            the catalog's call to action, on a white band like the
  #            featured cards'
  LAYOUTS = {
    # Two columns on a phone too, so there the card is as compact as a home
    # row's: name above price, less room around both.
    listing: {
      image_padding: "p-3 md:p-6",
      band: "dark:text-black flex flex-col items-start px-3 pb-3 pt-2 " \
            "md:flex-row md:justify-between md:items-end md:px-6 md:pb-6 md:pt-4",
      title: "text-body-md md:text-body",
      price: "mt-1 lg:mt-0 text-body-sm md:ml-4 md:text-body-sm lg:text-body md:pb-[2px] xl:pb-[4px]",
      price_align: "items-start md:items-end",
      truncate: true
    },
    row: {
      image_padding: "p-3 md:p-6",
      band: "dark:text-black lg:flex justify-between items-end px-3 pb-3 pt-2 md:px-6 md:pb-6 md:pt-4",
      title: "text-body-md md:text-body",
      price: "mt-1 lg:mt-0 text-body-xs lg:text-body lg:ml-4 lg:pb-[2px]",
      price_align: "items-start lg:items-end",
      truncate: true
    },
    # text-black has no dark: variant on purpose: the band stays white in
    # both themes. A cut-out keeps no room around it here, as before.
    cta: {
      image_padding: nil,
      band: "flex flex-col items-start w-full gap-y-1 bg-white px-3 py-3 text-black md:px-6 md:py-4 " \
            "md:flex-row md:justify-between md:items-center md:gap-y-0 md:gap-x-2",
      title: "w-full text-body-sm md:text-body",
      price: "text-body-sm md:text-body",
      price_align: "items-start md:items-end",
      truncate: false
    }
  }.freeze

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

  # A browsable card (the listings', and the home page's rows and call to
  # action) can be browsed in place (product_card_controller.js): arrows and
  # a swipe go through the product's variants — photos, price and link
  # following — and hovering it lifts it and shows the variant's photos in
  # turn. "Você também pode gostar" keeps a plain card.
  def browsable? = @browsable

  # A home row scrolls sideways, so there a swipe is the row's, not the
  # card's (product_card_controller.js, .product-card--in-row).
  def in_row? = @layout_name == :row

  # "🔥 Última unidade!" over the card's top right edge: the variant shown
  # has one unit left. Never for a single card, almost always one of each
  # (as StockNoticeHelper on the product page).
  def last_unit?(variant)
    return false if single?

    variant.should_track_inventory? && variant.total_on_hand == 1
  end

  def single?
    return @single if defined?(@single)

    @single = SinglesCatalog.single?(product)
  end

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
        lastUnit: last_unit?(variant),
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
    layout[:image_padding]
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
