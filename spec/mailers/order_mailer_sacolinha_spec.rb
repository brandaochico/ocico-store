# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"
require Rails.root.join("spec/support/sacolinha")

# The customer's order confirmation (app/views/spree/order_mailer, copied from
# solidus_core) for a Sacolinha dispatch.
RSpec.describe Spree::OrderMailer do
  include SacolinhaSpecHelpers

  let(:held) { create_held_order(user: create(:user), line_items_count: 2) }
  let(:dispatch) do
    create(:completed_order_with_totals, user: held.user, sacolinha_dispatch: true).tap do |order|
      held.line_items.each { |item| order.sacolinha_dispatch_items.create!(line_item: item) }
    end
  end
  let(:text) { described_class.confirm_email(dispatch).text_part.body.to_s }

  it "lists the held items it ships, not its placeholder line" do
    held.line_items.each { |item| expect(text).to include(item.variant.product.name, "pago no pedido #{held.number}") }
    dispatch.line_items.each { |item| expect(text).not_to include(item.variant.product.name) }
  end

  it "keeps listing an ordinary order's items with their prices" do
    order = create(:completed_order_with_totals)
    body = described_class.confirm_email(order).text_part.body.to_s

    expect(body).to include(order.line_items.first.display_amount.to_s)
  end
end
