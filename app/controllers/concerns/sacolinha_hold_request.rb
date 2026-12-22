# frozen_string_literal: true

# "Adicionar itens à Sacolinha" in the cart: the customer asked to hold this
# order rather than ship it. Remembered for the session, per order, so the
# checkout can skip the freight step (it picks "Guardar na Sacolinha" itself,
# Sacolinha::RateChoice) and ask for the billing address only. The checkout's own
# button, or picking a freight at the delivery step, forgets it.
module SacolinhaHoldRequest
  extend ActiveSupport::Concern

  SESSION_KEY = :sacolinha_hold_order_id

  included do
    helper_method :sacolinha_hold_requested?
  end

  private

  def sacolinha_hold_requested?(order = @order)
    order.present? && order.id.present? && session[SESSION_KEY] == order.id
  end

  def request_sacolinha_hold(order)
    session[SESSION_KEY] = order.id
  end

  def forget_sacolinha_hold
    session.delete(SESSION_KEY)
  end
end
