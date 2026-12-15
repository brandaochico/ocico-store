# frozen_string_literal: true

# Shared by everything that deals with collections — the "Coleções" taxonomy's
# taxons (see app/overrides/collection_taxon.rb for their fields). Lives here
# rather than in that override because Deface `load`s every file under
# app/overrides on top of Zeitwerk loading it, so constants defined there get
# redefined (and warn) on every boot.
module Collections
  TAXONOMY_NAME = "Coleções"

  # A collection with no country is the international release (English and
  # Portuguese), shown with both flags.
  INTERNATIONAL_COUNTRY_ISOS = %w[BR US].freeze

  SPRITE_CONTENT_TYPES = %w[image/png image/gif image/webp].freeze
  SPRITE_MAX_SIZE = 2.megabytes

  # Regional indicator symbols: "JP" -> 🇯🇵. Any ISO 3166 alpha-2 code makes
  # a flag, so this needs no table of its own.
  def self.flag_emoji(iso)
    iso.upcase.each_char.map { |letter| (letter.ord + 0x1F1A5).chr(Encoding::UTF_8) }.join
  end
end
