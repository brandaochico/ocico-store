Rails.application.routes.draw do
  # A product is edited on the classic admin's page (solidus_admin's own is an
  # alpha feature, off), so saving it must reach the classic controller too.
  # solidus_admin also routes PATCH and PUT /admin/products/:id, and since 0.5
  # it permits a different list of params: the classic form's option types,
  # categories and measurements were dropped without an error, and so were
  # product properties (their tab saves with PUT, not PATCH). PUT
  # /admin/products/discontinue and /activate are solidus_admin's own listing
  # actions and stay with it.
  classic_product_update = ->(req) {
    (req.patch? || req.put?) && req.path.match?(%r{\A/admin/products/[^/]+\z}) &&
      !req.path.match?(%r{\A/admin/products/(discontinue|activate)\z}) &&
      !SolidusAdmin::Config.enable_alpha_features?
  }
  mount SolidusAdmin::Engine, at: "/admin", constraints: ->(req) {
    req.cookies["solidus_admin"] != "false" &&
    req.params["solidus_admin"] != "false" &&
    !classic_product_update.call(req)
  }
  mount SolidusStripe::Engine, at: "/solidus_stripe"
  post "webhooks/mercado_pago", to: "mercado_pago_webhooks#create", as: :mercado_pago_webhooks
  scope(path: "/") { draw :storefront }
  # product_path/product_url (and link_to product) everywhere — views,
  # controllers, mailers, specs — for the address config/routes/storefront.rb
  # gives a product. Here because `direct` can't go inside a scope.
  direct(:product) do |product, options|
    name, params = ProductPaths.route(product)
    public_send(:"#{name}_url", **params, **options)
  end
  # This line mounts Solidus's routes at the root of your application.
  #
  # Unless you manually picked only a subset of Solidus components, this will mount routes for:
  #   - solidus_backend
  #   - solidus_api
  # This means, any requests to URLs such as /admin/products, will go to Spree::Admin::ProductsController.
  #
  # If you are using the Starter Frontend as your frontend, be aware that all the storefront routes are defined
  # separately in this file and are not part of the Solidus::Core::Engine engine.
  #
  # If you would like to change where this engine is mounted, simply change the :at option to something different.
  # We ask that you don't use the :as option here, as Solidus relies on it being the default of "spree"
  mount Spree::Core::Engine, at: "/"

  # Classic-admin screens of our own, under Solidus's /admin (they reuse its
  # ResourceController, layout and permissions, so they live in its engine).
  Spree::Core::Engine.routes.draw do
    namespace :admin do
      # The admin's sign-in, on a Devise scope of its own (AdminAuthentication).
      # solidus_auth_devise's routes, under the same names, are turned off in
      # config/initializers/admin_session.rb.
      devise_for :spree_admin, class_name: "Spree::User", singular: :spree_admin, skip: :all, router_name: :spree

      devise_scope :spree_admin do
        get "/authorization_failure", to: "user_sessions#authorization_failure", as: :unauthorized
        get "/login", to: "user_sessions#new", as: :login
        post "/login", to: "user_sessions#create", as: :create_new_session
        match "/logout", to: "user_sessions#destroy", as: :logout, via: Devise.sign_out_via
      end

      devise_scope :spree_user do
        get "/password/recover", to: "user_passwords#new", as: :recover_password
        post "/password/recover", to: "user_passwords#create", as: :reset_password
        get "/password/change", to: "user_passwords#edit", as: :edit_password
        put "/password/change", to: "user_passwords#update", as: :update_password
      end

      resources :shipping_profiles, except: :show
      resources :collections, except: :show
      resources :artists, except: :show
    end
  end
  # solidus_admin screens of our own (SolidusAdmin::BannersController), in its
  # engine like its own. `delete :destroy` on the collection is the list's
  # batch delete, as solidus_admin's admin_resources draws it.
  SolidusAdmin::Engine.routes.draw do
    resources :banners, except: :show do
      collection do
        patch :positions
        delete :destroy
      end
    end
  end
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
end
