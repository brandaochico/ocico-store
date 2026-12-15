class AddCollectionFieldsToSpreeTaxons < ActiveRecord::Migration[8.1]
  # What the admin's Products → Collections screen edits on a Coleções taxon,
  # besides the name, the set code (in `description`) and `released_on`:
  #
  # - country_iso: the ISO code of the country the set was released in, shown
  #   as a flag next to its code. NULL means "Internacional" — the set is out
  #   in both English and Portuguese, and gets the Brazilian and US flags.
  # - sprite_credit_name/_url: who drew the sprite (an Active Storage
  #   attachment, `sprite`), credited under the card on /colecoes.
  #
  # Nullable because, like released_on, they only mean something for the
  # Coleções taxonomy.
  def change
    add_column :spree_taxons, :country_iso, :string, limit: 2
    add_column :spree_taxons, :sprite_credit_name, :string
    add_column :spree_taxons, :sprite_credit_url, :string
  end
end
