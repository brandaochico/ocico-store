# frozen_string_literal: true

module SacolinhaHelper
  # A held item's photos, as its tab shows them on the product page
  # (VariantPhotos#storefront_photos): a variant with none of its own falls
  # back on the product's.
  def sacolinha_photos(variant)
    photos = variant.is_master? ? variant.images.to_a : variant.storefront_photos
    photos.presence || variant.product.master.images.to_a.presence || variant.product.variant_images.to_a
  end
end
