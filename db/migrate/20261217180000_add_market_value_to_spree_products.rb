# frozen_string_literal: true

# "Valor de mercado": shown struck through next to the price on the home page's
# featured cards, as if the product were on sale (app/overrides/product_market_value.rb).
class AddMarketValueToSpreeProducts < ActiveRecord::Migration[8.1]
  def change
    add_column :spree_products, :market_value, :decimal, precision: 10, scale: 2
  end
end
