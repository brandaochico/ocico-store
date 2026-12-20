# frozen_string_literal: true

# "Pokémon na carta": the Pokémon a single card shows, lowercase and without
# accents, comma-separated when there's more than one — what "Você também pode
# gostar" matches cards on (app/overrides/product_contained_pokemon.rb,
# app/models/similar_products.rb).
class AddContainedPokemonToSpreeProducts < ActiveRecord::Migration[8.1]
  def change
    add_column :spree_products, :contained_pokemon, :string
  end
end
