# frozen_string_literal: true

# A named set of package measurements (kg and cm, packaging included) that
# the classic admin's product and variant forms can fill their Weight,
# Height, Width and Depth fields from. Managed under Settings → Shipping →
# Shipping Profiles.
#
# Only a shortcut for typing: picking one copies its values into the form,
# and they are saved on the variant like hand-typed ones. Editing or deleting
# a profile later changes no product. Freight quotes read the variant's own
# fields (MelhorEnvio::PackageDimensions), never this table.
class ShippingProfile < ApplicationRecord
  DIMENSIONS = %i[weight height width depth].freeze

  validates :name, presence: true, uniqueness: { case_sensitive: false }
  validates(*DIMENSIONS, presence: true, numericality: { greater_than: 0 })

  scope :ordered, -> { order(:name) }

  # Whether a variant (or a product, which delegates to its master) has
  # exactly this profile's measurements — the form pre-selects that profile.
  def matches?(record)
    DIMENSIONS.all? do |dimension|
      value = record.public_send(dimension)
      value.present? && value.to_d == public_send(dimension)
    end
  end
end
