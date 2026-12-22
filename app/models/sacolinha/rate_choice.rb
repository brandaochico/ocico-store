# frozen_string_literal: true

module Sacolinha
  # Selects, on every shipment of an order at the delivery step, the rate the
  # customer already chose elsewhere — "Guardar na Sacolinha" from the cart's
  # button, or a dispatch's freight from /sacolinha — so checkout can go
  # straight on to payment. False, changing nothing, when some shipment isn't
  # offered it: then the customer picks at the delivery step.
  module RateChoice
    module_function

    def apply!(order, &matches)
      rates = order.shipments.map { |shipment| shipment.shipping_rates.detect(&matches) }
      return false if rates.empty? || rates.any?(&:nil?)

      order.shipments.zip(rates).each do |shipment, rate|
        shipment.selected_shipping_rate_id = rate.id
      end
      order.recalculate
      true
    end

    def hold!(order)
      apply!(order) { |rate| Sacolinha.hold_method?(rate.shipping_method) }
    end

    def shipping_method!(order, shipping_method_id)
      apply!(order) { |rate| rate.shipping_method_id == shipping_method_id.to_i }
    end
  end
end
