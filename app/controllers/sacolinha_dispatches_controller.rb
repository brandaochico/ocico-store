# frozen_string_literal: true

# "Ir para o pagamento" on /sacolinha: turns the picked items, CEP and
# freight into a dispatch order (Sacolinha::Dispatch) and hands it to the
# checkout, which then checks it out instead of the cart
# (SacolinhaDispatchCheckout).
class SacolinhaDispatchesController < StoreController
  include SacolinhaDispatchCheckout

  before_action :require_login

  def create
    line_items = Sacolinha::Bag.new(spree_current_user).available_line_items(params[:line_item_ids].to_s.split(","))
    zipcode = Sacolinha.normalize_cep(params[:zipcode])
    shipping_method = Spree::ShippingMethod.find_by(id: params[:shipping_method_id])

    unless line_items && zipcode && shipping_method && !Sacolinha.hold_method?(shipping_method)
      flash[:error] = t("checkout.sacolinha.items_unavailable")
      return redirect_to sacolinha_path
    end

    order = Sacolinha::Dispatch.prepare!(
      user: spree_current_user, line_items:, store: current_store,
      currency: current_pricing_options.currency, reuse: sacolinha_dispatch_in_checkout
    )
    start_sacolinha_dispatch(order, shipping_method_id: shipping_method.id, zipcode:)
    redirect_to checkout_state_path(order.state)
  end

  private

  def require_login
    return if spree_current_user

    flash[:notice] = t("storefront.sacolinha.login")
    redirect_to login_path
  end
end
