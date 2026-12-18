# frozen_string_literal: true

# A product's page (config/routes/storefront.rb): a single card at
# /cartas/<slug>, under the singles' own page, and anything else under its
# type, /produtos/<type>/<slug>. Behind product_path/product_url — the
# `direct :product` in config/routes.rb — and the admins' "see it in the
# store" links (config/initializers).
module ProductPaths
  # The type segment for a product filed under no type. Not a reserved word:
  # a "Outros" type would share it, and the product's own slug still tells
  # them apart.
  UNTYPED = "outros"

  module_function

  # The named route and its params: [:single_product, { id: }] or
  # [:typed_product, { type:, id: }]. Takes the product, or — the way
  # Solidus's own code calls product_path — its slug or id, bare or as id:.
  def route(product)
    product = find(product) unless product.is_a?(Spree::Product)
    return [ :typed_product, { type: UNTYPED, id: product.to_s } ] unless product.is_a?(Spree::Product)

    type = type_of(product)
    if type && SinglesCatalog.singles_taxon?(type)
      [ :single_product, { id: product.to_param } ]
    else
      [ :typed_product, { type: type ? TaxonSections.path_for(type) : UNTYPED, id: product.to_param } ]
    end
  end

  # The path alone, for code without a request to take a host from (the
  # admins' links): `direct` helpers build a full URL even for _path.
  def path(product)
    name, params = route(product)
    Rails.application.routes.url_helpers.public_send(:"#{name}_path", **params)
  end

  # The product a slug or id names, discarded ones included (admins see
  # those); the param itself when none does, so the link still goes somewhere
  # that answers 404 rather than raising here.
  def find(param)
    param = param[:id] if param.is_a?(Hash)
    Spree::Product.with_discarded.friendly.find_by_friendly_id(param.to_s) ||
      Spree::Product.with_discarded.find_by(id: param) || param
  end

  # The product's type: its taxon in the Tipo taxonomy. A product has one;
  # with more, the first in the tree wins, so the address never flips.
  def type_of(product)
    types = Spree::Taxonomy.find_by(name: "Tipo") or return
    product.taxons.select { |taxon| taxon.taxonomy_id == types.id && !taxon.root? }.min_by(&:lft)
  end
end
