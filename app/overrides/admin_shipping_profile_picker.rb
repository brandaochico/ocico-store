# frozen_string_literal: true

# A "Shipping Profile" dropdown above the Height/Width/Depth/Weight fields of
# the classic admin's product and variant forms; picking a profile fills them
# in (see ShippingProfile). The product form only shows those fields while the
# product has no variants — once it has some, each variant carries its own,
# so the dropdown is on the variant form too.
module AdminShippingProfilePicker
  Deface::Override.new(
    virtual_path: "spree/admin/products/_form",
    name: "admin_product_shipping_profile_picker",
    insert_before: "div#shipping_specs",
    text: "<%= render 'spree/admin/shared/shipping_profile_picker', record: @product, prefix: 'product' %>"
  )

  Deface::Override.new(
    virtual_path: "spree/admin/variants/_form",
    name: "admin_variant_shipping_profile_picker",
    insert_before: "[data-hook='admin_variant_form_additional_fields'] fieldset > div.row",
    text: "<%= render 'spree/admin/shared/shipping_profile_picker', record: @variant, prefix: 'variant' %>"
  )
end
