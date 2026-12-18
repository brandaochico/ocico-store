module TaxonsHelper
  # A taxon's listing. The header's taxonomies live under their own prefix
  # (TaxonSections); their roots have no listing of their own and go to the
  # page that lists the taxonomy instead — every collection, or all products.
  # Cartas Avulsas is /cartas. Other taxonomies keep Solidus's /t/*.
  def taxon_seo_url(taxon, **params)
    prefix = TaxonSections.prefix_for(taxon.taxonomy)
    return nested_taxons_path(taxon.permalink, **params) unless prefix
    return taxonomy_listing_path(taxon.taxonomy, **params) if taxon.root?
    return singles_path(**params) if SinglesCatalog.singles_taxon?(taxon)

    taxon_section_path(prefix, TaxonSections.path_for(taxon), **params)
  end

  private

  def taxonomy_listing_path(taxonomy, **params)
    taxonomy.name == Collections::TAXONOMY_NAME ? collections_path(**params) : products_path(**params)
  end
end
