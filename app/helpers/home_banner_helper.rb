# frozen_string_literal: true

# The home page's top banner. Its art shows Pokémon trademarks, so like the
# collection sprites it's git-ignored and shipped from the workstation
# (script/workstation/pack): a clone or CI without it gets no banner, rather
# than a Propshaft missing-asset error.
module HomeBannerHelper
  DESKTOP = "banners/home-desktop.webp"

  # A plain file check: Rails.application.assets is Sprockets here (the
  # legacy admin's pipeline), not the storefront's Propshaft.
  def self.desktop_path
    DESKTOP if Rails.root.join("app/assets/images", DESKTOP).file?
  end

  def home_banner_desktop = HomeBannerHelper.desktop_path
end
