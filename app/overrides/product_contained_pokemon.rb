# frozen_string_literal: true

# "Pokémon na carta" (spree_products.contained_pokemon): normalized as it's
# assigned, so whatever the admin types is saved lowercase and without accents
# (ContainedPokemon). Set on each admin's product form, under the categories:
# the classic one (admin_product_contained_pokemon_field.rb, which filters
# params through Solidus's permitted attributes, hence the list below) and
# solidus_admin's (OcicoAdmin::ProductShowComponent, permitted by
# solidus_admin_product_params.rb).
module ProductContainedPokemon
  ::Spree::PermittedAttributes.product_attributes << :contained_pokemon

  def self.prepended(base)
    base.normalizes :contained_pokemon, with: ->(text) { ContainedPokemon.normalize(text) }
  end

  # The Pokémon it names, one string each.
  def contained_pokemon_names
    ContainedPokemon.names(contained_pokemon)
  end

  ::Spree::Product.prepend self
end
