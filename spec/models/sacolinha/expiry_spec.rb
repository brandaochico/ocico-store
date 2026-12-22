# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"
require Rails.root.join("spec/support/sacolinha")

RSpec::Matchers.define_negated_matcher :not_have_enqueued_mail, :have_enqueued_mail

RSpec.describe Sacolinha::Expiry do
  include SacolinhaSpecHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }

  def stock_of(line_item)
    line_item.variant.stock_items.sum(:count_on_hand)
  end

  def pay_dispatch_for(*line_items, paid: true)
    create(:completed_order_with_totals, user:, sacolinha_dispatch: true).tap do |dispatch|
      line_items.each { |item| dispatch.sacolinha_dispatch_items.create!(line_item: item) }
      create(:payment, order: dispatch, amount: dispatch.total, state: "completed") if paid
    end
  end

  describe "the reminder a week before" do
    let!(:order) { create_held_order(user:, line_items_count: 2) }

    it "emails what's still in the bag, once" do
      travel_to(order.sacolinha_held_until - 6.days) do
        expect { described_class.run }
          .to have_enqueued_mail(SacolinhaMailer, :reminder_email).with(order, match_array(order.line_item_ids))
        expect(order.reload.sacolinha_reminded_at).to be_present

        expect { described_class.run }.not_to have_enqueued_mail(SacolinhaMailer, :reminder_email)
      end
    end

    it "waits until the last week" do
      travel_to(order.sacolinha_held_until - 8.days) do
        expect { described_class.run }.not_to have_enqueued_mail(SacolinhaMailer, :reminder_email)
      end
    end

    it "leaves out what's already been shipped, and says nothing when that's everything" do
      pay_dispatch_for(order.line_items.first)

      travel_to(order.sacolinha_held_until - 6.days) do
        expect { described_class.run }
          .to have_enqueued_mail(SacolinhaMailer, :reminder_email).with(order, [ order.line_items.second.id ])
      end

      other = create_held_order(user:)
      pay_dispatch_for(*other.line_items)
      travel_to(other.sacolinha_held_until - 6.days) do
        expect { described_class.remind_all }.not_to have_enqueued_mail(SacolinhaMailer, :reminder_email)
      end
    end
  end

  describe "at the deadline" do
    let!(:order) { create_held_order(user:, line_items_count: 2) }
    let(:first_item) { order.line_items.first }
    let(:second_item) { order.line_items.second }

    def expire!
      travel_to(order.sacolinha_held_until + 1.hour) { described_class.run }
      order.reload
    end

    it "does nothing before it" do
      travel_to(order.sacolinha_held_until - 1.hour) { described_class.run }

      expect(order.reload.inventory_units.map(&:state).uniq).to eq([ "on_hand" ])
    end

    it "returns everything still held to stock and refunds it in full" do
      paid = order.payment_total
      stocks = [ first_item, second_item ].to_h { [ _1, stock_of(_1) ] }

      expect { expire! }
        .to have_enqueued_mail(SacolinhaMailer, :expired_email).with(order, match_array(order.line_item_ids), paid.to_s)
        .and not_have_enqueued_mail(RefundMailer, :refund_email)

      stocks.each { |item, before| expect(stock_of(item)).to eq(before + item.quantity) }
      expect(order.inventory_units.map(&:state).uniq).to eq([ "canceled" ])
      expect(order.shipments.map(&:state).uniq).to eq([ "canceled" ])
      expect(order.refunds.sum(:amount)).to eq(paid)
      expect(order.refunds.first.reason.name).to eq("Sacolinha: prazo encerrado")
      expect(order.outstanding_balance).to eq(0)
      expect(Sacolinha::Bag.new(user)).to be_empty
    end

    it "only takes back what wasn't shipped, leaving the dispatched item's shipment as it was" do
      pay_dispatch_for(first_item)
      before = stock_of(first_item)

      expect { expire! }.to have_enqueued_mail(SacolinhaMailer, :expired_email).with(order, [ second_item.id ], second_item.amount.to_s)

      expect(first_item.inventory_units.reload.map(&:state)).to all(eq("on_hand"))
      expect(first_item.inventory_units.map(&:shipment).uniq.map(&:state)).to eq([ "ready" ])
      expect(second_item.inventory_units.reload.map(&:state)).to all(eq("canceled"))
      expect(second_item.inventory_units.map(&:shipment).uniq.map(&:state)).to eq([ "canceled" ])
      expect(stock_of(first_item)).to eq(before)
      expect(order.refunds.sum(:amount)).to eq(second_item.amount)
    end

    it "waits for a dispatch still waiting for its freight, and expires the items once it's cancelled" do
      dispatch = pay_dispatch_for(first_item, paid: false)

      expire!
      expect(first_item.inventory_units.reload.map(&:state)).to all(eq("on_hand"))

      dispatch.update_columns(state: "canceled")
      expire!
      expect(first_item.inventory_units.reload.map(&:state)).to all(eq("canceled"))
    end

    it "retries a refund that failed on an earlier run" do
      allow_any_instance_of(Spree::Refund).to receive(:perform!).and_raise(Spree::Core::GatewayError, "down")
      expect { expire! }.to have_enqueued_mail(SacolinhaMailer, :expired_email)
      expect(order.refunds).to be_empty
      expect(order.outstanding_balance).to be_negative

      allow_any_instance_of(Spree::Refund).to receive(:perform!).and_call_original
      expire!
      expect(order.reload.outstanding_balance).to eq(0)
    end

    it "is safe to run twice" do
      expire!
      expect { expire! }.not_to have_enqueued_mail(SacolinhaMailer, :expired_email)
      expect(order.refunds.sum(:amount)).to eq(order.payments.completed.sum(:amount))
    end
  end

  it "runs once a day in production" do
    config = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/recurring.yml"))
    expect(config.dig("production", "sacolinha_expiry", "class")).to eq("Sacolinha::ExpiryJob")
  end
end
