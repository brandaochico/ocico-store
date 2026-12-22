# frozen_string_literal: true

module Sacolinha
  # One held line item a dispatch order ships. A line item can show up under
  # several dispatches over time (a checkout abandoned, a Pix left unpaid),
  # but only one that is completed and not canceled ships it — checked under
  # lock when a dispatch completes (Sacolinha::Dispatch).
  class DispatchItem < ApplicationRecord
    belongs_to :dispatch_order, class_name: "Spree::Order"
    belongs_to :line_item, class_name: "Spree::LineItem"

    # Dispatches that ship (or will, once paid) their items.
    scope :active, -> {
      joins(:dispatch_order).merge(Spree::Order.complete.where.not(state: "canceled"))
    }
  end
end
