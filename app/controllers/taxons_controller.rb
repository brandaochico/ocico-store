# frozen_string_literal: true

class TaxonsController < StoreController
  helper "spree/taxons", "spree/products", "taxon_filters"

  before_action :load_taxon, only: [ :show ]

  respond_to :html

  def show
    @searcher = build_searcher(params.merge(taxon: @taxon.id, include_images: true))
    # Without ?ordem=, the order products were filed under the taxon in.
    products = PriceRange.apply(@searcher.retrieve_products, **PriceRange.from(params))
    @products = ProductSort.apply(products, params[ProductSort::PARAM])
    @products = SealedFirst.apply(@products) if SealedFirst.applies_to?(@taxon)
  end

  private

  # Any address that finds a taxon but isn't its current one — an old /t/*
  # link, a permalink from before a rename — answers with a 301 to the
  # current one, filters kept. A taxonomy root's address goes to the page
  # listing that taxonomy (TaxonsHelper#taxon_seo_url).
  def load_taxon
    @taxon = Spree::Taxon.friendly.find(requested_permalink)
    canonical = helpers.taxon_seo_url(@taxon)
    return if request.path == canonical

    canonical += "?#{request.query_string}" if request.query_string.present?
    redirect_to canonical, status: :moved_permanently
  end

  # Under a section the path omits the taxonomy root's segment, which is put
  # back to look the taxon up (TaxonSections.path_for). /cartas is the singles
  # taxon.
  def requested_permalink
    return SinglesCatalog.taxon&.permalink || raise(ActiveRecord::RecordNotFound) if params[:singles]
    return params[:id] unless params[:section]

    taxonomy = Spree::Taxonomy.find_by!(name: TaxonSections.taxonomy_name_for(params[:section]))
    "#{taxonomy.root.permalink}/#{params[:id]}"
  end

  def accurate_title
    if @taxon
      @taxon.seo_title
    else
      super
    end
  end
end
