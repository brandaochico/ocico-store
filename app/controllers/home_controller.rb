# frozen_string_literal: true

# The home page's blocks, each chosen on purpose (it used to be the first
# twelve products in database order, split in fours):
#
#   destaques             products marked "Destaque na home" in the admin
#   Cartas em Destaque    the newest singles ("Cartas Avulsas")
#   catalog call to action  the newest sealed products (anything else)
#   Chegaram Agora        the newest sealed products after those, never singles:
#                         Cartas em Destaque already shows the newest singles
#   top banners           not products: the owner's art (Banner), active ones
#                         in their order, managed under Banners in solidus_admin
#   banner                products marked "Show on banner" in the admin, up to
#                         three, stepped through with arrows
#
# "Newest" is by available_on — when the product went on sale. A product
# shows up once: each block skips what an earlier block already shows, so a
# small catalog doesn't repeat itself down the page (and a block with nothing
# left simply isn't rendered). The banner is the exception: the owner's own
# pick, shown even if a card above has the same product.
class HomeController < StoreController
  helper "spree/products"
  respond_to :html

  FEATURED_LIMIT = 4
  # Cartas em Destaque and Chegaram Agora: a row paged with arrows on
  # desktop, scrolled sideways on phones (home/_collection).
  ROW_LIMIT = 12
  CTA_LIMIT = 3
  BANNER_LIMIT = 3

  def index
    shown = []
    pick = ->(scope, limit) { scope.where.not(id: shown).limit(limit).to_a.tap { |found| shown.concat(found.map(&:id)) } }

    @top_banners = Banner.shown.with_attached_desktop_image.with_attached_mobile_image.to_a
    @featured_products = pick.(available.featured.reorder(updated_at: :desc), FEATURED_LIMIT)
    @singles_taxon = SinglesCatalog.taxon
    singles_ids = SinglesCatalog.product_ids(@singles_taxon)
    @collection_products = singles_ids ? pick.(newest(available.where(id: singles_ids)), ROW_LIMIT) : []
    sealed = singles_ids ? available.where.not(id: singles_ids) : available
    @cta_collection_products = pick.(newest(sealed), CTA_LIMIT)
    @new_arrivals = pick.(newest(sealed), ROW_LIMIT)
    @banner_products = available.on_banner.reorder(updated_at: :desc).limit(BANNER_LIMIT).to_a
  end

  private

  def available
    Spree::Product.display_includes.available
  end

  def newest(scope)
    scope.reorder(available_on: :desc, id: :desc)
  end
end
