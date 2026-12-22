# frozen_string_literal: true

# The Sacolinha: purchases paid for their items only, held until the customer
# pays one freight for several of them (see "Sacolinha" in docs/ARCHITECTURE.md).
#
# - spree_orders.sacolinha_held_until: on a held purchase, set when its
#   payment is confirmed (45 days on); what isn't shipped by then is returned
#   to stock and refunded.
# - spree_orders.sacolinha_reminded_at: the "a week left" email went out.
# - spree_orders.sacolinha_dispatch: the order is a consolidated shipment of
#   held items (its total is the freight).
# - sacolinha_dispatch_items: which held line items a dispatch ships.
class CreateSacolinha < ActiveRecord::Migration[8.1]
  def change
    change_table :spree_orders, bulk: true do |t|
      t.datetime :sacolinha_held_until
      t.datetime :sacolinha_reminded_at
      t.boolean :sacolinha_dispatch, null: false, default: false
      t.index :sacolinha_held_until
    end

    create_table :sacolinha_dispatch_items do |t|
      t.references :dispatch_order, null: false, foreign_key: { to_table: :spree_orders }, type: :integer
      t.references :line_item, null: false, foreign_key: { to_table: :spree_line_items }, type: :integer, index: false
      t.timestamps
      t.index [ :line_item_id, :dispatch_order_id ], unique: true
    end
  end
end
