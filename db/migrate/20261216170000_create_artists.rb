# frozen_string_literal: true

# The Artist table, started with the owner's favourite illustrators
# (FavoriteArtists), and the "artist" product property whose value is picked
# from it. Production seeds only once, so both come in through here;
# db/seeds/catalog.rb creates them too.
class CreateArtists < ActiveRecord::Migration[8.1]
  class Artist < ActiveRecord::Base
    self.table_name = "artists"
  end

  class Property < ActiveRecord::Base
    self.table_name = "spree_properties"
  end

  def up
    create_table :artists do |t|
      t.string :name, null: false
      t.timestamps
    end
    add_index :artists, "lower(name)", unique: true

    Artist.reset_column_information
    FavoriteArtists::NAMES.each { |name| Artist.create!(name:) }
    Property.find_or_create_by!(name: "artist") { |property| property.presentation = "Artista" }
  end

  def down
    drop_table :artists
    # Keeps the property: products may already carry values for it.
  end
end
