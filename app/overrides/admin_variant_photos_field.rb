# frozen_string_literal: true

# The variant's own photos on the classic admin's variant form (new and edit),
# after the dimensions block (app/overrides/variant_photos.rb). The file field
# makes form_for send the form as multipart by itself.
module AdminVariantPhotosField
  Deface::Override.new(
    virtual_path: "spree/admin/variants/_form",
    name: "admin_variant_photos_field",
    insert_after: "[data-hook='admin_variant_form_additional_fields']",
    partial: "spree/admin/variants/photos_field"
  )
end
