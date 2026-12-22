# frozen_string_literal: true

namespace :sacolinha do
  # Production runs Sacolinha::ExpiryJob every morning (config/recurring.yml);
  # development has no recurring jobs, so this runs it by hand. Its emails are
  # sent inline: with the async adapter, this one-off process would exit
  # before delivering them.
  desc "Send the Sacolinha's 7-day reminders and expire what's past 45 days, right now"
  task expire: :environment do
    ActiveJob::Base.queue_adapter = :inline
    Sacolinha::Expiry.run
    puts "Sacolinha reminders and expiries done." # rubocop:disable Rails/Output
  end
end
