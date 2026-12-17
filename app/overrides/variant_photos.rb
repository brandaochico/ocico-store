# frozen_string_literal: true

# Each variant (NM, SP, NM / ENG...) gets its own photos and a short name, both
# shown as a tab on the storefront's product page
# (products/_product_gallery).
#
# - `tab_label`: the variant's option value codes, uppercased, joined by
#   " / " — "NM", "SP / JPN", "NM / ENG / RF"; a stamp, whichever, shows as
#   "Stamp" (CatalogOptions::TAB_LABELS): "NM / ENG / Stamp". In the order of
#   the admin's Option Types screen (OptionType#position, which dragging rows there sets;
#   saving it touches the products, so cached pages follow). The code is the
#   option value's `name` (CatalogOptions).
# - `storefront_photos`: the product's own photos (the master's) belong to the
#   *first* variant, on top of whatever that variant has; every other variant
#   shows only its own.
# - `new_images` / `remove_image_ids`: the classic admin's variant form uploads
#   and removes photos right there (spree/admin/variants/_photos_field, wired
#   by app/overrides/admin_variant_photos_field.rb). Uploads are built onto
#   `images` so a bad file fails the variant's own validation instead of
#   raising after it saved.
module VariantPhotos
  def self.prepended(base)
    # This file can run twice (Deface `load`s it, Zeitwerk may require it
    # again); don't register the callback twice.
    return if base._save_callbacks.any? { |callback| callback.filter == :remove_marked_images }

    base.after_save :remove_marked_images
  end

  attr_reader :remove_image_ids

  def tab_label
    option_values.sort_by { |value| [ value.option_type.position, value.option_type.id ] }
                 .map { |value| CatalogOptions::TAB_LABELS.fetch(value.option_type.name) { value.name.upcase } }
                 .join(" / ")
  end

  def first_variant?
    !is_master? && product.variants.first == self
  end

  def storefront_photos
    first_variant? ? product.master.images.to_a + images.to_a : images.to_a
  end

  def new_images=(files)
    Array(files).compact_blank.each { |file| images.build(attachment: file) }
  end

  def remove_image_ids=(ids)
    @remove_image_ids = Array(ids).compact_blank.map(&:to_i)
  end

  private

  def remove_marked_images
    return if remove_image_ids.blank?

    images.where(id: remove_image_ids).destroy_all
    @remove_image_ids = nil
  end

  # The classic admin's VariantsController permits only Solidus's variant
  # attributes (since solidus_backend 4.7.4; before, it permitted every
  # param, and dropping these is silent). Guarded for the same double load.
  photo_params = { new_images: [], remove_image_ids: [] }
  unless ::Spree::PermittedAttributes.variant_attributes.include?(photo_params)
    ::Spree::PermittedAttributes.variant_attributes << photo_params
  end

  ::Spree::Variant.prepend self
end
