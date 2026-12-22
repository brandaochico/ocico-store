# frozen_string_literal: true

module Sacolinha
  # Once a day (config/recurring.yml): the reminder a week before a held
  # purchase's 45 days are up, and returning to stock (and refunding) what's
  # still held once they are. See Sacolinha::Expiry.
  class ExpiryJob < ApplicationJob
    queue_as :default

    def perform
      Sacolinha::Expiry.run
    end
  end
end
