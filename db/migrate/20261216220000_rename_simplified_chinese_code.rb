# frozen_string_literal: true

# Simplified Chinese's code goes from ZHS to CHN (owner's call, 2026-12-16).
# Renamed in place, so variants already in Simplified Chinese keep it and
# their tab reads "CHN". SKUs that spell the old code are left alone.
class RenameSimplifiedChineseCode < ActiveRecord::Migration[8.1]
  class OptionType < ActiveRecord::Base
    self.table_name = "spree_option_types"
  end

  class OptionValue < ActiveRecord::Base
    self.table_name = "spree_option_values"
  end

  def up
    rename("zhs", "chn")
  end

  def down
    rename("chn", "zhs")
  end

  private

  def rename(from, to)
    language = OptionType.find_by(name: "language")
    return unless language

    values = OptionValue.where(option_type_id: language.id, name: from)
    value_ids = values.pluck(:id)
    values.update_all(name: to, updated_at: Time.current)

    # update_all runs no touch: the products' cached pages would keep "ZHS".
    execute <<~SQL.squish if value_ids.any?
      UPDATE spree_products SET updated_at = NOW()
      WHERE id IN (
        SELECT spree_variants.product_id FROM spree_variants
        JOIN spree_option_values_variants ON spree_option_values_variants.variant_id = spree_variants.id
        WHERE spree_option_values_variants.option_value_id IN (#{value_ids.join(",")})
      )
    SQL
  end
end
