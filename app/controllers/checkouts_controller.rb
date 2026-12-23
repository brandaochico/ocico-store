# frozen_string_literal: true

# This is somewhat contrary to standard REST convention since there is not
# actually a Checkout object. There's enough distinct logic specific to
# checkout which has nothing to do with updating an order that this approach
# is warranted.
class CheckoutsController < CheckoutBaseController
  include SacolinhaHoldRequest

  before_action :ensure_valid_state
  before_action :ensure_valid_payment
  before_action :check_registration
  before_action :setup_for_current_state

  # Updates the order and advances to the next state (when possible.)
  def update
    if update_order

      assign_temp_address
      remember_sacolinha_choice

      unless transition_forward
        redirect_on_failure
        return
      end

      if @order.completed?
        finalize_order
      else
        skip_delivery_for_sacolinha
        send_to_next_state
      end

    else
      render :edit
    end
  end

  private

  def update_order
    Spree::OrderUpdateAttributes.new(@order, update_params, request_env: request.headers.env).apply
  end

  def assign_temp_address
    @order.temporary_address = !params[:save_user_address]
  end

  def redirect_on_failure
    flash[:error] = @order.errors.full_messages.join("\n")
    redirect_to(checkout_state_path(@order.state))
  end

  def transition_forward
    if @order.can_complete?
      @order.complete
    else
      @order.next
    end
  end

  # "Guardar na Sacolinha" picked (or another freight) at the delivery step
  # decides it from then on, as if chosen in the cart.
  def remember_sacolinha_choice
    return unless params[:state] == "delivery"

    @order.sacolinha_hold? ? request_sacolinha_hold(@order) : forget_sacolinha_hold
  end

  # The freight was already chosen — "Guardar na Sacolinha" from the cart, or
  # a dispatch's on /sacolinha — so straight on to payment. The delivery step
  # stays reachable from the progress bar. A dispatch whose address ended up
  # at another CEP than the one priced stops there, to show the new prices.
  def skip_delivery_for_sacolinha
    # By name: a checkout without a delivery step has no `delivery?`.
    return unless @order.state == "delivery"

    if @order.sacolinha_dispatch?
      choice = sacolinha_dispatch_choice
      return unless choice["shipping_method_id"] && choice["zipcode"] == Sacolinha.normalize_cep(@order.ship_address&.zipcode)

      @order.next if Sacolinha::RateChoice.shipping_method!(@order, choice["shipping_method_id"])
    elsif sacolinha_hold_requested?
      @order.next if Sacolinha::RateChoice.hold!(@order)
    end
  end

  def finalize_order
    forget_sacolinha_hold
    forget_sacolinha_dispatch if @order.sacolinha_dispatch?
    @current_order = nil
    set_successful_flash_notice
    redirect_to completion_route
  end

  def set_successful_flash_notice
    flash.notice = t("spree.order_processed_successfully")
    flash["order_completed"] = true
  end

  def send_to_next_state
    redirect_to checkout_state_path(@order.state)
  end

  def update_params
    case params[:state].to_sym
    when :address
      massaged_params.require(:order).permit(
        permitted_checkout_address_attributes
      )
    when :delivery
      massaged_params.require(:order).permit(
        permitted_checkout_delivery_attributes
      )
    when :payment
      if @order.covered_by_store_credit?
        massaged_params.fetch(:order, {})
      else
        massaged_params.require(:order)
      end.permit(
        permitted_checkout_payment_attributes
      )
    else
      massaged_params.fetch(:order, {}).permit(
        permitted_checkout_confirm_attributes
      )
    end
  end

  def massaged_params
    massaged_params = params.deep_dup

    move_payment_source_into_payments_attributes(massaged_params)
    move_wallet_payment_source_id_into_payments_attributes(massaged_params)
    # No set_payment_parameters_amount: since solidus_core 4.7.4 the amount is
    # not a permitted parameter, and Solidus sets a new checkout payment to the
    # order's balance itself (Spree::Config.balance_checkout_payment_on_create).

    massaged_params
  end

  def ensure_valid_state
    return if skip_state_validation?
    return if @order.has_checkout_step?(params[:state] || @order.state)

    @order.state = "cart"
    redirect_to checkout_state_path(@order.checkout_steps.first)
  end

  def ensure_valid_payment
    # Fix for https://github.com/spree/spree/issues/4117
    # If confirmation of payment fails, redirect back to payment screen
    return unless params[:state] == "confirm"
    return unless @order.payment_required?

    if @order.payments.valid.empty?
      flash.keep
      redirect_to checkout_state_path("payment")
    end
  end

  def setup_for_current_state
    method_name = :"before_#{@order.state}"
    send(method_name) if respond_to?(method_name, true)
  end

  def before_address
    @order.assign_default_user_addresses
    prefill_outdated_user_addresses
    # If the user has a default address, the previous method call takes care
    # of setting that; but if he doesn't, we need to build an empty one here
    @order.bill_address ||= Spree::Address.build_default
    @order.ship_address ||= Spree::Address.build_default if @order.checkout_steps.include?("delivery")
    prefill_sacolinha_dispatch_cep
  end

  # Solidus ignores saved addresses that are no longer valid, such as those
  # from before the CPF/CNPJ was asked for: start the form from them anyway,
  # so the customer only fills in what's missing. Only to show the form —
  # what's submitted is validated as any address.
  def prefill_outdated_user_addresses
    return unless request.get? && @order.user

    @order.bill_address ||= @order.user.bill_address&.dup
    @order.ship_address ||= @order.user.ship_address&.dup if @order.checkout_steps.include?("delivery")
  end

  # A dispatch ships to the CEP its freight was priced for on /sacolinha:
  # the form starts from it (the CEP lookup fills in the rest) unless the
  # address on file already is there.
  def prefill_sacolinha_dispatch_cep
    zipcode = sacolinha_dispatch_choice["zipcode"]
    return unless request.get? && @order.sacolinha_dispatch? && zipcode
    return if @order.ship_address&.zipcode == zipcode

    @order.ship_address = Spree::Address.build_default(zipcode:)
  end

  def before_delivery
    return if params[:order].present?

    packages = @order.shipments.map(&:to_package)
    @differentiator = Spree::Stock::Differentiator.new(@order, packages)
  end

  def before_payment
    if @order.checkout_steps.include? "delivery"
      packages = @order.shipments.map(&:to_package)
      @differentiator = Spree::Stock::Differentiator.new(@order, packages)
      @differentiator.missing.each do |variant, quantity|
        @order.contents.remove(variant, quantity)
      end
    end

    if spree_current_user && spree_current_user.respond_to?(:wallet)
      @wallet_payment_sources = spree_current_user.wallet.wallet_payment_sources
      @default_wallet_payment_source = @wallet_payment_sources.detect(&:default) ||
                                       @wallet_payment_sources.first
    end
  end

  def order_params
    params.
      fetch(:order, {}).
      permit(:email)
  end

  # HACK: We can't remove `skip_state_validation?` as of now because it is
  # stubbed in some system tests.
  def skip_state_validation?
    false
  end

  # Introduces a registration step whenever the +registration_step+ preference is true.
  def check_registration
    return unless registration_required?

    store_location
    redirect_to new_checkout_session_path
  end

  def registration_required?
    Spree::Auth::Config[:registration_step] &&
      !already_registered?
  end

  def already_registered?
    spree_current_user || guest_authenticated?
  end

  def guest_authenticated?
    current_order&.email.present? &&
      Spree::Config[:allow_guest_checkout]
  end

  # Overrides the equivalent method defined in Spree::Core.  This variation of the method will ensure that users
  # are redirected to the tokenized order url unless authenticated as a registered user.
  def completion_route
    return order_path(@order) if spree_current_user

    token_order_path(@order, @order.guest_token)
  end
end
