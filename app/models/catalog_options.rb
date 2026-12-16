# frozen_string_literal: true

# The option values the catalog's variants are built from (Spree::OptionType
# "condition" and "language"), shared by db/seeds/catalog.rb and the migration
# that brought them to databases seeded before they existed.
#
# Each value's `name` is the short code the storefront's variant tabs show,
# uppercased (Spree::Variant#tab_label, app/overrides/variant_photos.rb).
module CatalogOptions
  CONDITIONS = [
    [ "nm", "NM — Near Mint" ],
    [ "sp", "SP — Levemente Jogada" ],
    [ "mp", "MP — Moderadamente Jogada" ],
    [ "hp", "HP — Muito Jogada" ],
    [ "d", "D — Danificada" ]
  ].freeze

  # Every language Pokémon TCG cards have officially been printed in, coded
  # ISO 639-2 — except Chinese, split by script into ZHT (Traditional) and ZHS
  # (Simplified), since those are two separate print runs.
  LANGUAGES = [
    [ "eng", "Inglês" ],
    [ "jpn", "Japonês" ],
    [ "por", "Português" ],
    [ "spa", "Espanhol" ],
    [ "fra", "Francês" ],
    [ "deu", "Alemão" ],
    [ "ita", "Italiano" ],
    [ "kor", "Coreano" ],
    [ "zht", "Chinês Tradicional" ],
    [ "zhs", "Chinês Simplificado" ],
    [ "ind", "Indonésio" ],
    [ "tha", "Tailandês" ],
    [ "nld", "Holandês" ],
    [ "rus", "Russo" ],
    [ "pol", "Polonês" ]
  ].freeze
end
