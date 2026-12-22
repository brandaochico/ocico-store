# frozen_string_literal: true

module Sacolinha
  # The Sacolinha's 45-day limit (owner's spec, 2026-12-22), run once a day by
  # Sacolinha::ExpiryJob:
  #
  # - A week before a held purchase's deadline, the customer is reminded of
  #   what's still in the bag from it (once per purchase).
  # - At the deadline, whatever is still in the bag from it goes back to the
  #   store and is refunded in full: its units are put in a shipment of their
  #   own and that shipment cancelled (which restocks them), the units are
  #   cancelled with Solidus's short-ship (which takes them off the order's
  #   total, promotions and all), and the credit that leaves is refunded to
  #   the payment(s). Items in a dispatch still waiting for its freight are
  #   left alone; if that dispatch is cancelled, the next run expires them.
  #
  # Safe to run again: the reminder is claimed with a conditional update, the
  # expiry re-checks each item under the same lock a dispatch takes to
  # complete, and a refund that failed (a gateway error) is retried on the
  # next run, for as long as the order owes the customer credit.
  class Expiry
    REFUND_REASON = "Sacolinha: prazo encerrado"

    def self.run(now: Time.current)
      remind_all(now:)
      expire_all(now:)
    end

    def self.remind_all(now: Time.current)
      Spree::Order.sacolinha_holds
        .where(sacolinha_reminded_at: nil, sacolinha_held_until: now..(now + Sacolinha::REMINDER_BEFORE))
        .find_each { |order| new(order, now:).remind }
    end

    def self.expire_all(now: Time.current)
      Spree::Order.sacolinha_holds.where(sacolinha_held_until: ..now).find_each do |order|
        new(order, now:).expire
      rescue StandardError => error
        # One order's trouble (a refund refused) mustn't hold up the others;
        # it's retried tomorrow.
        Rails.error.report(error, handled: true, context: { order: order.number })
      end
    end

    def initialize(order, now: Time.current)
      @order = order
      @now = now
    end

    def remind
      items = entries.select(&:available?).map(&:line_item)
      return if items.empty?

      claimed = Spree::Order.where(id: @order.id, sacolinha_reminded_at: nil).update_all(sacolinha_reminded_at: @now)
      SacolinhaMailer.reminder_email(@order, items.map(&:id)).deliver_later if claimed == 1
    end

    def expire
      expired = return_to_stock
      credit = credit_owed
      # Before refunding: a refund the gateway refuses now is retried on a
      # later run, which has nothing left to expire and wouldn't email.
      SacolinhaMailer.expired_email(@order, expired.map(&:id), credit.to_s).deliver_later if expired.any?
      refund(credit)
      expired
    end

    private

    def entries(now: @now)
      Sacolinha::Bag.new(@order.user, now:).groups.find { |group| group.order == @order }&.entries || []
    end

    def return_to_stock
      Spree::Order.transaction do
        candidates = entries.select { |entry| entry.status == :expired }.map(&:line_item)
        next [] if candidates.empty?

        # The lock a completing dispatch takes on the same items
        # (Sacolinha::Dispatch.lock_items_available): then check again.
        Spree::LineItem.where(id: candidates.map(&:id)).lock.load
        line_items = entries.select { |entry| entry.status == :expired }.map(&:line_item)
        next [] if line_items.empty?

        units = Spree::InventoryUnit.where(line_item_id: line_items.map(&:id), state: Sacolinha::Bag::HELD_UNIT_STATES).to_a
        units.group_by(&:shipment).each { |shipment, shipment_units| cancel_units_shipment(shipment, shipment_units) }
        Spree::OrderCancellations.new(@order.reload).short_ship(units.map(&:reload))
        line_items
      end
    end

    # Cancels the shipment holding these units — first moving them to one of
    # their own when it holds others too (items already dispatched, or not
    # expiring) — which puts them back in stock.
    def cancel_units_shipment(shipment, units)
      others = shipment.inventory_units.where.not(id: units.map(&:id)).where.not(state: "canceled")
      shipment = split(shipment, units) if others.exists?
      shipment.cancel! if shipment.can_cancel?
    end

    def split(shipment, units)
      rate = shipment.selected_shipping_rate
      @order.shipments.create!(stock_location: shipment.stock_location, state: shipment.state).tap do |own|
        own.shipping_rates.create!(shipping_method: rate.shipping_method, cost: 0, selected: true) if rate
        Spree::InventoryUnit.where(id: units.map(&:id)).update_all(shipment_id: own.id, updated_at: @now)
        own.inventory_units.reset
      end
    end

    def credit_owed
      @order.reload
      [ -@order.outstanding_balance, 0 ].max
    end

    def refund(credit)
      @order.payments.completed.each do |payment|
        break unless credit.positive?

        amount = [ credit, payment.credit_allowed ].min
        next unless amount.positive?

        # A refund the gateway refused must not stay behind: it would count
        # against what the payment can still refund, and the retry would
        # refund that much less.
        Spree::Refund.transaction { payment.refunds.create!(amount:, reason: refund_reason).perform! }
        credit -= amount
      end
    end

    def refund_reason
      Spree::RefundReason.find_or_create_by!(name: REFUND_REASON)
    end
  end
end
