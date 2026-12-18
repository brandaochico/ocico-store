# frozen_string_literal: true

# The listings' sort orders: the "Ordenar" dropdown beside "Filtros"
# (shared/search/_sort), passed as ?ordem=<slug> and applied on top of the
# searcher's query by ProductsController#index and TaxonsController#show.
#
# The searcher's query is SELECT DISTINCT spree_products.*, and Postgres only
# orders such a query by expressions in its select list, so every sort
# expression is also selected. The order repeats each expression rather than
# using its alias: on a category's page (in_taxon eager-loads classifications)
# Rails first runs an ids-only DISTINCT subquery, which copies the order terms
# but not our select. That subquery also strips every ASC/DESC/NULLS from the
# terms it copies — inside our subqueries too — so the expressions below use
# none: MIN() rather than ORDER BY ... LIMIT 1.
module ProductSort
  PARAM = :ordem

  # Slug in the URL => label key under storefront.sort, in the dropdown's order.
  SORTS = {
    "a-z" => :name_asc,
    "z-a" => :name_desc,
    "menor-preco" => :price_asc,
    "maior-preco" => :price_desc,
    "mais-novo" => :newest,
    "mais-antigo" => :oldest
  }.freeze

  # Collated as Brazilian Portuguese so accents and case sort the way people
  # read them ("Énergie" next to "Energy", not after "Zekrom"); the ICU
  # collation ships with the Postgres images used in dev and production.
  COLLATED_NAME = %(spree_products.name COLLATE "pt-BR-x-icu")

  module_function

  # The slug, if it's one of SORTS.
  def slug(value)
    value.to_s if SORTS.key?(value.to_s)
  end

  def label(slug)
    I18n.t("storefront.sort.#{SORTS.fetch(slug)}")
  end

  # The products in the slug's order; unchanged for anything else. Ties go to
  # the name, then the id, so a page never reshuffles between requests.
  def apply(products, slug)
    terms = terms_for(SORTS[slug.to_s]) or return products
    terms += [ [ COLLATED_NAME, "ASC" ] ] unless terms.first.first == COLLATED_NAME

    products
      .select(Spree::Product.arel_table[Arel.star], *terms.each_with_index.map { |(sql, _), i| Arel.sql("#{sql} AS sort_#{i}") })
      .reorder(*terms.map { |sql, direction| Arel.sql("#{sql} #{direction}") }, Arel.sql("spree_products.id ASC"))
  end

  def terms_for(key)
    case key
    when :name_asc then [ [ COLLATED_NAME, "ASC" ] ]
    when :name_desc then [ [ COLLATED_NAME, "DESC" ] ]
    # Products without a price, or without a collection (or one with no
    # release date), go last either way.
    when :price_asc then [ [ card_price, "ASC NULLS LAST" ] ]
    when :price_desc then [ [ card_price, "DESC NULLS LAST" ] ]
    when :newest then [ [ collection_release, "DESC NULLS LAST" ] ]
    when :oldest then [ [ collection_release, "ASC NULLS LAST" ] ]
    end
  end

  # The release date of the product's first collection — the first one it was
  # filed under.
  def collection_release
    Spree::Product.sanitize_sql_array([ <<~SQL.squish, Collections::TAXONOMY_NAME ])
      (SELECT first_collection.released_on FROM spree_products_taxons first_filing
       INNER JOIN spree_taxons first_collection ON first_collection.id = first_filing.taxon_id
       WHERE first_filing.id = (
         SELECT MIN(filing.id) FROM spree_products_taxons filing
         INNER JOIN spree_taxons collection ON collection.id = filing.taxon_id
         INNER JOIN spree_taxonomies collections ON collections.id = collection.taxonomy_id
         WHERE filing.product_id = spree_products.id AND collection.parent_id IS NOT NULL
           AND collections.name = ?))
    SQL
  end

  # The price on the product's card: that of the variant the product page
  # opens on (Spree::Product#card_variant, app/overrides/product_card_variant.rb)
  # — its first variant by position that has a price in the store's currency,
  # or its master when it has none — at its default price, for no country in
  # particular. MIN() stands in for every ORDER BY ... LIMIT 1 (see the top of
  # this file): the lowest position, then the lowest id among variants tied on
  # it, then the price Solidus would pick (a variant has one such price anyway).
  def card_price
    pricing = Spree::Config.default_pricing_options.desired_attributes
    priced = lambda do |variant|
      <<~SQL
        EXISTS (SELECT 1 FROM spree_prices priced WHERE priced.variant_id = #{variant}.id
          AND priced.deleted_at IS NULL AND priced.currency = :currency
          AND (priced.country_iso IS NULL OR priced.country_iso = :country))
      SQL
    end
    variants = lambda do |alias_name|
      <<~SQL
        #{alias_name}.product_id = spree_products.id AND NOT #{alias_name}.is_master
          AND #{alias_name}.deleted_at IS NULL AND #{priced.(alias_name)}
      SQL
    end

    Spree::Product.sanitize_sql_array([ <<~SQL.squish, { currency: pricing[:currency], country: pricing[:country_iso] } ])
      (SELECT MIN(card_price.amount) FROM spree_prices card_price
       WHERE card_price.deleted_at IS NULL AND card_price.currency = :currency
         AND (card_price.country_iso IS NULL OR card_price.country_iso = :country)
         AND card_price.variant_id = COALESCE(
           (SELECT MIN(first_variant.id) FROM spree_variants first_variant
            WHERE #{variants.("first_variant")}
              AND first_variant.position = (SELECT MIN(positioned.position) FROM spree_variants positioned
                                            WHERE #{variants.("positioned")})),
           (SELECT MIN(master.id) FROM spree_variants master
            WHERE master.product_id = spree_products.id AND master.is_master)))
    SQL
  end
end
