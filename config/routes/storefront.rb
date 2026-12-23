root to: "home#index"

devise_for(:user, {
  class_name: "Spree::User",
  singular: :spree_user,
  controllers: {
    sessions: "user_sessions",
    registrations: "user_registrations",
    passwords: "user_passwords",
    confirmations: "user_confirmations"
  },
  skip: [ :unlocks, :omniauth_callbacks ],
  path_names: { sign_out: "logout" }
})

devise_scope :spree_user do
  get "/login", to: "user_sessions#new", as: :login
  post "/login", to: "user_sessions#create", as: :create_new_session
  match "/logout", to: "user_sessions#destroy", as: :logout, via: Devise.sign_out_via
  get "/signup", to: "user_registrations#new", as: :signup
  post "/signup", to: "user_registrations#create", as: :registration
  get "/password/recover", to: "user_passwords#new", as: :recover_password
  post "/password/recover", to: "user_passwords#create", as: :reset_password
  get "/password/change", to: "user_passwords#edit", as: :edit_password
  put "/password/change", to: "user_passwords#update", as: :update_password
  get "/confirm", to: "user_confirmations#show", as: :confirmation if Spree::Auth::Config[:confirmable]
end

# The account page: the order list and, on its other tab, the form that edits
# the account, which saves to this same address (UsersController).
resource :account, controller: "users", only: [ :show, :update ]

# Products, in Portuguese. A product's page sits under its type —
# /produtos/booster-box/<slug> — or, for a single card, under /cartas/<slug>,
# the singles' own page; product_path picks which (`direct :product` in
# config/routes.rb, ProductPaths). Both answer for any product and redirect to
# its own address, as the old English ones do.
get "/produtos", to: "products#index", as: :products
get "/produtos/:type/:id", to: "products#show", as: :typed_product
get "/cartas", to: "taxons#show", as: :singles, defaults: { singles: true }
get "/cartas/:id", to: "products#show", as: :single_product
get "/products", to: redirect { |_params, request| [ "/produtos", request.query_string.presence ].compact.join("?") }
get "/products/:id", to: "products#show"

resources :autocomplete_results, only: :index

resources :cart_line_items, only: :create

get "/locale/set", to: "locale#set"
post "/locale/set", to: "locale#set", as: :select_locale

resource :checkout_session, only: :new
resource :checkout_guest_session, only: :create

# non-restful checkout stuff
patch "/checkout/update/:state", to: "checkouts#update", as: :update_checkout
get "/checkout/:state", to: "checkouts#edit", as: :checkout_state
get "/checkout", to: "checkouts#edit", as: :checkout

get "/orders/:id/token/:token" => "orders#show", as: :token_order

resources :orders, only: :show do
  resources :coupon_codes, only: :create
end

resource :cart, only: [ :show, :update ] do
  put "empty"
end

# The Sacolinha: held purchases, shipped together for one freight
# (app/models/sacolinha.rb).
get "/sacolinha", to: "sacolinhas#show", as: :sacolinha
get "/sacolinha/frete", to: "sacolinhas#freight", as: :sacolinha_freight
get "/sacolinha/itens/:id", to: "sacolinhas#item", as: :sacolinha_item
post "/sacolinha/envio", to: "sacolinha_dispatches#create", as: :sacolinha_dispatch

# Listed separately from the taxon routes because it is a page about the
# collections themselves, not a product listing filtered by one.
get "/colecoes", to: "collections#index", as: :collections

get "/termos-de-servico", to: "terms#show", as: :terms

# Category listings, under the header's own words — /colecoes/obsidian-flames,
# /produtos/booster-box, /pais/japao (TaxonSections). After the product routes:
# /produtos/<type>/<slug> is a product.
get "/:section/*id", to: "taxons#show", as: :taxon_section,
  constraints: { section: Regexp.union(TaxonSections::ROUTED_PREFIXES) }

# Solidus's generic taxon path: taxonomies without a section above, and old
# links to those with one, which redirect there.
get "/t/*id", to: "taxons#show", as: :nested_taxons

get "/unauthorized", to: "home#unauthorized", as: :unauthorized
get "/cart_link", to: "store#cart_link", as: :cart_link
