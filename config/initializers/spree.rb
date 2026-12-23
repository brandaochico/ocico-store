# Configure Solidus Preferences
# See http://docs.solidus.io/Spree/AppConfiguration.html for details

# Solidus version defaults for preferences that are not overridden
Spree.load_defaults "4.7.1"

Spree.config do |config|
  # Core:
  # Default currency for new sites
  config.currency = "BRL"

  # Pre-selected country in address forms.
  config.default_country_iso = "BR"

  # Products per listing page (owner's call, 2026-12-18; Solidus's default
  # is 12). Also leaves the price range (PriceRange) fewer pages to spread
  # its results over.
  config.products_per_page = 48

  # Uncomment to stop tracking inventory levels in the application
  # config.track_inventory_levels = false

  # When set, product caches are only invalidated when they fall below or rise
  # above the inventory_cache_threshold that is set. Default is to invalidate cache on
  # any inventory changes.
  # config.inventory_cache_threshold = 3

  # Configure adapter for attachments on products and taxons (use ActiveStorageAttachment or PaperclipAttachment)
  config.image_attachment_module = "Spree::Image::ActiveStorageAttachment"
  config.taxon_attachment_module = "Spree::Taxon::ActiveStorageAttachment"

  # Every product image is shown whole: scaled to fit inside a square box,
  # aspect ratio kept, nothing cropped ("WxH" = resize_to_fit, see
  # app/overrides/fit_product_image_styles.rb). A portrait card comes out 600px
  # tall and proportionally narrower; the square containers around images show
  # their light background in the leftover space. Display sizes all fit 600
  # (gallery is shown at 600 too, see below); the two thumbnail sizes fit
  # smaller boxes. The owner's rule (2026-11-20) —
  # an earlier version center-cropped to fill the square, which cut the top and
  # bottom off cards.
  #
  # The file format is kept, so a transparent PNG stays transparent.
  #
  # big and full exist because solidus_starter_frontend's views ask for them;
  # without them ImageProcessing errors with "either width or height must be
  # specified".
  #
  # Changing a size here makes new variants on next view; the old ones stay on
  # disk until purged (see "Product images" in docs/ARCHITECTURE.md).
  config.product_image_styles = {
    mini: "120x120",
    small: "300x300",
    product: "600x600",
    large: "600x600",
    big: "600x600",
    full: "600x600",
    # The product page's main image: shown at up to 600px, made at 1200 so it
    # stays sharp on high-density screens (phones, Macs), where 600px would be
    # blown up — the photo is the buyer's only look at a single's condition.
    # Listing and home cards keep :product, many of them on a page.
    gallery: "1200x1200",
    # Only for the product page's hover magnifier, which paints it at its own
    # resolution (product_gallery_controller.js) — never shown whole. Up to
    # the photo's full detail (a card cut out of a 50 MP photo is ~2230px
    # tall); ">" never enlarges, so a smaller photo isn't blown up into blur.
    zoom: "2200x2200>"
  }

  # Uncomment to recalculate cart prices when the cart changes
  # config.recalculate_cart_prices = true

  # Defaults
  # Permission Sets:

  # Uncomment and customize the following line to add custom permission sets
  # to a custom users role:
  # config.roles.assign_permissions :role_name, ['Spree::PermissionSets::CustomPermissionSet']

  # Admin:

  # Custom logo for the admin
  # config.admin_interface_logo = "logo/solidus.svg"

  # Payment gateway credentials can be configured statically here and referenced from
  # the admin. They can also be fully configured from the admin.
  #
  # Please note that the example below requires the `solidus_stripe` ~> 5.0 gem
  # in order to work properly (see https://github.com/solidusio-contrib/solidus_stripe).
  #
  # config.static_model_preferences.add(
  #   'SolidusStripe::PaymentMethod',
  #   'solidus_stripe_env_credentials',
  #   api_key: ENV.fetch('SOLIDUS_STRIPE_API_KEY'),
  #   publishable_key: ENV.fetch('SOLIDUS_STRIPE_PUBLISHABLE_KEY'),
  #   test_mode: ENV.fetch('SOLIDUS_STRIPE_API_KEY').start_with?('sk_test_'),
  #   webhook_endpoint_signing_secret: ENV.fetch('SOLIDUS_STRIPE_WEBHOOK_SIGNING_SECRET')
  # )
end

Spree::Backend::Config.configure do |config|
  config.locale = "en"

  # Uncomment and change the following configuration if you want to add
  # a new menu item:
  #
  # config.menu_items << config.class::MenuItem.new(
  #   label: :my_reports,
  #   icon: 'file-text-o', # see https://fontawesome.com/v4/icons/
  #   url: :my_admin_reports_path,
  #   condition: -> { can?(:admin, MyReports) },
  #   partial: 'spree/admin/shared/my_reports_sub_menu',
  #   match_path: '/reports',
  # )

  # The product's page in the store, for the classic admin's "preview" link:
  # /produtos/<type>/<slug> or /cartas/<slug> (ProductPaths). The default asks
  # Solidus's own engine, which has no storefront routes, so the link was
  # never shown.
  config.frontend_product_path = ->(_template_context, product) { ProductPaths.path(product) }
end

Spree::Api::Config.configure do |config|
  config.requires_authentication = true
end


# Rules for avoiding to store the current path into session for redirects
# When at least one rule is matched, the request path will not be stored
# in session.
# You can add your custom rules by uncommenting this line and changing
# the class name:
#
# Spree::UserLastUrlStorer.rules << 'Spree::UserLastUrlStorer::Rules::AuthenticationRule'

# Orders with an owner are visible only to that owner and to admins, never to
# whoever holds the order's token — see app/models/order_ownership_ability.rb.
Rails.application.config.to_prepare do
  Spree::Ability.register_ability(OrderOwnershipAbility)
end

# Emails the store's inbox when an order's payment is approved — see
# app/subscribers/merchant_order_paid_mailer_subscriber.rb.
Spree::Config.environment.subscribers << "MerchantOrderPaidMailerSubscriber"

# The customer's order confirmation: for Pix, only once it's paid — see
# app/subscribers/order_confirmation_mailer_subscriber.rb.
Spree::Config.environment.subscribers.delete("Spree::OrderConfirmationMailerSubscriber")
Spree::Config.environment.subscribers << "OrderConfirmationMailerSubscriber"
