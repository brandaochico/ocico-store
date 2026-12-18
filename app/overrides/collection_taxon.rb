# frozen_string_literal: true

# What a taxon of the "Coleções" taxonomy carries beyond Solidus's own fields,
# all edited on the admin's Products → Collections screen
# (Spree::Admin::CollectionsController):
#
# - `description` holds the set code (CBB6C, M6, ...) and `released_on` the
#   release date — both predate this module (see db/seeds/catalog.rb).
# - `country_iso`: where the set was released. Blank means "Internacional",
#   which is the English/Portuguese release, so it shows both the Brazilian
#   and the US flag.
# - `sprite` plus `sprite_credit_name`/`sprite_credit_url`: the pixel art on
#   the set's card on /colecoes and beside its page's title, and who to
#   credit for it.
#
# The columns live on every taxon but are only ever set on collections.
# Constants shared with the rest of the app are in app/models/collections.rb.
module CollectionTaxon
  def self.prepended(base)
    # This file can run twice (Deface `load`s it, Zeitwerk may require it
    # again), and a second pass would add every validation twice.
    return if base.reflect_on_attachment(:sprite)

    base.has_one_attached :sprite

    base.normalizes :country_iso, with: ->(iso) { iso.strip.upcase.presence }
    base.normalizes :sprite_credit_name, :sprite_credit_url, with: ->(value) { value.strip.presence }

    base.validates :country_iso, format: { with: /\A[A-Z]{2}\z/ }, allow_nil: true
    base.validates :sprite_credit_url, format: { with: %r{\Ahttps?://\S+\z} }, allow_nil: true
    base.validate :sprite_must_be_an_image

    base.scope :collections, -> {
      joins(:taxonomy).where(spree_taxonomies: { name: ::Collections::TAXONOMY_NAME }).where.not(parent_id: nil)
    }
  end

  def international?
    country_iso.nil?
  end

  def country_flags
    (country_iso ? [ country_iso ] : ::Collections::INTERNATIONAL_COUNTRY_ISOS).map { |iso| ::Collections.flag_emoji(iso) }
  end

  private

  def sprite_must_be_an_image
    return unless sprite.attached?

    if ::Collections::SPRITE_CONTENT_TYPES.exclude?(sprite.blob.content_type)
      errors.add(:sprite, :invalid_sprite_type)
    elsif sprite.blob.byte_size > ::Collections::SPRITE_MAX_SIZE
      errors.add(:sprite, :sprite_too_large, size: ::Collections::SPRITE_MAX_SIZE / 1.megabyte)
    end
  end

  ::Spree::Taxon.prepend self
end
