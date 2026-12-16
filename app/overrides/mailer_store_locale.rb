# frozen_string_literal: true

# Every email goes out in the store's language (pt-BR, I18n.default_locale),
# whoever triggered it. Both admins run in English, and an email queued with
# deliver_later is rendered in the locale of the request that queued it
# (Active Job carries I18n.locale along): a refund or a shipment marked as
# sent in the admin mailed the customer English text with missing
# translations.
#
# Registered by name, so the second load of app/overrides (Zeitwerk and
# Deface's loader) doesn't add it twice.
module MailerStoreLocale
  def self.prepended(base)
    base.around_action :in_store_locale
  end

  private

  def in_store_locale(&block)
    I18n.with_locale(I18n.default_locale, &block)
  end

  ::Spree::BaseMailer.prepend self
  ::ApplicationMailer.prepend self
end
