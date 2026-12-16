# frozen_string_literal: true

# The "set" product property: which collection a product belongs to, picked
# from the "Coleções" taxonomy in the admin (app/overrides/admin_property_value_select.rb)
# and shown as a link to that collection on the product page. Production seeds
# only once, so it comes in through here; db/seeds/catalog.rb creates it too.
class AddSetProperty < ActiveRecord::Migration[8.1]
  class Property < ActiveRecord::Base
    self.table_name = "spree_properties"
  end

  def up
    Property.find_or_create_by!(name: "set") { |property| property.presentation = "Coleção" }
  end

  def down
    # Keeps it: products may already carry values for it.
  end
end
