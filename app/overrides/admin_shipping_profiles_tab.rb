# frozen_string_literal: true

# A "Shipping Profiles" tab next to Shipping Methods, Shipping Categories and
# Stock Locations in the classic admin's Settings → Shipping
# (Spree::Admin::ShippingProfilesController).
module AdminShippingProfilesTab
  Deface::Override.new(
    virtual_path: "spree/admin/shared/_shipping_tabs",
    name: "admin_shipping_profiles_tab",
    insert_bottom: "[data-hook='admin_settings_shipping_tabs']",
    text: <<~ERB
      <% if can?(:show, ShippingProfile) %>
        <%= settings_tab_item plural_resource_name(ShippingProfile), spree.admin_shipping_profiles_path %>
      <% end %>
    ERB
  )
end
