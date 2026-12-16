# frozen_string_literal: true

# The artist filter: products whose "artist" property names one of the picked
# artists (Artist). Offered on the singles page and on each collection's page
# only (TaxonFiltersHelper#applicable_filters_for), last in the filter box, and
# what a product page's artist links to. Same additive pattern as
# app/overrides/condition_product_filter.rb.
module ArtistProductFilter
  require "spree/core/product_filters"

  Spree::Product.add_search_scope :artist_any do |*names|
    Spree::Product.where(id: Artist.property_values(names.map(&:to_s)).select(:product_id))
  end

  module ::Spree::Core::ProductFilters
    def self.artist_filter
      names = Artist.names

      {
        name: I18n.t("storefront.filters.artist"),
        scope: :artist_any,
        conds: names.index_with { |name| name },
        # Already alphabetical (ignoring case), so the labels keep that order.
        labels: names.map { |name| [ name, name ] }
      }
    end
  end
end
