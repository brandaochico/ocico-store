# frozen_string_literal: true

# solidus_admin's product listing showed a product once per matching
# variant: its search (name or SKU) and its option filters (Condição,
# Idioma, ...) join the variants, and since 0.5 ProductsController#index
# asks for the results with `distinct: false`. Here the search only picks
# the ids, so the listing — ordered, paginated, its associations preloaded
# by the controller as before — has each product once.
module SolidusAdminProductSearch
  private

  def apply_ransack_search_to(relation, param:, distinct: true)
    matching = super(relation.except(:includes, :preload, :eager_load), param:, distinct: false)

    relation.where(id: matching.select(:id))
  end

  ::SolidusAdmin::ProductsController.prepend self
end
