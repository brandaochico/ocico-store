# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"
require Rails.root.join("spec/support/sacolinha")

RSpec.describe Sacolinha::Bag do
  include SacolinhaSpecHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:bag) { described_class.new(user) }

  def statuses
    bag.entries.to_h { |entry| [ entry.line_item, entry.status ] }
  end

  it "lists the customer's held purchases, newest first, with their items" do
    older = create_held_order(user:, line_items_count: 2)
    older.update_columns(completed_at: 3.days.ago)
    newer = create_held_order(user:)

    expect(bag.groups.map(&:order)).to eq([ newer, older ])
    expect(bag.groups.last.entries.map(&:line_item)).to match_array(older.line_items)
    expect(bag.entries).to all(be_available)
  end

  it "leaves out other customers' purchases and purchases that ship" do
    create_held_order(user: create(:user))
    shipped = create(:completed_order_with_totals, user:)
    create(:payment, order: shipped, amount: shipped.total, state: "completed")

    expect(bag).to be_empty
  end

  it "shows a purchase still waiting for its Pix or Boleto, not pickable" do
    order = create_held_order(user:, paid: false)

    expect(statuses).to eq(order.line_items.first => :awaiting_payment)
    expect(bag.available_entries).to be_empty
  end

  it "shows items past their 60 days as expiring, not pickable" do
    order = create_held_order(user:)

    travel_to(order.sacolinha_held_until + 1.minute) do
      expect(described_class.new(user).entries.map(&:status)).to eq([ :expired ])
    end
  end

  context "with an item in a dispatch" do
    let!(:order) { create_held_order(user:, line_items_count: 2) }
    let(:item) { order.line_items.first }
    let(:dispatch) { create(:completed_order_with_totals, user:, sacolinha_dispatch: true) }

    before { dispatch.sacolinha_dispatch_items.create!(line_item: item) }

    it "shows it as waiting for the freight while the dispatch is unpaid" do
      entry = bag.find_entry(item.id)

      expect(entry.status).to eq(:dispatch_pending)
      expect(entry.dispatch_order).to eq(dispatch)
      expect(bag.available_entries.map(&:line_item)).to eq([ order.line_items.second ])
    end

    it "takes it out once the dispatch is paid" do
      create(:payment, order: dispatch, amount: dispatch.total, state: "completed")

      expect(bag.entries.map(&:line_item)).to eq([ order.line_items.second ])
    end

    it "gives it back when the dispatch is cancelled (its Pix expired)" do
      dispatch.update_columns(state: "canceled")

      expect(bag.find_entry(item.id)).to be_available
    end

    it "ignores a dispatch still in checkout" do
      dispatch.update_columns(state: "payment", completed_at: nil)

      expect(bag.find_entry(item.id)).to be_available
    end
  end

  it "takes out items shipped or cancelled" do
    order = create_held_order(user:, line_items_count: 2)
    order.line_items.first.inventory_units.each { |unit| unit.update_columns(state: "shipped") }
    order.line_items.second.inventory_units.each { |unit| unit.update_columns(state: "canceled") }

    expect(bag).to be_empty
  end

  describe "#available_line_items" do
    let!(:order) { create_held_order(user:, line_items_count: 2) }

    it "finds the picked items when all are available" do
      expect(bag.available_line_items(order.line_item_ids.map(&:to_s))).to match_array(order.line_items)
    end

    it "refuses a pick with anything not available in this bag" do
      someone_elses = create_held_order(user: create(:user)).line_items.first

      expect(bag.available_line_items([ order.line_items.first.id, someone_elses.id ])).to be_nil
      expect(bag.available_line_items([])).to be_nil
    end
  end
end
