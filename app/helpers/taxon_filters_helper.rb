# frozen_string_literal: true

require "spree/core/product_filters"

module TaxonFiltersHelper
  # The filter box, in order: the three navigation dimensions first (see
  # app/overrides/taxonomy_product_filters.rb), then condition, which cuts
  # across them. Solidus's own brand_filter is left out — it reads a "brand"
  # property this catalog doesn't use, so it always rendered an empty group.
  # The price filter (app/overrides/price_product_filter.rb) is out of the box
  # too: it's to have a place of its own on the page, outside it.
  SIDEBAR_FILTERS = %i[
    origin_filter
    product_type_filter
    collection_filter
    condition_filter
  ].freeze

  # Filters that offer only what the page lists (#listed_options): picking any
  # other option would empty the page.
  LISTED_ONLY_FILTERS = %i[collection_filter artist_filter].freeze

  # Filters that keep the order they read their options in instead of going
  # alphabetical: conditions run best to worst (M, NM, SP, MP, HP, D), in the
  # order of the option type's values in the admin.
  OWN_ORDER_FILTERS = %i[condition_filter].freeze

  # sealed_only: the all-products page while browsing, which lists no singles
  # (ProductsController#index) — so no "Cartas Avulsas" type to pick and no
  # condition filter, which only singles have.
  #
  # Each filter's options are alphabetical (#alphabetical), whatever order
  # the filter reads them in — except OWN_ORDER_FILTERS.
  def applicable_filters_for(taxon, sealed_only: false)
    filter_names = SIDEBAR_FILTERS
    filter_names -= %i[condition_filter] if sealed_only
    # A collection's page already is that collection, a product type's page
    # (Cartas Avulsas included) that type, and a country's page that country.
    filter_names -= %i[collection_filter] if collection?(taxon)
    filter_names -= %i[product_type_filter] if product_type?(taxon)
    filter_names -= %i[origin_filter] if origin?(taxon)
    filter_names += %i[artist_filter] if artist_filter_for?(taxon)

    filter_names.filter_map do |filter_name|
      next unless Spree::Core::ProductFilters.respond_to?(filter_name)

      filter = Spree::Core::ProductFilters.send(filter_name)
      filter = without_singles(filter) if sealed_only && filter_name == :product_type_filter
      if LISTED_ONLY_FILTERS.include?(filter_name)
        filter = only_labels(filter, listed_options(filter_name, taxon, sealed_only:))
      end
      filter = alphabetical(filter) unless OWN_ORDER_FILTERS.include?(filter_name)
      # A taxonomy that hasn't been seeded, or a page listing none of a
      # filter's options, yields an empty list; rendering the heading over it
      # would just be noise.
      filter if filter[:labels].present?
    end
  end

  private

  # The artist filter (app/overrides/artist_product_filter.rb), always last,
  # only on the singles page and on a collection's page: the listings of
  # cards, where an illustrator means something.
  def artist_filter_for?(taxon)
    return false unless taxon

    singles = SinglesCatalog.taxon
    (singles && taxon.is_or_is_descendant_of?(singles)) || collection?(taxon)
  end

  def collection?(taxon)
    in_taxonomy?(taxon, Collections::TAXONOMY_NAME)
  end

  def product_type?(taxon)
    in_taxonomy?(taxon, "Tipo")
  end

  def origin?(taxon)
    in_taxonomy?(taxon, LanguageOrigins::TAXONOMY_NAME)
  end

  def in_taxonomy?(taxon, taxonomy_name)
    taxon.present? && !taxon.root? && taxon.taxonomy.name == taxonomy_name
  end

  # The option values of a filter that the page's own products carry — the
  # collections they belong to, the artists they're credited to.
  def listed_options(filter_name, taxon, sealed_only:)
    products = listed_products(taxon, sealed_only:)

    case filter_name
    when :collection_filter
      Spree::Taxon.collections.joins(:classifications)
        .where(spree_products_taxons: { product_id: products }).distinct.pluck(:name)
    when :artist_filter
      # ProductProperty orders by position by default, which DISTINCT rejects.
      Artist.property_values(Artist.names).where(product_id: products).reorder(nil).distinct.pluck(:value)
    end
  end

  # The ids of the products the page lists before anything in the box is
  # ticked: what the searcher fetches (Spree::Core::Search::Base — available,
  # in the page's taxon, matching its keywords, priced), less the singles on
  # the all-products page. Ticked filters are left out on purpose, so ticking
  # one doesn't make the others' options vanish.
  def listed_products(taxon, sealed_only:)
    products = Spree::Product.available
    products = products.in_taxon(taxon) if taxon
    products = products.like_any([ :name, :description ], params[:keywords].split) if params[:keywords].present?
    singles_ids = SinglesCatalog.product_ids if sealed_only
    products = products.where.not(id: singles_ids) if singles_ids
    unless Spree::Config.show_products_without_price
      pricing_options = respond_to?(:current_pricing_options) ? current_pricing_options : Spree::Config.default_pricing_options
      products = products.joins(:prices).merge(Spree::Price.where(pricing_options.search_arguments))
    end
    # in_taxon orders by position, which a subquery has no use for.
    products.unscope(:order).select(:id)
  end

  def only_labels(filter, values)
    filter.merge(labels: filter[:labels].select { |_label, value| values.include?(value) })
  end

  # As people read them: case and accents ignored ("Énergie" by "Energy"),
  # the way the product listing collates names (ProductSort::COLLATED_NAME).
  def alphabetical(filter)
    filter.merge(labels: filter[:labels].sort_by { |label, _value| [ I18n.transliterate(label).downcase, label ] })
  end

  def without_singles(filter)
    singles = MainNavigationHelper::SINGLES_TAXON_NAME
    filter.merge(
      conds: filter[:conds].except(singles),
      labels: filter[:labels].reject { |_label, value| value == singles }
    )
  end
end
