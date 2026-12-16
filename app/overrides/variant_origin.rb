# frozen_string_literal: true

# Keeps the product's Origem taxons on its variants' countries — see
# LanguageOrigins. Synced when a variant is saved or removed, and when it gets
# an option value: changing only the language on the admin's variant form
# rewrites the variant's option value links without changing the variant's
# own columns, so a save alone may run no commit callback.
module VariantOrigin
  def self.prepended(base)
    # Deface `load`s this file on top of Zeitwerk; don't register twice.
    return if base._save_callbacks.any? { |callback| callback.filter == :sync_product_origins }

    base.after_save :sync_product_origins
    base.after_discard :sync_product_origins

    ::Spree::OptionValuesVariant.after_create_commit do
      variant&.send(:sync_product_origins)
    end
  end

  def origin_taxon
    LanguageOrigins.taxon_for(self)
  end

  private

  def sync_product_origins
    LanguageOrigins.sync(product) if product && !is_master?
  end

  ::Spree::Variant.prepend self
end
