# frozen_string_literal: true

# The banners at the top of the home page (home/_top_banners), managed under
# Banners in solidus_admin (SolidusAdmin::BannersController). Each is the
# owner's art in two transparent images — one for desktop, one for phones —
# over a background colour of their choosing, which fills the full-width band
# around the art. Active ones show in `position` order, stepped through with
# the same arrows as the product banner further down, wrapping around.
#
# The art is drawn at 2x for the space it fills: 2772×1216 on desktop (the
# 1386px content column by the 608px the band is tall there — as tall as the
# product banner, owner's call) and 1080×1030 on phones. It's shown whole (object-contain), never cropped, since the
# background colour fills whatever the art doesn't.
class Banner < ApplicationRecord
  IMAGE_CONTENT_TYPES = %w[image/png image/webp].freeze
  IMAGE_MAX_SIZE = 10.megabytes
  DESKTOP_SIZE = [ 2772, 1216 ].freeze
  MOBILE_SIZE = [ 1080, 1030 ].freeze
  IMAGES = { desktop_image: DESKTOP_SIZE, mobile_image: MOBILE_SIZE }.freeze

  has_one_attached :desktop_image
  has_one_attached :mobile_image

  normalizes :name, with: ->(name) { name.strip }
  normalizes :background_color, with: ->(color) { color.strip.downcase }

  validates :name, presence: true
  validates :background_color, format: { with: /\A#\h{6}\z/ }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :images_must_be_attached_images

  before_create :place_last

  scope :ordered, -> { order(:position, :id) }
  scope :shown, -> { where(active: true).ordered }

  # Renumbers every banner 1, 2, 3… from the order numbers typed in the
  # admin's table ({ id => number }). A banner left blank or not in the list
  # keeps its number. On a tie, the banner whose number was just changed goes
  # first — typing 1 on the third banner puts it first, ahead of the one that
  # was already 1 — and otherwise the current order stands.
  def self.reposition!(numbers)
    numbers = numbers.to_h.transform_keys(&:to_i)
    transaction do
      ordered.sort_by.with_index do |banner, current|
        typed = Integer(numbers[banner.id].to_s, 10, exception: false) || banner.position
        [ typed, typed == banner.position ? 1 : 0, current ]
      end.each.with_index(1) do |banner, position|
        banner.update_columns(position:, updated_at: Time.current) if banner.position != position
      end
    end
  end

  # The image to serve: WebP at most the art's 2x size, keeping transparency.
  # An owner's PNG can weigh a few MB; this is a fraction of that.
  def display_image(attachment)
    send(attachment).variant(resize_to_limit: IMAGES.fetch(attachment), format: :webp, saver: { quality: 90 })
  end

  private

  def place_last
    self.position = (self.class.maximum(:position) || 0) + 1 if position.to_i.zero?
  end

  def images_must_be_attached_images
    IMAGES.each_key do |attachment|
      image = send(attachment)
      if !image.attached?
        errors.add(attachment, :blank)
      elsif IMAGE_CONTENT_TYPES.exclude?(image.blob.content_type)
        errors.add(attachment, :invalid_image_type)
      elsif image.blob.byte_size > IMAGE_MAX_SIZE
        errors.add(attachment, :image_too_large, size: IMAGE_MAX_SIZE / 1.megabyte)
      end
    end
  end
end
