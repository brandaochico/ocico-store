# frozen_string_literal: true

# The "Stamp" option type (a stamp printed on the card: Holiday Calendar,
# Pre-Release, League), from CatalogOptions::STAMPS, shared with the seed.
# Production seeds only once, so it comes in through here. Placed last, like
# Holo; more values are added in the admin's Option Types screen.
class AddStampOptionType < ActiveRecord::Migration[8.1]
  class OptionType < ActiveRecord::Base
    self.table_name = "spree_option_types"
  end

  class OptionValue < ActiveRecord::Base
    self.table_name = "spree_option_values"
  end

  def up
    stamp = OptionType.find_or_create_by!(name: "stamp") do |option_type|
      option_type.presentation = "Stamp"
      option_type.position = (OptionType.maximum(:position) || 0) + 1
    end

    CatalogOptions::STAMPS.each_with_index do |(name, presentation), index|
      OptionValue.find_or_create_by!(option_type_id: stamp.id, name:) do |value|
        value.presentation = presentation
        value.position = index + 1
      end
    end
  end

  def down
    # The stamp option type stays: variants may already use it.
  end
end
