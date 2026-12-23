# frozen_string_literal: true

# Signs people in to the admin separately from the store: same accounts
# (Spree::User), but a Devise scope of its own, :spree_admin, where the store
# uses :spree_user. Being signed in to one says nothing about the other. See
# "Two sign-ins" in docs/ARCHITECTURE.md.
#
# Prepended to both admins' base controllers and to the admin's sign-in and
# password pages (app/overrides/admin_session.rb).
module AdminAuthentication
  RETURN_TO_KEY = "spree_admin_return_to"

  private

  # What Solidus asks for everywhere in both admins: permissions, the API key
  # their JavaScript uses, "created by".
  def spree_current_user
    current_spree_admin
  end

  # The admin's language, on the login page too. That page is a store
  # controller underneath: without this it took the store's language and saved
  # it in the session as the admin's.
  def config_locale
    Spree::Backend::Config[:locale]
  end

  # solidus_admin's check. Its own sends a signed-out visitor to the store's
  # "unauthorized" page, which has no way in.
  def authenticate_solidus_backend_user!
    redirect_to_admin_login unless spree_current_user
  end

  # The classic admin's.
  def handle_unauthorized_access
    spree_current_user ? super : redirect_to_admin_login
  end

  def redirect_to_admin_login
    store_location
    redirect_to spree.admin_login_path
  end

  # Not Solidus's session key, which the store's sign-in reads: a visit to
  # /admin would send a customer there after signing in to the store.
  def store_location
    return unless request.get? && request.format.html? && !request.xhr? && !request.headers["Turbo-Frame"]

    session[RETURN_TO_KEY] = request.fullpath
  end
end
