# frozen_string_literal: true

# The customer's account page (/account): one page with two tabs, the order
# list and the form that edits the account's e-mail and password
# (users/show, tabs_controller.js). The form saves to this same address.
class UsersController < StoreController
  skip_before_action :set_current_order, only: :show, raise: false

  include Taxonomies

  # ?aba=editar opens the page on the form; the order list is the default.
  # tabs_controller.js keeps the address in step as the tabs are switched.
  EDIT_TAB = "editar"

  def show
    load_object
    load_orders
    @tab = params[:aba] == EDIT_TAB ? :edit : :orders
  end

  def update
    load_object
    if @user.update(user_params)
      spree_current_user.reload
      redirect_url = account_url(aba: EDIT_TAB)

      if params[:user][:password].present?
        # this logic needed b/c devise wants to log us out after password changes
        if Spree::Auth::Config[:signout_after_password_change]
          redirect_url = login_url
        else
          bypass_sign_in(@user)
        end
      end
      redirect_to redirect_url, notice: I18n.t("spree.account_updated")
    else
      load_orders
      @tab = :edit
      render :show, status: :unprocessable_content
    end
  end

  private

  def user_params
    params.require(:user).permit(Spree::PermittedAttributes.user_attributes | [ :email ])
  end

  def load_object
    @user ||= Spree::User.find_by(id: spree_current_user&.id)
    authorize! params[:action].to_sym, @user
  end

  def load_orders
    @orders = @user.orders.complete.order("completed_at desc")
    # Purchases with items still in the Sacolinha, marked so in the list.
    @sacolinha_order_ids = Sacolinha::Bag.new(@user).groups.map { |group| group.order.id }
  end

  def accurate_title
    I18n.t("spree.my_account")
  end
end
