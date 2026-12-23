# frozen_string_literal: true

class ProductsController < StoreController
  before_action :load_product, only: :show
  before_action :load_taxon, only: :index

  helper "spree/products", "spree/taxons", "taxon_filters"

  respond_to :html

  rescue_from Spree::Config.searcher_class::InvalidOptions do |error|
    raise ActionController::BadRequest.new, error.message
  end

  # Browsing, this is the *products* page — sealed items only; singles have
  # their own listing ("Cartas Avulsas"), just as sealed items never show up
  # there. A search (keywords, e.g. from the header's "Ver todos os resultados")
  # covers everything: someone searching "Charizard" means the card.
  #
  # Alphabetical unless the "Ordenar" dropdown picks another order — the
  # owner's rule (2026-11-20); see ProductSort.
  def index
    @searcher = build_searcher(params.merge(include_images: true))
    @sealed_only = params[:keywords].blank?
    products = @searcher.retrieve_products
    singles_ids = SinglesCatalog.product_ids if @sealed_only
    products = products.where.not(id: singles_ids) if singles_ids
    products = PriceRange.apply(products, **PriceRange.from(params))
    @products = ProductSort.apply(products, ProductSort.slug(params[ProductSort::PARAM]) || "a-z")
  end

  def show
    @variants = @product.
      variants_including_master.
      display_includes.
      with_prices(current_pricing_options).
      includes([ :option_values, :images ])

    @product_properties = @product.product_properties.includes(:property)
    @taxon = Spree::Taxon.find(params[:taxon_id]) if params[:taxon_id]
    @similar_products = SimilarProducts.for(@product)
  end

  private

  def accurate_title
    if @product
      @product.meta_title.blank? ? @product.name : @product.meta_title
    else
      super
    end
  end

  def load_product
    # Signed in to the admin (its preview links come here) or to the store
    # with an admin's account: two separate sign-ins (AdminAuthentication).
    if [ current_spree_admin, spree_current_user ].any? { |user| user.try(:has_spree_role?, "admin") }
      @products = Spree::Product.with_discarded
    else
      @products = Spree::Product.available
    end
    @product = @products.friendly.find(params[:id])

    # Any address that finds the product but isn't its own — an old slug or
    # id, the old English /products/<slug>, a type it isn't filed under, a
    # card under /produtos or a sealed product under /cartas — answers with a
    # 301 to its own (ProductPaths), query string kept.
    canonical = product_path(@product)
    return if request.path == canonical

    canonical += "?#{request.query_string}" if request.query_string.present?
    redirect_to canonical, status: :moved_permanently
  end

  def load_taxon
    @taxon = Spree::Taxon.find(params[:taxon]) if params[:taxon].present?
  end
end
