# frozen_string_literal: true

SolidusAdmin::Config.configure do |config|
  # The product's page in the store, for the product screen's "view" link:
  # /produtos/<type>/<slug> or /cartas/<slug> (ProductPaths), not the default
  # /products/<slug>, which would only redirect there.
  config.storefront_product_path_proc = ->(product) { ProductPaths.path(product) }
  # Path to the logo used in the admin interface.
  #
  # It needs to be a path to an image file accessible by Sprockets.
  # config.logo_path = "my_own_logo.svg"

  # Add custom folder paths to watch for changes to trigger a cache sweep forcing a
  # regeneration of the importmap.
  # config.importmap_cache_sweepers << Rails.root.join("app/javascript/my_admin_components")

  # If you want to avoid defining menu_item customizations twice while migrating to SolidusAdmin
  # you can import menu_items from the backend by uncommenting the following line,
  # but you will need to
  #
  # Our own entries therefore go on the classic admin's menu, and before this
  # import — solidus_admin copies the list once, here (spree.rb loads after
  # this file, too late).
  #
  # Products → Collections (Spree::Admin::CollectionsController). With no url,
  # both admins resolve the label to spree.admin_collections_path.
  Spree::Backend::Config.menu_items.find { |item| item.label == :products }.children <<
    Spree::BackendConfiguration::MenuItem.new(
      label: :collections,
      condition: -> { can?(:admin, Spree::Taxon) },
      match_path: "/collections"
    )
  # Products → Artists (Spree::Admin::ArtistsController), same way.
  Spree::Backend::Config.menu_items.find { |item| item.label == :products }.children <<
    Spree::BackendConfiguration::MenuItem.new(
      label: :artists,
      condition: -> { can?(:admin, Artist) },
      match_path: "/artists"
    )
  config.import_menu_items_from_backend!

  # Banners (SolidusAdmin::BannersController): solidus_admin's own menu only,
  # right after Products — the classic admin has no banners screen.
  products_position = config.menu_items.find { |item| item[:key] == :products }&.dig(:position) || 1
  config.menu_items << {
    key: :banners,
    route: -> { solidus_admin.banners_path },
    icon: "image-line",
    position: products_position + 0.5,
    match_path: ->(path) { path.start_with?("/admin/banners") }
  }

  # Address form with street number and neighbourhood (Brazilian addresses).
  config.components["ui/forms/address/fieldsets/contact"] = "OcicoAdmin::ContactAddressFieldsetComponent"
  config.components["products/show"] = "OcicoAdmin::ProductShowComponent"
  config.components["banners/index"] = "OcicoAdmin::BannersIndexComponent"
  config.components["banners/new"] = "OcicoAdmin::BannerFormComponent"
  config.components["banners/edit"] = "OcicoAdmin::BannerFormComponent"

  # Add custom paths to importmap files to be loaded.
  # config.importmap_paths << Rails.root.join("config/solidus_admin_importmap.rb")
  #
  # Configure the main navigation.
  # See SolidusAdmin::MenuItem for more details.
  # config.menu_items << {
  #   key: :my_custom_link,
  #   route: :my_custom_link_path,
  #   icon: "solidus_admin/price-tag-3-line.svg",
  #   position: 80,
  #   children: [
  #     {
  #       key: :my_custom_child_link,
  #       route: :my_custom_child_link_path,
  #       position: 10
  #     }
  #   ]
  # }
end
