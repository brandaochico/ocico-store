source "https://rubygems.org"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1.4"
# The modern asset pipeline for Rails [https://github.com/rails/propshaft]
gem "propshaft"
# Use postgresql as the database for Active Record
gem "pg", "~> 1.1"
# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"
# Use JavaScript with ESM import maps [https://github.com/rails/importmap-rails]
gem "importmap-rails"
# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails"
# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails"
# Use Tailwind CSS [https://github.com/rails/tailwindcss-rails]
# Pinned to 3.x: solidus_starter_frontend's install generator targets the v3
# JS-config Tailwind pipeline, not v4's CSS-first config.
gem "tailwindcss-rails", "~> 3.0"
# Build JSON APIs with ease [https://github.com/rails/jbuilder]
gem "jbuilder"

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
# gem "bcrypt", "~> 3.1.7"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[ windows jruby ]

# Use the database-backed adapters for Rails.cache, Active Job, and Action Cable
gem "solid_cache"
gem "solid_queue"
gem "solid_cable"

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Deploy this application anywhere as a Docker container [https://kamal-deploy.org]
gem "kamal", require: false

# Add HTTP asset caching/compression and X-Sendfile acceleration to Puma [https://github.com/basecamp/thruster/]
gem "thruster", require: false

# Use Active Storage variants [https://guides.rubyonrails.org/active_storage_overview.html#transforming-images]
# 2.0.3+: earlier versions could run code or shell commands through operation
# names (GHSA-jm85-wxjw-3vv5, GHSA-v99p-m5vm-fqqc).
gem "image_processing", "~> 2.0", ">= 2.0.3"
# libvips bindings. image_processing 2.x no longer depends on them, and the app
# uses Vips directly too (Collections::SpriteOutline).
gem "ruby-vips", "~> 2.2"

# Locale data (date/time/number formats) Rails itself doesn't ship — without
# this, `l(date, format: :long)` silently renders in English even though
# pt-BR is the only active locale. See config/locales/pt-BR/general.yml.
gem "rails-i18n"

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"

  # Audits gems for known security defects (use config/bundler-audit.yml to ignore issues)
  gem "bundler-audit", require: false

  # Static analysis for security vulnerabilities [https://brakemanscanner.org/]
  gem "brakeman", require: false

  # Omakase Ruby styling [https://github.com/rails/rubocop-rails-omakase/]
  gem "rubocop-rails-omakase", require: false
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console"
end

gem "solidus", "~> 4.7"

gem "solidus_auth_devise", "~> 2.6"
gem "responders"
gem "solidus_support", ">= 0.12.0"
gem "view_component", "~> 3.0"

group :test do
  gem "capybara"
  gem "selenium-webdriver"
  gem "capybara-screenshot", "~> 1.0"
  gem "database_cleaner", "~> 2.0"
  gem "webmock"
end

group :development, :test do
  gem "rspec-rails"
  gem "rails-controller-testing", "~> 1.0.5"
  gem "rspec-activemodel-mocks", "~> 1.3.0"
  gem "factory_bot", ">= 4.8"
  gem "factory_bot_rails"
  gem "ffaker", "~> 2.13"
  gem "rubocop", "~> 1.0"
  gem "rubocop-performance", "~> 1.5"
  gem "rubocop-rails", "~> 2.3"
  gem "rubocop-rspec", "~> 3.0"
end

gem "solidus_admin", ">= 0.2"

# Stripe payments (Payment Intents). Pinned to a main-branch SHA, not the
# released 5.0.2: that release predates Rails 8 / Solidus 4.7, while main is
# actively maintained and CI-tested against Solidus v4.7 + Ruby 3.4.
gem "solidus_stripe", github: "solidusio/solidus_stripe", ref: "cdf1784a89e8e54f004c1ef9961306306cb9e595"
