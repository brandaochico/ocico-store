# frozen_string_literal: true

# The admin's own sign-in, apart from the store's: see AdminAuthentication.

# config/routes.rb draws these on the :spree_admin scope instead.
Spree::Auth::Config.draw_backend_routes = false

# Signing out of one stays signed in to the other.
Devise.sign_out_all_scopes = false

# Before every other hook: Devise's "remember me" ones read it.
Warden::Manager.prepend_after_set_user { |user, _auth, opts| user.devise_scope = opts[:scope] }
Warden::Manager.prepend_before_logout { |user, _auth, opts| user.devise_scope = opts[:scope] if user }

# solidus_auth_devise hands the visitor's cart to whoever signs in, and drops
# it on sign out. That is for the store: signing in to the admin must not turn
# the customer's cart into the admin's.
cart_hooks = (Warden::Manager._after_set_user + Warden::Manager._before_logout).select do |block, _conditions|
  block.source_location.first.end_with?("solidus_auth_devise-#{SolidusAuthDevise::VERSION}/config/initializers/warden.rb")
end
raise "solidus_auth_devise's Warden hooks changed: review #{__FILE__}" unless cart_hooks.size == 2
cart_hooks.each { |_block, conditions| conditions[:scope] = :spree_user }
