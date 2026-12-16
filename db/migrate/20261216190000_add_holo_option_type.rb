# frozen_string_literal: true

# The "Holo" option type (the card's holofoil pattern: F, RF, SF, CF), from
# CatalogOptions::HOLOS, shared with the seed. Production seeds only once, so
# it comes in through here. Placed last; its place in the variant tabs' names
# follows the Option Types screen's order, so it's moved there if wanted.
class AddHoloOptionType < ActiveRecord::Migration[8.1]
  class OptionType < ActiveRecord::Base
    self.table_name = "spree_option_types"
  end

  class OptionValue < ActiveRecord::Base
    self.table_name = "spree_option_values"
  end

  def up
    holo = OptionType.find_or_create_by!(name: "holo") do |option_type|
      option_type.presentation = "Holo"
      option_type.position = (OptionType.maximum(:position) || 0) + 1
    end

    CatalogOptions::HOLOS.each_with_index do |(name, presentation), index|
      OptionValue.find_or_create_by!(option_type_id: holo.id, name:) do |value|
        value.presentation = presentation
        value.position = index + 1
      end
    end
  end

  def down
    # The holo option type stays: variants may already use it.
  end
end
