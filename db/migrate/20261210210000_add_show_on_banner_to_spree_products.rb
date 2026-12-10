# frozen_string_literal: true

# "Show on banner": the owner picks which products the home page banner
# rotates through (HomeController). Solidus has no such flag.
class AddShowOnBannerToSpreeProducts < ActiveRecord::Migration[8.1]
  def change
    add_column :spree_products, :show_on_banner, :boolean, default: false, null: false
    add_index :spree_products, :show_on_banner
  end
end
