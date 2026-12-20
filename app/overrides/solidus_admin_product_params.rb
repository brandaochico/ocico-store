# frozen_string_literal: true

# The product fields of our own that solidus_admin's product page saves:
# "Destaque na home", its "Valor de mercado", "Show on banner", the
# master's "Preço original" and "Pokémon na carta"
# (app/overrides/product_home_featured.rb, product_market_value.rb,
# product_home_banner.rb, variant_original_price.rb, product_contained_pokemon.rb;
# the fields are in OcicoAdmin::ProductShowComponent).
#
# Until solidus_admin 0.4 its ProductsController#update permitted every
# param; since 0.5 it permits a fixed list (#product_params), and anything
# else is dropped without an error — the checkboxes would look saved and not
# be. The classic admin has its own list (Spree::PermittedAttributes), which
# those two overrides already extend.
module SolidusAdminProductParams
  private

  def product_params
    super.merge(params.require(:product).permit(:featured, :market_value, :show_on_banner, :original_price, :contained_pokemon))
  end

  ::SolidusAdmin::ProductsController.prepend self
end
