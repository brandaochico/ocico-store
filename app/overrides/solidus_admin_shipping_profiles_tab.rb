# frozen_string_literal: true

# A "Shipping Profiles" tab after Shipping Methods, Shipping Categories and
# Stock Locations on solidus_admin's Settings → Shipping pages — the ones the
# admin shows by default. The page itself is the classic admin's
# (Spree::Admin::ShippingProfilesController), like the edit pages solidus_admin
# already links to there; app/overrides/admin_shipping_profiles_tab.rb adds
# the same tab on the classic side.
module SolidusAdminShippingProfilesTab
  def tabs
    super + [
      {
        text: ShippingProfile.model_name.human(count: 2),
        href: Spree::Core::Engine.routes.url_helpers.admin_shipping_profiles_path,
        current: false
      }
    ]
  end

  ::SolidusAdmin::Shipping::Component.prepend self
end
