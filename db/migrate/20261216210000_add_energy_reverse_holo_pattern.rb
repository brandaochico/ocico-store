# frozen_string_literal: true

# Energy Reverse joins the "Holo"
# option type (CatalogOptions::HOLOS), last.
# Production seeds only once, so they come in through here.
class AddEnergyReverseHoloPattern < ActiveRecord::Migration[8.1]
  class OptionType < ActiveRecord::Base
    self.table_name = "spree_option_types"
  end

  class OptionValue < ActiveRecord::Base
    self.table_name = "spree_option_values"
  end

  def up
    holo = OptionType.find_by(name: "holo")
    return unless holo

    CatalogOptions::HOLOS.each_with_index do |(name, presentation), index|
      OptionValue.find_or_create_by!(option_type_id: holo.id, name:) do |value|
        value.presentation = presentation
        value.position = index + 1
      end
    end
  end

  def down
    # The values stay: variants may already use them.
  end
end
