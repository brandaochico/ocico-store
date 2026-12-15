# frozen_string_literal: true

# The country picker on the admin's collection form, and the country column on
# its list (Spree::Admin::CollectionsController). Blank is "Internacional" —
# see app/overrides/collection_taxon.rb.
module CollectionCountriesHelper
  # [["🇯🇵 Japão", "JP"], ...], sorted by the pt-BR name.
  def collection_country_options
    Spree::Country.all
      .map { |country| [ "#{Collections.flag_emoji(country.iso)} #{country.localized_name}", country.iso, country.localized_name ] }
      .sort_by { |_label, _iso, name| I18n.transliterate(name) }
      .map { |label, iso, _name| [ label, iso ] }
  end

  def collection_international_label
    "#{Collections::INTERNATIONAL_COUNTRY_ISOS.map { Collections.flag_emoji(_1) }.join(' ')} #{t('admin.collection.international')}"
  end

  def collection_country_name(collection)
    return t("admin.collection.international") if collection.international?

    I18n.t(collection.country_iso, scope: :countries, default: collection.country_iso)
  end
end
