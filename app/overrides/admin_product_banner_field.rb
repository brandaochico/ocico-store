# frozen_string_literal: true

# The "Show on banner" checkbox on the classic admin's product form, right
# after "Destaque na home" (app/overrides/product_home_banner.rb).
module AdminProductBannerField
  Deface::Override.new(
    virtual_path: "spree/admin/products/_form",
    name: "admin_product_banner_field",
    insert_after: "[data-hook='admin_product_form_featured']",
    # That hook is itself added by an override: apply this one after it.
    sequence: { after: "admin_product_featured_field" },
    partial: "spree/admin/products/banner_field"
  )
end
