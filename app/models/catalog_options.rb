# frozen_string_literal: true

# The option values the catalog's variants are built from (Spree::OptionType
# "condition", "language", "holo" and "stamp"), shared by db/seeds/catalog.rb and the
# migrations that brought them to databases seeded before they existed.
#
# Each value's `name` is the short code the storefront's variant tabs show,
# uppercased (Spree::Variant#tab_label, app/overrides/variant_photos.rb) —
# except for the option types in TAB_LABELS.
module CatalogOptions
  CONDITIONS = [
    [ "nm", "NM — Near Mint" ],
    [ "sp", "SP — Levemente Jogada" ],
    [ "mp", "MP — Moderadamente Jogada" ],
    [ "hp", "HP — Muito Jogada" ],
    [ "d", "D — Danificada" ]
  ].freeze

  # Every language Pokémon TCG cards have officially been printed in, coded
  # ISO 639-2 — except Chinese, split into two separate print runs: ZHT
  # (Traditional) and CHN (Simplified, the mainland China release; the owner's
  # code, 2026-12-16).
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
    [ "chn", "Chinês Simplificado" ],
    [ "ind", "Indonésio" ],
    [ "tha", "Tailandês" ],
    [ "nld", "Holandês" ],
    [ "rus", "Russo" ],
    [ "pol", "Polonês" ]
  ].freeze

  # The card's holofoil pattern. A variant axis (a Reverse Foil and a Foil of
  # the same card are different stock), so it shows in the variant tabs.
  HOLOS = [
    [ "f", "F — Foil" ],
    [ "rf", "RF — Reverse Foil" ],
    [ "sf", "SF — Shattered Foil" ],
    [ "cf", "CF — Cosmos Foil" ],
    [ "ci", "CI — Cracked Ice" ],
    [ "pb", "PB — Poké Ball Reverse" ],
    [ "mb", "MB — Master Ball Reverse" ],
    [ "er", "ER — Energy Reverse" ]
  ].freeze

  # A stamp printed on the card (a promo of the same card without one is
  # different stock, so it's a variant axis). More are added in the admin,
  # under Products → Option Types → Stamp. The `name` here is never shown: a
  # stamped variant's tab says just "Stamp" (TAB_LABELS), and the summary under
  # the price names which one ("Stamp: Pre-Release").
  STAMPS = [
    [ "holiday_calendar", "Holiday Calendar" ],
    [ "pre_release", "Pre-Release" ],
    [ "league", "League" ]
  ].freeze

  # Option types whose values all show one fixed word in the variant tabs
  # instead of their own code (owner's call, 2026-12-17).
  TAB_LABELS = { "stamp" => "Stamp" }.freeze
end
