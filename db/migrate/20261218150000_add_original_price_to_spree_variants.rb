# frozen_string_literal: true

# "Preço original": a variant's price before a sale, shown struck through
# above its price wherever the product shows with its photo
# (app/overrides/variant_original_price.rb). The price itself stays what's
# charged.
class AddOriginalPriceToSpreeVariants < ActiveRecord::Migration[8.1]
  def change
    add_column :spree_variants, :original_price, :decimal, precision: 10, scale: 2
  end
end
