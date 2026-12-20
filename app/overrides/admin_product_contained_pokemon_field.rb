# frozen_string_literal: true

# The "Pokémon na carta" field on the classic admin's product form, under the
# categories (app/overrides/product_contained_pokemon.rb).
module AdminProductContainedPokemonField
  Deface::Override.new(
    virtual_path: "spree/admin/products/_form",
    name: "admin_product_contained_pokemon_field",
    insert_after: "[data-hook='admin_product_form_taxons']",
    partial: "spree/admin/products/contained_pokemon_field"
  )
end
