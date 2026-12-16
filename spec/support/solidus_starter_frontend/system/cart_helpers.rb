# frozen_string_literal: true

module SolidusStarterFrontend
  module System
    module CartHelpers
      # Clicks "Adicionar ao carrinho" and waits for the cart page it redirects
      # to. Without the wait, whatever the spec does next — visiting another
      # page, reading the order from the database — raced the request: the
      # order wasn't there yet (or was still in "cart"), and the spec failed
      # only now and then, when the machine was busy.
      def add_to_cart
        click_button "add-to-cart-button"
        expect(page).to have_current_path(cart_path)
      end
    end
  end
end

RSpec.configure do |config|
  config.include SolidusStarterFrontend::System::CartHelpers, type: :system
end
