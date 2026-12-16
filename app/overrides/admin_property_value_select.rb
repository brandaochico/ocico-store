# frozen_string_literal: true

# On the classic admin's product properties screen, the properties listed in
# PropertyChoices ("set", "artist") get their value picked from a select
# instead of typed, so it always names something the product page can link to
# (products/_product_properties). Every row carries the text field and one
# select per such property, and shows one: the property name is typed in a
# row's first column, so the swap happens in the browser as it's typed
# (spree/admin/product_properties/_property_value_script).
module AdminPropertyValueSelect
  Deface::Override.new(
    virtual_path: "spree/admin/product_properties/_product_property_fields",
    name: "admin_property_value_select",
    replace_contents: "td.value",
    partial: "spree/admin/product_properties/value_field"
  )

  Deface::Override.new(
    virtual_path: "spree/admin/product_properties/index",
    name: "admin_property_value_script",
    insert_after: "datalist#properties",
    partial: "spree/admin/product_properties/property_value_script"
  )
end
