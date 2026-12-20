# frozen_string_literal: true

module OcicoAdmin
  # solidus_admin's product page plus the "Destaque na home" and "Show on
  # banner" checkboxes (app/overrides/product_home_featured.rb,
  # product_home_banner.rb), in the Publishing panel, and "Pokémon na carta"
  # (product_contained_pokemon.rb) under the categories.
  # Registered in place of "products/show" in config/initializers/solidus_admin.rb;
  # the template is a copy of solidus_admin 0.5.2's with those fields added —
  # re-copy it when bumping solidus_admin. Translations are inherited from the
  # parent's sidecar file.
  class ProductShowComponent < SolidusAdmin::Products::Show::Component
    def self.stimulus_id
      SolidusAdmin::Products::Show::Component.stimulus_id
    end
  end
end
