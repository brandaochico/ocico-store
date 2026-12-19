# frozen_string_literal: true

# The order a product's taxons are shown in: Origem, Tipo, Coleções, then
# any other taxonomy by its position; within a taxonomy, by place in its tree.
#
# Solidus stores no order for a product's taxons (spree_products_taxons'
# position is the product's place within the taxon, for listings), so
# without this they came back in whatever order Postgres returned them — the
# order picked in the admin was never saved and looked shuffled on reload.
# Applied to the admin's category field (app/overrides/api_taxons_ids_order.rb)
# and the product page's related categories (products/_product_taxons).
module ProductTaxonOrder
  TAXONOMY_NAMES = [ LanguageOrigins::TAXONOMY_NAME, "Tipo", Collections::TAXONOMY_NAME ].freeze

  def self.apply(taxons)
    rank = ActiveRecord::Base.sanitize_sql_array(
      [ "array_position(ARRAY[?]::text[], spree_taxonomies.name) NULLS LAST", TAXONOMY_NAMES ]
    )
    taxons.joins(:taxonomy).reorder(Arel.sql(rank), "spree_taxonomies.position", "spree_taxons.lft")
  end
end
