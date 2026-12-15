# frozen_string_literal: true

module Collections
  # The 1px white outline every collection sprite carries — the same result as
  # script/collections/add_sprite_outline.py, which the first sprites went
  # through by hand, applied by the admin to each sprite uploaded there
  # (Spree::Admin::CollectionsController).
  #
  # Follows the sprite's real silhouette, not its bounding box: the alpha
  # channel is dilated by one pixel, diagonals included (the script shifts
  # left/right and then up/down *on that result*, which comes out a 3x3
  # square, not a "+"), that ring is filled white, and the sprite is
  # composited back on top. Unlike the script, the canvas first grows by the
  # outline's width, so a sprite touching its image's edge isn't outlined on
  # three sides only.
  #
  # Always returns a PNG. An animated GIF keeps only its first frame — the
  # page shows still sprites anyway.
  module SpriteOutline
    THICKNESS = 1

    SQUARE = [ [ 255, 255, 255 ], [ 255, 255, 255 ], [ 255, 255, 255 ] ].freeze

    module_function

    # Raises Vips::Error when the bytes aren't an image libvips can read.
    def call(data)
      sprite = rgba(Vips::Image.new_from_buffer(data, ""))
      sprite = sprite.embed(THICKNESS, THICKNESS, sprite.width + 2 * THICKNESS, sprite.height + 2 * THICKNESS,
        extend: :background, background: [ 0, 0, 0, 0 ])

      halo_alpha = sprite.extract_band(3)
      THICKNESS.times { halo_alpha = halo_alpha.morph(Vips::Image.new_from_array(SQUARE), :dilate) }
      halo = sprite.new_from_image([ 255, 255, 255 ]).bandjoin(halo_alpha)

      halo.composite2(sprite, :over).cast(:uchar).write_to_buffer(".png")
    end

    def rgba(image)
      image = image.colourspace(:srgb) unless image.interpretation == :srgb
      image = image.bandjoin(255) unless image.has_alpha?
      image.cast(:uchar)
    end
  end
end
