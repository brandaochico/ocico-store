class AddTaxDocumentToSpreeAddresses < ActiveRecord::Migration[8.1]
  def change
    add_column :spree_addresses, :tax_document, :string
  end
end
