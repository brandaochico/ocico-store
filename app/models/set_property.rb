# frozen_string_literal: true

# The "set" product property: the name of the collection (a taxon of the
# "Coleções" taxonomy) the product belongs to. See
# app/overrides/admin_property_value_select.rb for how it's picked.
module SetProperty
  NAME = "set"

  # Collection names for the admin's select, alphabetically.
  def self.collection_names
    ::Spree::Taxon.collections.pluck(:name).sort_by { |name| I18n.transliterate(name).downcase }
  end

  # The collection a value names, nil when none does (renamed or removed).
  def self.collection(value)
    ::Spree::Taxon.collections.find_by(name: value) if value.present?
  end
end
