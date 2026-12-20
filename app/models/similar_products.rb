# frozen_string_literal: true

# "Você também pode gostar" on the product page (owner's rules, 2026-12-19):
# up to LIMIT products of the same kind as the one shown — singles for a
# single, sealed products for a sealed one — that are on sale and in stock.
# The rules only order them: when few match, the row is filled with other
# products of that kind.
#
#   sealed   same collection first, then the same product type (Booster Box,
#            ETB...), then the same country of origin
#   singles  a Pokémon in common first ("Pokémon na carta", ContainedPokemon),
#            then the same collection, then the same country of origin
#
# "Same" is any taxon in common, for products filed under several. Ties go to
# the most recently registered product.
#
# Each rule is a 0/1 expression ordered DESC; a product's taxons are looked up
# once, in Ruby, so the query only compares ids.
module SimilarProducts
  LIMIT = 6
  TYPE_TAXONOMY_NAME = "Tipo"

  module_function

  def for(product, limit: LIMIT)
    singles_taxon = SinglesCatalog.taxon
    single = singles_taxon.present? && SinglesCatalog.single?(product)
    rules = single ? single_rules(product) : sealed_rules(product, singles_taxon)

    candidates(product, singles_taxon, single)
      .reorder(*rules.compact.map { |rule| Arel.sql("#{rule} DESC") }, created_at: :desc, id: :desc)
      .limit(limit)
      .to_a
  end

  # The other products of the same kind, on sale, with stock.
  def candidates(product, singles_taxon, single)
    scope = Spree::Product.display_includes.available.where.not(id: product.id).where(in_stock)
    singles_ids = SinglesCatalog.product_ids(singles_taxon)
    return scope unless singles_ids

    single ? scope.where(id: singles_ids) : scope.where.not(id: singles_ids)
  end

  def sealed_rules(product, singles_taxon)
    types = taxon_ids(product, TYPE_TAXONOMY_NAME) - [ singles_taxon&.id ]
    [
      shares_taxon(taxon_ids(product, Collections::TAXONOMY_NAME)),
      shares_taxon(types),
      shares_taxon(taxon_ids(product, LanguageOrigins::TAXONOMY_NAME))
    ]
  end

  def single_rules(product)
    [
      shares_pokemon(product.contained_pokemon_names),
      shares_taxon(taxon_ids(product, Collections::TAXONOMY_NAME)),
      shares_taxon(taxon_ids(product, LanguageOrigins::TAXONOMY_NAME))
    ]
  end

  # The product's taxons in a taxonomy, the taxonomy's root left out (filed
  # under the root alone, a product is in no collection, type or country).
  def taxon_ids(product, taxonomy_name)
    product.taxons.joins(:taxonomy)
      .where(spree_taxonomies: { name: taxonomy_name })
      .where.not(parent_id: nil)
      .pluck(:id)
  end

  # 1 for a product filed under any of the taxons; nil (no rule) for none.
  def shares_taxon(ids)
    return if ids.empty?

    Spree::Product.sanitize_sql_array([ <<~SQL.squish, ids ])
      (CASE WHEN EXISTS (SELECT 1 FROM spree_products_taxons shared
        WHERE shared.product_id = spree_products.id AND shared.taxon_id IN (?))
       THEN 1 ELSE 0 END)
    SQL
  end

  # 1 for a product naming any of the Pokémon, as stored (ContainedPokemon:
  # normalized, joined by ", ").
  def shares_pokemon(names)
    return if names.empty?

    Spree::Product.sanitize_sql_array([ <<~SQL.squish, ContainedPokemon::SEPARATOR, names ])
      (CASE WHEN string_to_array(spree_products.contained_pokemon, ?) && ARRAY[?]::text[]
       THEN 1 ELSE 0 END)
    SQL
  end

  # Some variant it sells has units on hand, or doesn't track stock at all.
  # The store's stock is backorderable (QuantityStepperHelper), so Solidus's
  # own "can supply" would let everything through.
  def in_stock
    <<~SQL.squish
      EXISTS (SELECT 1 FROM spree_variants stocked
        WHERE stocked.product_id = spree_products.id AND stocked.deleted_at IS NULL
          AND (NOT stocked.track_inventory OR EXISTS (
            SELECT 1 FROM spree_stock_items stock
            INNER JOIN spree_stock_locations location ON location.id = stock.stock_location_id
            WHERE stock.variant_id = stocked.id AND stock.deleted_at IS NULL
              AND location.active AND stock.count_on_hand > 0)))
    SQL
  end
end
