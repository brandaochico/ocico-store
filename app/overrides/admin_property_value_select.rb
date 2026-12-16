# frozen_string_literal: true

# On the classic admin's product properties screen, the "set" property's value
# is picked from the registered collections (the "Coleções" taxonomy) instead
# of typed, so it always names a collection the product page can link to
# (products/_product_properties). Every row carries both fields and shows one:
# the property name is typed in a row's first column, so the swap happens in
# the browser as it's typed (spree/admin/product_properties/_set_property_script).
module AdminSetPropertySelect
  Deface::Override.new(
    virtual_path: "spree/admin/product_properties/_product_property_fields",
    name: "admin_set_property_select",
    replace_contents: "td.value",
    partial: "spree/admin/product_properties/value_field"
  )

  Deface::Override.new(
    virtual_path: "spree/admin/product_properties/index",
    name: "admin_set_property_script",
    insert_after: "datalist#properties",
    partial: "spree/admin/product_properties/set_property_script"
  )
end
