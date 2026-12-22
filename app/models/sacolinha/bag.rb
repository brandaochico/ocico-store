# frozen_string_literal: true

module Sacolinha
  # What a customer has held in the Sacolinha (/sacolinha): their held
  # purchases, each with the line items still waiting to be shipped.
  #
  # An item is shown with a status:
  #
  # - :available        — paid, in the bag, can go in a dispatch
  # - :awaiting_payment — its purchase isn't paid yet (a Pix or Boleto); the
  #                       stock is taken, the 45 days haven't started
  # - :dispatch_pending — already in a dispatch whose freight isn't paid yet
  # - :expired          — past its 45 days, about to go back to stock
  #                       (Sacolinha::Expiry runs once a day)
  #
  # Items no longer in the bag aren't listed: shipped, in a paid dispatch
  # (being packed), or cancelled (expired and refunded). A purchase left with
  # none isn't listed either.
  class Bag
    Group = Data.define(:order, :entries)
    Entry = Data.define(:line_item, :status, :dispatch_order) do
      def available? = status == :available
    end

    # Units still in the store's hands: not shipped, not cancelled.
    HELD_UNIT_STATES = %w[on_hand backordered].freeze

    def initialize(user, now: Time.current)
      @user = user
      @now = now
    end

    def groups
      @groups ||= held_orders.filter_map do |order|
        entries = order.line_items.filter_map { |line_item| entry_for(order, line_item) }
        Group.new(order:, entries:) if entries.any?
      end
    end

    def entries
      groups.flat_map(&:entries)
    end

    def empty? = groups.empty?

    def available_entries
      entries.select(&:available?)
    end

    # The given line items, if all are available in this bag; nil otherwise
    # (taken by a dispatch meanwhile, expired, someone else's...).
    def available_line_items(ids)
      ids = Array(ids).map(&:to_i).uniq
      found = available_entries.map(&:line_item).select { |line_item| ids.include?(line_item.id) }
      found if ids.any? && found.size == ids.size
    end

    def find_entry(line_item_id)
      entries.detect { |entry| entry.line_item.id == line_item_id.to_i }
    end

    private

    def held_orders
      return Spree::Order.none unless @user

      @user.orders.sacolinha_holds
        .includes(line_items: [ :inventory_units, { variant: [ :images, { option_values: :option_type }, { product: { master: :images } } ] } ])
        .order(completed_at: :desc)
    end

    def entry_for(order, line_item)
      return unless line_item.inventory_units.any? && line_item.inventory_units.all? { |unit| HELD_UNIT_STATES.include?(unit.state) }

      dispatch = active_dispatches[line_item.id]
      return if dispatch&.paid?

      status =
        if order.sacolinha_held_until.nil? then :awaiting_payment
        elsif dispatch then :dispatch_pending
        elsif order.sacolinha_held_until <= @now then :expired
        else :available
        end
      Entry.new(line_item:, status:, dispatch_order: dispatch)
    end

    # line item id => the completed, not cancelled dispatch shipping it.
    def active_dispatches
      @active_dispatches ||= Sacolinha::DispatchItem.active
        .where(line_item_id: held_orders.flat_map(&:line_item_ids))
        .includes(:dispatch_order)
        .to_h { |item| [ item.line_item_id, item.dispatch_order ] }
    end
  end
end
