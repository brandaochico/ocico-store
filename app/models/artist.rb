# frozen_string_literal: true

# An illustrator a card can be credited to: the values offered for the
# "artist" product property (picked in the admin, app/overrides/admin_property_value_select.rb),
# the storefront's artist filter on the singles and collection pages
# (app/overrides/artist_product_filter.rb), and the link from a product's
# artist to that filter. Managed under Products → Artists in the admin.
#
# Not every illustrator: only the ones the store wants to feature. Names are
# kept exactly as typed — some are all caps, some all lowercase, on purpose —
# and always listed alphabetically ignoring case.
#
# The property stores the artist's name, so renaming an artist renames it on
# the products too. Deleting one leaves its name on the products as plain
# text, linked to nothing.
class Artist < ApplicationRecord
  PROPERTY_NAME = "artist"

  normalizes :name, with: ->(name) { name.strip }

  validates :name, presence: true, uniqueness: { case_sensitive: false }

  scope :alphabetical, -> { order(Arel.sql("LOWER(name)"), :name) }

  after_update :rename_on_products, if: :saved_change_to_name?
  after_destroy :touch_products

  def self.names
    alphabetical.pluck(:name)
  end

  # The "artist" property values naming this artist (by the given name).
  def self.property_values(name)
    Spree::ProductProperty.where(property: Spree::Property.where(name: PROPERTY_NAME), value: name)
  end

  private

  # update_all skips the property's touch: the products are touched here
  # instead, so their cached pages show the new name.
  def rename_on_products
    old_name, new_name = saved_change_to_name
    values = self.class.property_values(old_name)
    product_ids = values.pluck(:product_id)
    values.update_all(value: new_name, updated_at: Time.current)
    Spree::Product.where(id: product_ids).touch_all
  end

  # Their cached pages drop the link to the artist.
  def touch_products
    Spree::Product.where(id: self.class.property_values(name).select(:product_id)).touch_all
  end
end
