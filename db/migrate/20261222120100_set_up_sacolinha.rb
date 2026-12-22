# frozen_string_literal: true

# The "Guardar na Sacolinha" shipping method and the dispatch's hidden line
# item (Sacolinha::Setup). Production seeds only once, so they come in through
# here; a database without the store's zone yet (a fresh one, about to be
# seeded) gets them from the seed instead.
class SetUpSacolinha < ActiveRecord::Migration[8.1]
  def up
    return unless Spree::Zone.exists? && Spree::ShippingCategory.exists?

    Sacolinha::Setup.call
  end

  def down
    # Kept: completed orders may already use the method.
  end
end
