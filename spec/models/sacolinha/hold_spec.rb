# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"
require Rails.root.join("spec/support/sacolinha")

RSpec.describe "Holding a purchase in the Sacolinha" do
  include SacolinhaSpecHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }

  describe Sacolinha::Setup do
    it "creates the hold method and the dispatch's line item once" do
      create(:zone)

      expect { 2.times { described_class.call } }
        .to change(Spree::ShippingMethod, :count).by(1)
        .and change(Spree::Product, :count).by(1)

      method = Sacolinha.hold_shipping_method
      expect(method.name).to eq("Guardar na Sacolinha")
      expect(method).to be_available_to_users

      variant = described_class.dispatch_variant
      expect(variant.price).to eq(0)
      expect(variant.should_track_inventory?).to be(false)
      expect(Spree::Product.available).not_to include(variant.product)
    end
  end

  describe Sacolinha::HoldCalculator do
    let(:order) { create(:order_with_line_items, user:) }
    let(:package) { order.shipments.first.to_package }

    it "is free" do
      expect(described_class.new.compute(package)).to eq(0)
    end

    it "is offered to customers with an account only" do
      expect(described_class.new.available?(package)).to be(true)

      order.update_columns(user_id: nil)
      expect(described_class.new.available?(order.shipments.first.to_package)).to be(false)
    end

    it "isn't offered on a dispatch, which is the shipping itself" do
      order.update_columns(sacolinha_dispatch: true)

      expect(described_class.new.available?(order.shipments.first.to_package)).to be(false)
    end
  end

  describe Sacolinha::ShippingRateSelector do
    it "pre-selects the cheapest freight, never the free hold" do
      hold = Spree::ShippingRate.new(shipping_method: hold_shipping_method, cost: 0)
      sedex = Spree::ShippingRate.new(shipping_method: build(:shipping_method), cost: 40)
      pac = Spree::ShippingRate.new(shipping_method: build(:shipping_method), cost: 20)

      expect(described_class.new([ hold, sedex, pac ]).find_default).to eq(pac)
    end

    it "falls back to the hold when it's the only rate" do
      hold = Spree::ShippingRate.new(shipping_method: hold_shipping_method, cost: 0)

      expect(described_class.new([ hold ]).find_default).to eq(hold)
    end

    it "is the store's selector" do
      expect(Spree::Config.shipping_rate_selector_class).to eq(described_class)
    end
  end

  describe "Spree::Order" do
    it "tells a held purchase by its shipping method" do
      order = create(:completed_order_with_totals, user:)
      expect(order).not_to be_sacolinha_hold

      hold!(order)
      expect(order).to be_sacolinha_hold
      expect(Spree::Order.sacolinha_holds).to eq([ order ])
    end

    it "leaves canceled and unfinished orders out of the held ones" do
      held = create_held_order(user:)
      cart = hold!(create(:order_with_line_items, user:))

      expect(Spree::Order.sacolinha_holds).to contain_exactly(held)
      expect(Spree::Order.sacolinha_holds).not_to include(cart)

      held.update_columns(state: "canceled")
      expect(Spree::Order.sacolinha_holds).to be_empty
    end

    it "starts the 60 days once the purchase is paid" do
      unpaid = create_held_order(user:, paid: false)
      expect(unpaid.sacolinha_held_until).to be_nil

      freeze_time do
        create(:payment, order: unpaid, amount: unpaid.total, state: "completed")

        expect(unpaid.reload.sacolinha_held_until).to eq(60.days.from_now)
      end
    end

    it "keeps the first start when the order is recalculated again" do
      order = create_held_order(user:)
      started = order.sacolinha_held_until

      travel 2.days do
        order.recalculate
        expect(order.reload.sacolinha_held_until).to eq(started)
      end
    end

    it "never holds a purchase that ships" do
      order = create(:completed_order_with_totals, user:)
      create(:payment, order:, amount: order.total, state: "completed")

      expect(order.reload.sacolinha_held_until).to be_nil
    end
  end

  describe SacolinhaSubscriber do
    it "captures a held purchase's authorized card at once" do
      order = create_held_order(user:, paid: false)
      # 12345: the code Solidus's bogus gateway captures successfully.
      card = create(:payment, order:, amount: order.total, state: "pending", response_code: "12345")

      expect { Spree::Bus.publish(:order_finalized, order:) }
        .to have_enqueued_job(Sacolinha::CapturePaymentsJob).with(order)

      perform_enqueued_jobs
      expect(card.reload).to be_completed
      expect(order.reload.sacolinha_held_until).to be_present
    end

    it "leaves a Pix waiting for Mercado Pago" do
      order = create_held_order(user:, paid: false)
      pix = MercadoPago::PixPaymentMethod.create!(name: "Pix", preferences: { access_token: "APP_USR-spec" })
      create(:payment, order:, payment_method: pix, amount: order.total, state: "pending", response_code: "ORD1")

      expect { Spree::Bus.publish(:order_finalized, order:) }.not_to have_enqueued_job(Sacolinha::CapturePaymentsJob)
    end

    it "leaves the card of a purchase that ships for the store to capture" do
      order = create(:completed_order_with_totals, user:)
      create(:payment, order:, amount: order.total, state: "pending", response_code: "auth-1")

      expect { Spree::Bus.publish(:order_finalized, order:) }.not_to have_enqueued_job(Sacolinha::CapturePaymentsJob)
    end
  end
end
