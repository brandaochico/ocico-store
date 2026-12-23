# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe "The order page's buttons", type: :system, js: true, screen_size: [ 500, 900 ] do
  include Devise::Test::IntegrationHelpers

  it "don't overlap on a phone" do
    create(:store)
    order = create(:completed_order_with_totals)
    sign_in(order.user, scope: :spree_user)

    visit order_path(order)

    store, account = page.all(".order-page__actions a", count: 2).map { |link| link.evaluate_script("this.getBoundingClientRect().toJSON()") }
    separate = account["top"] >= store["bottom"] || account["left"] >= store["right"] || store["left"] >= account["right"]
    expect(separate).to be(true)
  end
end
