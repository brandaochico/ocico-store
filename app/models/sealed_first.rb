# frozen_string_literal: true

# A country's page (/pais/<pais>) lists its sealed products before any single
# card (owner's call, 2026-12-19). The split goes first in the order and
# whatever order the page had — the taxon's own, or the one picked in
# "Ordenar" (ProductSort) — still applies within each group.
#
# Same constraints as ProductSort (see the top of that file): the expression
# is also selected, since the query is SELECT DISTINCT, and carries no
# ASC/DESC, since the ids-only subquery a category's page runs strips them.
# Sealed is 0 and singles 1, so the default ascending order is the one wanted.
module SealedFirst
  module_function

  # Whether the taxon's page lists sealed products first.
  def applies_to?(taxon)
    taxon.taxonomy.name == LanguageOrigins::TAXONOMY_NAME
  end

  def apply(products)
    singles = SinglesCatalog.taxon or return products
    term = Arel.sql(Spree::Product.sanitize_sql_array([ <<~SQL.squish, singles.self_and_descendants.pluck(:id) ]))
      (CASE WHEN EXISTS (SELECT 1 FROM spree_products_taxons singles_filing
        WHERE singles_filing.product_id = spree_products.id AND singles_filing.taxon_id IN (?))
       THEN 1 ELSE 0 END)
    SQL

    products = products.select(Spree::Product.arel_table[Arel.star]) if products.select_values.empty?
    products
      .select(Arel.sql("#{term} AS sealed_first"))
      .reorder(term, *products.order_values)
  end
end
