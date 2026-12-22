# frozen_string_literal: true

# Checking out a Sacolinha dispatch (Sacolinha::Dispatch) without touching
# the customer's cart.
#
# Solidus has one "current order" per visitor, and its checkout, payment
# callbacks and Stripe's return from 3D Secure all act on it. While a
# dispatch is being checked out (its id in the session, set by
# SacolinhaDispatchesController), the controllers that include this answer
# current_order with the dispatch instead: the checkout
# (CheckoutBaseController) and solidus_stripe's IntentsController
# (app/overrides/solidus_stripe_sacolinha_dispatch.rb). Everything else —
# the cart, its header count, adding to cart — still sees the cart, which
# Solidus never confuses with the dispatch: a dispatch is not
# frontend_viewable, and Solidus looks for (and merges) carts among
# frontend-viewable orders only.
#
# Heading to checkout from the cart forgets the dispatch (CartsController);
# so does completing it.
module SacolinhaDispatchCheckout
  extend ActiveSupport::Concern

  SESSION_KEY = "sacolinha_dispatch"

  def current_order(options = {})
    return @current_order if @current_order

    dispatch = sacolinha_dispatch_in_checkout
    return @current_order = dispatch if dispatch

    super
  end

  private

  def sacolinha_dispatch_in_checkout
    id = sacolinha_dispatch_choice["order_id"]
    return unless id && spree_current_user

    spree_current_user.orders.incomplete.find_by(id:, sacolinha_dispatch: true)
  end

  # What the customer picked on /sacolinha, for the checkout to follow:
  # "order_id", "shipping_method_id", "zipcode".
  def sacolinha_dispatch_choice
    session[SESSION_KEY] || {}
  end

  def start_sacolinha_dispatch(order, shipping_method_id:, zipcode:)
    session[SESSION_KEY] = { "order_id" => order.id, "shipping_method_id" => shipping_method_id.to_i, "zipcode" => zipcode }
  end

  def forget_sacolinha_dispatch
    session.delete(SESSION_KEY)
  end
end
