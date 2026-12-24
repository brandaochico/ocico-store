# frozen_string_literal: true

require "net/smtp"

# Every email goes out from ActionMailer::MailDeliveryJob (deliver_later),
# which Rails runs once: a single network hiccup on the way to the SMTP relay
# failed the job for good and the email was never sent. 2026-12-24: a Pix
# order's confirmation and the store's paid email both died on one
# Net::OpenTimeout to Brevo, and the customer got only Mercado Pago's receipt.
#
# Transient failures — the relay unreachable, slow, or answering 4xx — are
# retried for about four hours. Anything else (bad credentials, a rejected
# address) still fails at once and stays in Solid Queue's failed executions.
ActiveSupport.on_load(:action_mailer) do
  ActionMailer::MailDeliveryJob.retry_on(
    Net::OpenTimeout, Net::ReadTimeout, Net::SMTPServerBusy,
    Errno::ECONNREFUSED, Errno::ECONNRESET, Errno::ETIMEDOUT, Errno::EHOSTUNREACH, SocketError,
    wait: :polynomially_longer, attempts: 10
  )
end
