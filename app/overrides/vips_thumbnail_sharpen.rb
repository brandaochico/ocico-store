# frozen_string_literal: true

# Resized images (product photo variants) keep the mild sharpen they always
# had. image_processing 1.x sharpened every vips thumbnail by default; 2.0
# stopped, so without this, variants generated from now on would come out
# softer than the ones already stored, side by side on the same pages. Only
# the default changes, so the variation keys — and the stored variants — stay
# the same. A transformation that passes `sharpen:` itself still wins.
module VipsThumbnailSharpen
  private

  def thumbnail(width, height, sharpen: true, **options)
    super
  end

  ::ImageProcessing::Vips::Processor.prepend self
end
