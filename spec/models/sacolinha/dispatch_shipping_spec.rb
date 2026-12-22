# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"
require Rails.root.join("spec/support/sacolinha")

# Shipping a dispatch ships the held items in it, in their own orders.
RSpec.describe "Shipping a Sacolinha dispatch" do
  include SacolinhaSpecHelpers

  let(:user) { create(:user) }
  let!(:first) { create_held_order(user:, line_items_count: 2) }
  let!(:second) { create_held_order(user:) }
  let(:dispatched) { [ first.line_items.first, *second.line_items ] }
  let(:dispatch) do
    create(:order_ready_to_ship, user:, sacolinha_dispatch: true).tap do |order|
      dispatched.each { |item| order.sacolinha_dispatch_items.create!(line_item: item) }
    end
  end

  before do
    [ first, second ].each { |order| order.shipments.each { _1.update_columns(state: "ready") } }
    dispatch.shipments.first.update!(tracking: "BR123")
  end

  def ship_dispatch
    dispatch.shipments.first.ship!
  end

  it "ships them too, to the dispatch's address, with its tracking number" do
    ship_dispatch

    units = dispatched.flat_map { _1.inventory_units.reload }
    expect(units.map(&:state).uniq).to eq([ "shipped" ])
    carton = units.first.carton
    expect(carton.tracking).to eq("BR123")
    expect(carton.address).to eq(dispatch.ship_address)
  end

  it "marks a held order's shipment shipped once nothing is left in it, not before" do
    ship_dispatch

    expect(second.shipments.reload.map(&:state)).to eq([ "shipped" ])
    expect(first.shipments.reload.map(&:state)).to eq([ "ready" ])
    expect(first.line_items.second.inventory_units.reload.map(&:state).uniq).to eq([ "on_hand" ])
  end

  it "emails the customer once, for the dispatch" do
    expect { ship_dispatch }.to have_enqueued_mail(Spree::Config.carton_shipped_email_class, :shipped_email).once
  end

  it "takes the items out of the bag" do
    create(:payment, order: dispatch, amount: dispatch.total, state: "completed")
    ship_dispatch

    expect(Sacolinha::Bag.new(user).entries.map(&:line_item)).to eq([ first.line_items.second ])
  end
end
