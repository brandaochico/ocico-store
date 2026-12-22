# frozen_string_literal: true

module Sacolinha
  # Puts an order in checkout on "Guardar na Sacolinha", as the customer who
  # pressed "Adicionar itens à Sacolinha" in the cart asked: every shipment
  # gets the hold rate. False (and nothing changes) when some shipment isn't
  # offered it — then the customer picks at the delivery step.
  module Hold
    module_function

    def select!(order)
      rates = order.shipments.map do |shipment|
        shipment.shipping_rates.detect { |rate| Sacolinha.hold_method?(rate.shipping_method) }
      end
      return false if rates.empty? || rates.any?(&:nil?)

      order.shipments.zip(rates).each do |shipment, rate|
        shipment.selected_shipping_rate_id = rate.id
      end
      order.recalculate
      true
    end
  end
end
