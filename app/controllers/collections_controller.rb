# frozen_string_literal: true

# The full list of collections, reached from "Ver todas as coleções..." at the
# bottom of the header dropdown, which only shows the seven most recent.
# Everything on it is edited in the admin's Products → Collections.
class CollectionsController < StoreController
  respond_to :html

  def index
    @collections = Spree::Taxon.collections
      .order(Arel.sql("released_on DESC NULLS LAST"), :lft)
      .with_attached_sprite
  end

  private

  def accurate_title
    t("storefront.collections.title")
  end
end
