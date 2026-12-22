# frozen_string_literal: true

# Stripe's return from the card confirmation (3D Secure included) completes
# "the current order" — during a Sacolinha dispatch's checkout, the dispatch,
# not the cart. See app/controllers/concerns/sacolinha_dispatch_checkout.rb.
module SolidusStripeSacolinhaDispatch
  ::SolidusStripe::IntentsController.include ::SacolinhaDispatchCheckout unless
    ::SolidusStripe::IntentsController.include?(::SacolinhaDispatchCheckout)
end
