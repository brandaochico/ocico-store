# frozen_string_literal: true

module Sacolinha
  # Solidus pre-selects the cheapest shipping rate, which would always be the
  # free "Guardar na Sacolinha": a customer who didn't read it would end up
  # with a purchase that isn't shipped. Holding has to be chosen, so the
  # default is the cheapest actual freight (Sacolinha::RateChoice picks the hold rate
  # itself when the customer asked for it in the cart).
  class ShippingRateSelector < ::Spree::Stock::ShippingRateSelector
    def find_default
      freight = shipping_rates.reject { |rate| Sacolinha.hold_method?(rate.shipping_method) }
      (freight.presence || shipping_rates).min_by(&:cost)
    end
  end
end
