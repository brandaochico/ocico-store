# frozen_string_literal: true

# Where a product property's value links to on the product page
# (products/_product_properties): a collection ("set") to its page, an artist
# to the singles page filtered by that artist (app/overrides/artist_product_filter.rb).
# nil — shown as plain text — when the value names nothing current.
module ProductPropertiesHelper
  def product_property_path(product_property)
    value = product_property.value

    case product_property.property.name
    when SetProperty::NAME
      collection = SetProperty.collection(value)
      taxon_seo_url(collection) if collection
    when Artist::PROPERTY_NAME
      singles = SinglesCatalog.taxon
      nested_taxons_path(singles.permalink, search: { artist_any: [ value ] }) if singles && Artist.exists?(name: value)
    end
  end
end
