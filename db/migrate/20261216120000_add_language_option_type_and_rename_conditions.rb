# frozen_string_literal: true

# Data, not schema: production only seeds once (on its first db:prepare), so
# option types it needs from now on arrive through a migration.
#
# - Condition codes: LP becomes SP (Slightly Played) and DMG becomes D
#   (owner's call, 2026-12-16). Renamed in place, so existing variants keep
#   their option value. SKUs that spell the old code are left alone — a SKU is
#   an identifier, not a label.
# - "Idioma" (language) is back as an option type: a variant axis with its own
#   price, stock and photos. Origem stays the product-level source for the
#   printing country and import duty (docs/ARCHITECTURE.md, "Data model").
#   Values come from CatalogOptions::LANGUAGES, shared with the seed.
class AddLanguageOptionTypeAndRenameConditions < ActiveRecord::Migration[8.1]
  CONDITION_RENAMES = {
    "lp" => [ "sp", "SP — Levemente Jogada" ],
    "dmg" => [ "d", "D — Danificada" ]
  }.freeze
  OLD_PRESENTATIONS = { "lp" => "LP — Levemente Jogada", "dmg" => "DMG — Danificada" }.freeze

  class OptionType < ActiveRecord::Base
    self.table_name = "spree_option_types"
  end

  class OptionValue < ActiveRecord::Base
    self.table_name = "spree_option_values"
  end

  def up
    if (condition = OptionType.find_by(name: "condition"))
      CONDITION_RENAMES.each do |old_name, (new_name, presentation)|
        OptionValue.where(option_type_id: condition.id, name: old_name)
                   .update_all(name: new_name, presentation:, updated_at: Time.current)
      end
    end

    language = OptionType.find_or_create_by!(name: "language") do |option_type|
      option_type.presentation = "Idioma"
      option_type.position = (OptionType.maximum(:position) || 0) + 1
    end

    CatalogOptions::LANGUAGES.each_with_index do |(name, presentation), index|
      OptionValue.find_or_create_by!(option_type_id: language.id, name:) do |value|
        value.presentation = presentation
        value.position = index + 1
      end
    end
  end

  def down
    if (condition = OptionType.find_by(name: "condition"))
      CONDITION_RENAMES.each do |old_name, (new_name, _)|
        OptionValue.where(option_type_id: condition.id, name: new_name)
                   .update_all(name: old_name, presentation: OLD_PRESENTATIONS.fetch(old_name))
      end
    end
    # The language option type stays: variants may already use it.
  end
end
