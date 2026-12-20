class CreateBanners < ActiveRecord::Migration[8.1]
  def change
    create_table :banners do |t|
      t.string :name, null: false
      t.string :background_color, null: false, default: "#fb7a98"
      t.integer :position, null: false, default: 0
      t.boolean :active, null: false, default: true
      t.timestamps
    end

    add_index :banners, [ :active, :position ]
  end
end
