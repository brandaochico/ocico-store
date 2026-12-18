# frozen_string_literal: true

# Which products are singles ("Cartas Avulsas", in the Tipo taxonomy) — the
# split between the singles listing and everything else (sealed products).
# Used by the home page blocks and the all-products page.
module SinglesCatalog
  module_function

  def taxon
    Spree::Taxon.joins(:taxonomy)
      .find_by(name: MainNavigationHelper::SINGLES_TAXON_NAME, spree_taxonomies: { name: "Tipo" })
  end

  # Whether the taxon is the singles one — its own page is /cartas, and its
  # products' pages /cartas/<slug> (TaxonsHelper, ProductPaths). By name, like
  # #taxon; the Tipo taxonomy is flat, so no descendants to look for.
  def singles_taxon?(taxon)
    taxon.name == MainNavigationHelper::SINGLES_TAXON_NAME && taxon.taxonomy.name == "Tipo"
  end

  # Whether the product is a single card: filed under the singles taxon.
  def single?(product)
    product.taxons.any? { |taxon| singles_taxon?(taxon) }
  end

  # Ids of the products filed under the singles taxon (or its children), as a
  # subquery; nil when the taxon doesn't exist.
  def product_ids(singles_taxon = taxon)
    return unless singles_taxon

    Spree::Classification.where(taxon_id: singles_taxon.self_and_descendants.select(:id)).select(:product_id)
  end
end
