# frozen_string_literal: true

module Sacolinha
  # "Guardar na Sacolinha": the shipping method of a purchase that isn't
  # shipped yet. Free, since the freight is paid later, once, by the
  # dispatch that ships it with other held items.
  #
  # Only for customers with an account — the bag lives on /sacolinha, behind
  # the login — and never for a dispatch itself, which is the shipping.
  class HoldCalculator < ::Spree::ShippingCalculator
    preference :currency, :string, default: -> { Spree::Config[:currency] }

    def self.description
      I18n.t("admin.sacolinha.hold_calculator_description")
    end

    def available?(package)
      order = package.shipment&.order
      order.present? && order.user_id.present? && !order.sacolinha_dispatch?
    end

    def compute_package(_package)
      0
    end
  end
end
