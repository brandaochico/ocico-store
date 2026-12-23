# frozen_string_literal: true

# Which sign-in a loaded account came from, the store's or the admin's
# (AdminAuthentication). Devise asks the record this (Devise::Mapping) to name
# the "remember me" cookie; going by the class alone it would always answer
# the store's, and "remember me" on the admin would sign in to the store.
# Set by config/initializers/admin_session.rb.
module UserDeviseScope
  attr_writer :devise_scope

  def devise_scope
    @devise_scope || :spree_user
  end

  ::Spree::User.prepend self
end
