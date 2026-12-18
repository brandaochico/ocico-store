# frozen_string_literal: true

# The storefront's category URLs: each taxonomy the header lists gets its own
# prefix, in the store's words — /colecoes/obsidian-flames,
# /produtos/booster-box, /pais/japao — instead of Solidus's generic /t/<taxonomy>/<taxon>. That one
# exposed the taxonomy root's permalink (still "set" where Coleções was
# renamed in place) and gave each root a page of its own, listing every
# product unfiltered. Under these prefixes a root has no URL at all: it maps
# to the page the header offers for its taxonomy (TaxonsHelper#taxon_seo_url).
# Cartas Avulsas, a product type in the data but a top-level page in the
# header, is /cartas rather than /produtos/cartas-avulsas.
#
# A taxonomy missing here keeps /t/*. Old /t/* links to the ones listed here
# answer with a 301 to the new address (TaxonsController#load_taxon).
module TaxonSections
  # Taxonomy name => URL prefix. Each prefix is also a route constraint
  # (config/routes/storefront.rb).
  PREFIXES = {
    Collections::TAXONOMY_NAME => "colecoes",
    "Tipo" => "produtos",
    LanguageOrigins::TAXONOMY_NAME => "pais"
  }.freeze

  # Prefixes a taxonomy had before, still routed so their links redirect.
  LEGACY_PREFIXES = { "tipo" => "Tipo" }.freeze

  # Every prefix the taxon route answers to.
  ROUTED_PREFIXES = (PREFIXES.values + LEGACY_PREFIXES.keys).freeze

  module_function

  def prefix_for(taxonomy)
    PREFIXES[taxonomy.name]
  end

  def taxonomy_name_for(prefix)
    PREFIXES.key(prefix) || LEGACY_PREFIXES[prefix]
  end

  # The taxon's path under its prefix: its permalink minus the root's
  # segment ("set/obsidian-flames" -> "obsidian-flames"). Solidus builds every
  # permalink as its parent's plus one part, so that segment is always first.
  def path_for(taxon)
    taxon.permalink.split("/", 2).last
  end
end
