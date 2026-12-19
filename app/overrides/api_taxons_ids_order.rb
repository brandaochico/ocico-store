# frozen_string_literal: true

# The classic admin's category field (select2, taxon_autocomplete.js) shows
# a product's taxons in the order GET /api/taxons?ids=... returns them, and
# that query had no ORDER BY. Taxons asked for by id now come in
# ProductTaxonOrder, so the field reads the same on every load.
module ApiTaxonsIdsOrder
  private

  def paginate(resource)
    resource = ProductTaxonOrder.apply(resource) if action_name == "index" && params[:ids] && !params[:taxonomy_id]
    super
  end

  ::Spree::Api::TaxonsController.prepend self
end
