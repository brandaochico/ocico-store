# frozen_string_literal: true

# The "Pokémon na carta" field (spree_products.contained_pokemon,
# app/overrides/product_contained_pokemon.rb): free text typed in the admin,
# kept in one form so different cards of the same Pokémon match — lowercase,
# no accents, single spaces, several Pokémon separated by ", " ("Flabébé,
# Pikachu" -> "flabebe, pikachu").
module ContainedPokemon
  SEPARATOR = ", "

  module_function

  # The text as stored; nil when it names no Pokémon.
  def normalize(text)
    names(text).join(SEPARATOR).presence
  end

  # Each Pokémon in the text, normalized, in the order typed, once each.
  def names(text)
    I18n.transliterate(text.to_s.unicode_normalize(:nfc)).downcase
      .split(",").map(&:squish).reject(&:empty?).uniq
  end
end
