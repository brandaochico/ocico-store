# frozen_string_literal: true

require 'selenium/webdriver'
require 'capybara/rspec'
require 'capybara-screenshot/rspec'
require 'spree/testing_support/capybara_ext'

Capybara.default_max_wait_time = 10

RSpec.configure do |config|
  config.before(:each, type: :system) do
    driven_by((ENV['CAPYBARA_DRIVER'] || :rack_test).to_sym)
  end

  config.before(:each, type: :system, js: true) do |example|
    screen_size = example.metadata[:screen_size] || [ 1800, 1400 ]
    driven_by(:selenium, using: :headless_chrome, screen_size: screen_size) do |capabilities|
      capabilities.add_argument("--disable-search-engine-choice-screen")

      # Selenium picks whichever Chrome it finds first, which fails with
      # "session not created: This version of ChromeDriver only supports Chrome
      # version N" when the machine has a chromedriver newer than its Chrome.
      # CI has a matched pair and needs nothing; set CHROME_BIN locally to point
      # at the build your chromedriver actually supports (e.g. /usr/bin/chromium).
      capabilities.binary = ENV["CHROME_BIN"] if ENV["CHROME_BIN"].present?
    end
  end
end

Capybara.register_driver :selenium_chrome_headless_docker_friendly do |app|
  browser_options = ::Selenium::WebDriver::Chrome::Options.new
  browser_options.args << '--headless'
  browser_options.args << '--disable-gpu'
  browser_options.args << '--disable-search-engine-choice-screen'
  # Sandbox cannot be used inside unprivileged Docker container
  browser_options.args << '--no-sandbox'
  Capybara::Selenium::Driver.new(app, browser: :chrome, options: browser_options)
end

# Chromedriver sometimes reports an element left over from a page Turbo just
# replaced as an "unknown error: ... Node with given id does not belong to the
# document" instead of a stale element reference. Capybara retries the latter
# (the element is looked up again until the wait runs out) but gave up on the
# former at once: the cart's quantity-promotion spec failed that way, once,
# while checking a node's visibility right after a cart update re-rendered the
# page (2026-12-22). Treated as the stale reference it is.
module RetryDetachedChromeNodes
  DETACHED_NODE = "does not belong to the document"

  def catch_error?(error, errors = nil)
    super || (error.is_a?(::Selenium::WebDriver::Error::UnknownError) && error.message.include?(DETACHED_NODE))
  end
end
Capybara::Node::Base.prepend(RetryDetachedChromeNodes)
