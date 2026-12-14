class CreateShippingProfiles < ActiveRecord::Migration[8.1]
  def change
    create_table :shipping_profiles do |t|
      t.string :name, null: false
      # Same units and precision as spree_variants': kg and cm.
      t.decimal :weight, precision: 8, scale: 2, null: false
      t.decimal :height, precision: 8, scale: 2, null: false
      t.decimal :width, precision: 8, scale: 2, null: false
      t.decimal :depth, precision: 8, scale: 2, null: false
      t.timestamps
    end
    add_index :shipping_profiles, "lower(name)", unique: true
  end
end
