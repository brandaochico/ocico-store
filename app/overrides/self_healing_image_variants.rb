# frozen_string_literal: true

# Re-creates an image variant whose file has gone missing.
#
# Active Storage records a variant before uploading its file. If generation is
# cut short in between — a 3000x4000 photo resized during a request while a
# deploy stops that container, or an upload that fails after the record is
# committed — the record stays without a file, and from then on Active Storage
# believes the variant exists and serves a link that 404s forever (seen on
# 2026-11-20: three variants of one product). Here a variant whose record has
# no file behind it is dropped and generated again.
#
# It hooks variant processing itself, which the image proxy route runs on
# every request it isn't cached for (links are built unprocessed, see
# permanent_image_urls.rb). The check is one stat on the local disk service.
module SelfHealingImageVariants
  def processed
    blob = image&.blob
    if blob && !blob.service.exist?(blob.key)
      Rails.logger.warn("[images] variant #{blob.key} of blob #{self.blob.id} has no file; regenerating")
      record.destroy
      @record = nil
    end
    super
  end

  ::ActiveStorage::VariantWithRecord.prepend self
end
