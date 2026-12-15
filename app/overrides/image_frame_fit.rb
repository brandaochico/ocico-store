# frozen_string_literal: true

# How a product image sits in its square frame on the storefront.
#
# A PNG is a cut-out: transparent around the product, shown whole with room
# around it (object-contain). Anything else — a JPEG straight from the camera —
# is a photo with its own background, and fills the frame edge to edge
# (object-cover): letterboxed, it read as a grey photo framed inside a white
# square (the owner's call, 2026-12-15, when photos replaced cut-outs). Photos
# are meant to be shot 1:1, so filling the frame crops nothing.
module ImageFrameFit
  def cutout?
    attachment.attached? && attachment.content_type == "image/png"
  end

  # Tailwind classes for the <img>; `padding` only applies to a cut-out.
  def frame_fit_classes(padding: nil)
    cutout? ? [ "object-contain", padding ].compact.join(" ") : "object-cover"
  end

  ::Spree::Image.prepend self
end
