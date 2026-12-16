# frozen_string_literal: true

module SolidusStarterFrontend
  module System
    # The quantity is a "− n +" counter over a hidden field
    # (shared/_quantity_stepper), so it can't be typed into with fill_in.
    module QuantityHelpers
      # Clicks the counter that owns the hidden field `field_id` (e.g.
      # "order_line_items_attributes_0_quantity" in the cart, "quantity" on the
      # product page) until it reads `quantity`. In the cart, reaching 0
      # submits the form on its own.
      def set_quantity(field_id, quantity)
        input = find("##{field_id}", visible: :hidden)
        stepper = input.ancestor(".quantity-stepper")
        delta = quantity - input.value.to_i
        target = delta.positive? ? "increment" : "decrement"

        delta.abs.times do |i|
          stepper.find("button[data-quantity-stepper-target='#{target}']").click
          next if quantity.zero? && i == delta.abs - 1

          expect(stepper).to have_css("[data-quantity-stepper-target='display']",
            exact_text: (quantity - delta + (delta.positive? ? i + 1 : -(i + 1))).to_s)
        end
      end
    end
  end
end

RSpec.configure do |config|
  config.include SolidusStarterFrontend::System::QuantityHelpers, type: :system
end
