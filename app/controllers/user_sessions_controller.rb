# frozen_string_literal: true

class UserSessionsController < Devise::SessionsController
  # This is included in ControllerHelpers::Order.  We just want to call
  # it after someone has successfully logged in.
  after_action :set_current_order, only: :create

  def create
    authenticate_spree_user!

    if spree_user_signed_in?
      respond_to do |format|
        format.html do
          flash[:success] = I18n.t("spree.logged_in_succesfully")
          redirect_back_or_default(after_sign_in_path_for(spree_current_user))
        end
        format.js { render success_json }
      end
    else
      respond_to do |format|
        format.html do
          flash.now[:error] = t("devise.failure.invalid")
          render :new
        end
        format.js do
          render json: { error: t("devise.failure.invalid") },
            status: :unprocessable_entity
        end
      end
    end
  end

  # Leaves nothing of the customer's behind in the session, which stays alive
  # for the admin's sign-in (AdminAuthentication).
  def destroy
    super { session.keys.grep_v(KEPT_ON_SIGN_OUT).each { |key| session.delete(key) } }
  end

  KEPT_ON_SIGN_OUT = /\A(warden\.user\.spree_admin\.|spree_admin_|admin_|session_id\z|_csrf_token\z|flash\z)/
  private_constant :KEPT_ON_SIGN_OUT

  protected

  def translation_scope
    "devise.user_sessions"
  end

  private

  def accurate_title
    I18n.t("spree.login")
  end

  def redirect_back_or_default(default)
    redirect_to(session["spree_user_return_to"] || default)
    session["spree_user_return_to"] = nil
  end

  def success_json
    {
      json: {
        user: spree_current_user,
        ship_address: spree_current_user.ship_address,
        bill_address: spree_current_user.bill_address
      }.to_json
    }
  end
end
