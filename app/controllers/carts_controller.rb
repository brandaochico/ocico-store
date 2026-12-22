# frozen_string_literal: true

class CartsController < StoreController
  include SacolinhaHoldRequest

  helper "spree/products", "orders"

  respond_to :html

  before_action :assign_order, only: :update
  # note: do not lock the #show action because that's where we redirect when we fail to acquire a lock
  around_action :lock_order, only: :update

  # Shows the current incomplete order from the session
  def show
    @order = current_order(build_order_if_necessary: true)
    authorize! :edit, @order, cookies.signed[:guest_token]
    if params[:id] && @order.number != params[:id]
      flash[:error] = t("spree.cannot_edit_orders")
      redirect_to cart_path
    end
  end

  def update
    authorize! :update, @order, cookies.signed[:guest_token]
    if @order.contents.update_cart(order_params)
      # "Adicionar itens à Sacolinha": the bag lives in the customer's account.
      return redirect_to_login_for_sacolinha if params.key?(:sacolinha) && !spree_current_user

      to_checkout = params.key?(:checkout) || params.key?(:sacolinha)
      @order.next if to_checkout && @order.cart?
      if params.key?(:sacolinha)
        request_sacolinha_hold(@order)
      elsif params.key?(:checkout)
        forget_sacolinha_hold
      end
      # Checking out the cart, not a Sacolinha dispatch left half-way.
      session.delete(SacolinhaDispatchCheckout::SESSION_KEY) if to_checkout

      respond_to do |format|
        format.html do
          if to_checkout
            redirect_to checkout_state_path(@order.checkout_steps.first)
          else
            redirect_to cart_path
          end
        end
      end
    else
      render action: :show
    end
  end

  def empty
    if @order = current_order
      authorize! :update, @order, cookies.signed[:guest_token]
      @order.empty!
    end

    redirect_to cart_path
  end

  private

  def redirect_to_login_for_sacolinha
    session["spree_user_return_to"] = cart_path
    flash[:notice] = t("storefront.cart.sacolinha_login")
    redirect_to login_path
  end

  def accurate_title
    t("spree.shopping_cart")
  end

  def order_params
    if params[:order]
      params[:order].permit(*permitted_order_attributes)
    else
      {}
    end
  end

  def assign_order
    @order = current_order
    unless @order
      flash[:error] = t("spree.order_not_found")
      redirect_to(root_path) && return
    end
  end
end
