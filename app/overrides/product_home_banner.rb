# frozen_string_literal: true

# The "Show on banner" flag (spree_products.show_on_banner): which products
# the home page banner rotates through, picked by the owner in either admin
# and read by HomeController (`on_banner`).
#
# The classic admin filters product params through Solidus's permitted
# attributes, so the flag must be on that list; solidus_admin permits all.
# Its checkbox is added to each admin's product form by
# app/overrides/admin_product_banner_field.rb (classic, Deface) and
# OcicoAdmin::ProductShowComponent (solidus_admin).
module ProductHomeBanner
  def self.prepended(base)
    base.scope :on_banner, -> { where(show_on_banner: true) }
  end

  ::Spree::PermittedAttributes.product_attributes << :show_on_banner
  ::Spree::Product.prepend self
end
