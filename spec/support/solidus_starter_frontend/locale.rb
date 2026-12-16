# frozen_string_literal: true

# I18n.locale is per thread and nothing resets it between examples: a request
# to the admin (which runs in English) left it at :en, and whichever example
# ran next in the same thread — the refund email's, say — rendered English
# and failed only in some random orders.
RSpec.configure do |config|
  config.after { I18n.locale = I18n.default_locale }
end
