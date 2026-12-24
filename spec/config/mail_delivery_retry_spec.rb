# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# config/initializers/mail_delivery_retry.rb
RSpec.describe "Mail delivery retries" do
  subject(:deliver) { ActionMailer::MailDeliveryJob.perform_now("RetryProbeMailer", "ping", "deliver_now", args: []) }

  before do
    stub_const("RetryProbeMailer", Class.new(ActionMailer::Base) {
      def ping = mail(to: "cliente@example.com", from: "pedidos@example.com", subject: "s", body: "b")
    })
  end

  it "retries the email later when the SMTP relay can't be reached" do
    allow_any_instance_of(Mail::Message).to receive(:deliver).and_raise(Net::OpenTimeout)

    expect { deliver }.to have_enqueued_job(ActionMailer::MailDeliveryJob)
      .with("RetryProbeMailer", "ping", "deliver_now", args: [])
  end

  it "retries when the relay is busy (4xx)" do
    allow_any_instance_of(Mail::Message).to receive(:deliver).and_raise(Net::SMTPServerBusy, "421 try again later")

    expect { deliver }.to have_enqueued_job(ActionMailer::MailDeliveryJob)
  end

  it "fails at once on an error retrying won't fix" do
    allow_any_instance_of(Mail::Message).to receive(:deliver).and_raise(Net::SMTPAuthenticationError, "535 bad credentials")

    expect { deliver }.to raise_error(Net::SMTPAuthenticationError)
    expect(ActionMailer::MailDeliveryJob).not_to have_been_enqueued
  end
end
