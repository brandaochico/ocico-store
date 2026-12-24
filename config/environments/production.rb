require "active_support/core_ext/integer/time"

Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Code is not reloaded between requests.
  config.enable_reloading = false

  # Eager load code on boot for better performance and memory savings (ignored by Rake tasks).
  config.eager_load = true

  # Full error reports are disabled.
  config.consider_all_requests_local = false

  # Turn on fragment caching in view templates.
  config.action_controller.perform_caching = true

  # Cache assets for far-future expiry since they are all digest stamped.
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  # config.asset_host = "http://assets.example.com"

  # Store uploaded files on the local file system (see config/storage.yml for options).
  config.active_storage.service = :local

  # kamal-proxy terminates TLS and forwards plain HTTP to the container.
  config.assume_ssl = true

  # Force all access to the app over SSL, use Strict-Transport-Security, and use secure cookies.
  config.force_ssl = true

  # Skip http-to-https redirect for the default health check endpoint.
  config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  # Log to STDOUT with the current request id as a default log tag.
  config.log_tags = [ :request_id ]
  config.logger   = ActiveSupport::TaggedLogging.logger(STDOUT)

  # Change to "debug" to log everything (including potentially personally-identifiable information!).
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  # Prevent health checks from clogging up the logs.
  config.silence_healthcheck_path = "/up"

  # Don't log any deprecations.
  config.active_support.report_deprecations = false

  # Replace the default in-process memory cache store with a durable alternative.
  config.cache_store = :solid_cache_store

  # Replace the default in-process and non-durable queuing backend for Active Job.
  config.active_job.queue_adapter = :solid_queue
  config.solid_queue.connects_to = { database: { writing: :queue } }

  # Canonical host (APP_HOST in config/deploy.yml), used for links in emails.
  app_host = ENV.fetch("APP_HOST", "ocico.store")
  config.action_mailer.default_url_options = { host: app_host, protocol: "https" }

  # Transactional email goes through an SMTP relay (Brevo, Resend, ...),
  # configured under `smtp:` in the encrypted credentials:
  #
  #   smtp:
  #     address: smtp-relay.brevo.com
  #     port: 587
  #     user_name: ...
  #     password: ...
  #
  # Mail is sent from jobs, so a delivery error fails the job and leaves it in
  # Solid Queue's failed executions rather than vanishing (network errors are
  # retried first — config/initializers/mail_delivery_retry.rb). Until the relay is
  # set up nothing is sent (the log still says "Delivered mail", but no mail
  # leaves the server) — the store runs, it just can't email anyone yet.
  if (smtp = Rails.application.credentials.smtp)
    config.action_mailer.delivery_method = :smtp
    config.action_mailer.raise_delivery_errors = true
    config.action_mailer.smtp_settings = {
      address: smtp.fetch(:address),
      port: smtp.fetch(:port, 587),
      user_name: smtp.fetch(:user_name),
      password: smtp.fetch(:password),
      authentication: :plain,
      enable_starttls_auto: true
    }
  else
    config.action_mailer.perform_deliveries = false
  end

  # No config.i18n.fallbacks here: config/application.rb sets pt-BR to fall back
  # to English. Rails's generated `true` replaced that with "fall back to the
  # default locale", pt-BR itself, so a string or date format only Solidus's
  # English has was missing in production alone (a 500 on the admin's order page).

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false

  # Only use :id for inspections in production.
  config.active_record.attributes_for_inspect = [ :id ]

  # Enable DNS rebinding protection and other `Host` header attacks.
  config.hosts = [ app_host, "www.#{app_host}" ]

  # Skip DNS rebinding protection for the default health check endpoint, which
  # kamal-proxy calls by container IP.
  config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
end
