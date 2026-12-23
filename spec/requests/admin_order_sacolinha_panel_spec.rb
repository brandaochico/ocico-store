# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"
require Rails.root.join("spec/support/sacolinha")

# The Sacolinha's panel on an order's admin page, where solidus_admin's order
# list opens an order (app/overrides/admin_order_sacolinha_panel.rb).
RSpec.describe "The Sacolinha in the order's admin page", type: :request do
  include SacolinhaSpecHelpers

  let(:user) { create(:user) }
  let!(:held) { create_held_order(user:, line_items_count: 2) }

  before { sign_in(create(:admin_user), scope: :spree_admin) }

  def panel(order)
    get spree.edit_admin_order_path(order)
    expect(response).to have_http_status(:ok)
    Nokogiri::HTML(response.body).at_css(".sacolinha-admin-panel")
  end

  it "tells not to ship a held purchase, until when it's held and what became of each item" do
    dispatch = create(:completed_order_with_totals, user:, sacolinha_dispatch: true)
    dispatch.sacolinha_dispatch_items.create!(line_item: held.line_items.first)

    text = panel(held).text
    expect(text).to include("Do NOT ship this order", "held until #{I18n.l(held.sacolinha_held_until.to_date)}")
    expect(text).to include("In a shipment awaiting its freight:", dispatch.number, "Held")
  end

  it "lists a dispatch's held items to pack, linking the orders they're held in" do
    dispatch = create(:completed_order_with_totals, user:, sacolinha_dispatch: true)
    held.line_items.each { |item| dispatch.sacolinha_dispatch_items.create!(line_item: item) }

    html = panel(dispatch)
    expect(html.text).to include("Sacolinha shipment", "Pack these held items")
    expect(html.css("tbody tr").size).to eq(2)
    expect(html.at_css("tbody a")["href"]).to eq(spree.edit_admin_order_path(held))
  end

  it "isn't on an ordinary order" do
    expect(panel(create(:completed_order_with_totals, user:))).to be_nil
  end
end
