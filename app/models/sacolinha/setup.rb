# frozen_string_literal: true

module Sacolinha
  # Creates what the Sacolinha needs in the database; idempotent. Run by the
  # seed (db/seeds/shipping.rb) and by the migration that brought it to
  # existing databases (production seeds only once).
  #
  # - The "Guardar na Sacolinha" shipping method, in every zone and shipping
  #   category the store ships to, so it's offered next to every freight.
  # - The dispatch's line item (see .dispatch_variant).
  module Setup
    HOLD_METHOD_NAME = "Guardar na Sacolinha"
    DISPATCH_SKU = "SACOLINHA-ENVIO"
    DISPATCH_PRODUCT_NAME = "Envio da Sacolinha"

    module_function

    def call
      hold_shipping_method
      dispatch_variant
    end

    def hold_shipping_method
      Sacolinha.hold_shipping_method || Spree::ShippingMethod.create!(
        name: HOLD_METHOD_NAME,
        available_to_users: true,
        zones: Spree::Zone.all.to_a,
        shipping_categories: Spree::ShippingCategory.all.to_a.presence || [ default_shipping_category ],
        calculator: Sacolinha::HoldCalculator.new(preferred_currency: Spree::Config[:currency])
      )
    end

    # Solidus only checks out an order with a line item, and a dispatch sells
    # nothing: the held items were paid for (and their stock taken) by their
    # own orders. So a dispatch carries one line of this hidden, free,
    # untracked product, and its shipment's cost is the freight — quoted for
    # the held items, not for this (MelhorEnvio::Quote). Never available in
    # the store (no available_on).
    def dispatch_variant
      existing = Spree::Variant.find_by(sku: DISPATCH_SKU, is_master: true)
      return existing if existing

      product = Spree::Product.create!(
        name: DISPATCH_PRODUCT_NAME,
        slug: "sacolinha-envio",
        price: 0,
        sku: DISPATCH_SKU,
        available_on: nil,
        shipping_category: Spree::ShippingCategory.first || default_shipping_category
      )
      product.master.update!(track_inventory: false)
      product.master
    end

    def default_shipping_category
      Spree::ShippingCategory.find_or_create_by!(name: "Default")
    end
  end
end
