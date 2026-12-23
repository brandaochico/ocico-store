# frozen_string_literal: true

# Puts the admin on its own sign-in (AdminAuthentication). The routes are in
# config/routes.rb and the Warden side in config/initializers/admin_session.rb.
module AdminSession
  module Sessions
    # Only accounts with a role get in. A customer's would be signed in to an
    # admin where every page is refused, the login page included.
    def create
      admin = warden.authenticate(scope: :spree_admin)

      if admin&.spree_roles&.exists?
        flash[:success] = I18n.t("spree.logged_in_succesfully")
        redirect_to session.delete(AdminAuthentication::RETURN_TO_KEY) || spree.admin_path
      else
        sign_out(:spree_admin) if admin
        # Or the page below, asking who is signed in, would sign the refused
        # account in again from the same form.
        request.env["devise.allow_params_authentication"] = false
        flash.now[:error] = I18n.t("devise.failure.invalid")
        render :new, status: :unprocessable_content
      end
    end

    private

    def after_sign_out_path_for(_scope)
      spree.admin_login_path
    end
  end

  module Users
    private

    # Changing one's own password ends the session unless it is stored again;
    # Solidus would store it as the store's.
    def sign_in_if_change_own_password
      return unless spree_current_user == @user && @user.password.present?

      bypass_sign_in(@user, scope: :spree_admin)
    end
  end

  ::Spree::Admin::BaseController.prepend AdminAuthentication
  ::SolidusAdmin::BaseController.prepend AdminAuthentication
  ::Spree::Admin::UserSessionsController.prepend AdminAuthentication, Sessions
  ::Spree::Admin::UsersController.prepend Users

  # Recovering a password is about the account, not the session, so these
  # pages stay on the store's scope — but open to someone signed in there.
  ::Spree::Admin::UserPasswordsController.prepend AdminAuthentication
  ::Spree::Admin::UserPasswordsController.skip_before_action :require_no_authentication, raise: false
end
