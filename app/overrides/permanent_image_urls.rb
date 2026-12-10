# frozen_string_literal: true

# Product image URLs that never expire — and that cost nothing to generate.
#
# Solidus's adapter returns the variant's service URL — for the Disk service a
# signed /rails/active_storage/disk/… link valid for five minutes. Pages are
# fragment-cached with those links inside, so five minutes after a page was
# cached its images 404'd (seen in production on 2026-11-20, twice). The proxy
# route instead is permanent: Rails streams the file and marks the response
# cacheable forever (the variant key changes whenever the image does), so
# browsers and Thruster keep it and cached HTML stays valid.
#
# The link is built from the variant *unprocessed*: the proxy route generates
# the file on its first request. Solidus's own `variant` generates it on the
# spot, while the page or API response is being rendered — and the API renders
# inside a database transaction (stock items, for one), where Active Storage
# defers the file upload to the commit, by which time the generated file is
# closed: IOError, closed stream, a 500 on every stock change of a product
# whose image sizes didn't exist yet (production, 2026-12-10). The proxy
# request has no transaction around it.
module PermanentImageUrls
  def url(style = nil)
    return unless @attachment.attached?
    # An image not saved yet has no signed id to link to; Solidus's own URL.
    return super unless @attachment.blob.persisted?

    transformation = @transformations[style] || default_transformation(width, height)
    # Same variation as Solidus's `variant`, so the proxy finds or makes the same file.
    variant = @attachment.variant({ saver: { strip: true } }.merge(transformation))
    Rails.application.routes.url_helpers.rails_storage_proxy_path(variant, only_path: true)
  end

  ::Spree::ActiveStorageAdapter::Attachment.prepend self
end
