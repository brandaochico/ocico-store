# frozen_string_literal: true

# The product properties whose value is picked from a list in the admin
# rather than typed (app/overrides/admin_property_value_select.rb), each with
# where its list comes from, alphabetically.
module PropertyChoices
  SOURCES = {
    SetProperty::NAME => -> { SetProperty.collection_names },
    Artist::PROPERTY_NAME => -> { Artist.names }
  }.freeze

  # { property name => its choices }
  def self.all
    SOURCES.transform_values(&:call)
  end
end
