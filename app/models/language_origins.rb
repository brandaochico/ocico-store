# frozen_string_literal: true

# A variant's country of origin follows its language (owner's call,
# 2026-12-16): a Japanese card comes from Japan. Only the six countries that
# have an Origem taxon are mapped; a language with none (French, Traditional
# Chinese...) gives no origin and changes nothing.
#
# The product's Origem taxons — the header's País menu and the País filter —
# are then the countries of all its variants, kept in sync by
# app/overrides/variant_origin.rb. A product whose variants map to no country
# (no language, or only unmapped ones) keeps the Origem picked by hand.
module LanguageOrigins
  # language option value name => ISO 3166 country
  COUNTRIES = {
    "eng" => "US",
    "jpn" => "JP",
    "por" => "BR",
    "kor" => "KR",
    "chn" => "CN",
    "ind" => "ID"
  }.freeze

  TAXONOMY_NAME = "Origem"

  module_function

  # The Origem taxon for a variant's language, nil when there's none. Origem
  # taxons carry no ISO code, only the flag after the name ("Japão 🇯🇵"), so
  # the flag is how they're found.
  def taxon_for(variant)
    language = variant.option_values.find { |value| value.option_type.name == "language" }
    iso = language && COUNTRIES[language.name]
    return unless iso

    flag = Collections.flag_emoji(iso)
    origin_taxons.find { |taxon| taxon.name.end_with?(flag) }
  end

  # Sets the product's Origem taxons to its variants' countries.
  def sync(product)
    wanted = product.variants.includes(option_values: :option_type).filter_map { |variant| taxon_for(variant) }.uniq
    return if wanted.empty?

    current = product.taxons.where(id: origin_taxons.map(&:id)).to_a
    return if current.sort_by(&:id) == wanted.sort_by(&:id)

    product.classifications.where(taxon_id: (current - wanted).map(&:id)).destroy_all
    (wanted - current).each { |taxon| product.classifications.create!(taxon:) }
    product.touch
  end

  def origin_taxons
    Spree::Taxon.joins(:taxonomy).where(spree_taxonomies: { name: TAXONOMY_NAME }).where.not(parent_id: nil).to_a
  end
end
