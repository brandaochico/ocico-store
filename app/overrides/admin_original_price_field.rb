# frozen_string_literal: true

# "Preço original" on the classic admin's product form (the master's, after
# the cost price) and variant form (after the cost price too)
# (app/overrides/variant_original_price.rb).
module AdminOriginalPriceField
  Deface::Override.new(
    virtual_path: "spree/admin/products/_form",
    name: "admin_product_original_price_field",
    insert_after: "[data-hook='admin_product_form_cost_price']",
    partial: "spree/admin/shared/original_price_field"
  )

  Deface::Override.new(
    virtual_path: "spree/admin/variants/_form",
    name: "admin_variant_original_price_field",
    insert_after: "[data-hook='cost_price']",
    partial: "spree/admin/shared/original_price_field"
  )
end
