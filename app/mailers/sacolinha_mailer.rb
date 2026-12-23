# frozen_string_literal: true

# The Sacolinha's emails to the customer (Sacolinha::Expiry): a week before a
# held purchase's 60 days are up, and when what was left has gone back to the
# store, refunded. Takes ids (and the amount as a string): they're delivered
# later, by a job.
class SacolinhaMailer < Spree::BaseMailer
  def reminder_email(order, line_item_ids)
    setup(order, line_item_ids)
    @held_until = I18n.l(order.sacolinha_held_until.to_date)

    mail(to: order.email, from: from_address(@store), subject: "#{@store.name} #{t(".subject", date: @held_until)}")
  end

  def expired_email(order, line_item_ids, amount)
    setup(order, line_item_ids)
    @amount = Spree::Money.new(BigDecimal(amount), currency: order.currency)

    mail(to: order.email, from: from_address(@store), subject: "#{@store.name} #{t(".subject", number: order.number)}")
  end

  private

  def setup(order, line_item_ids)
    @order = order
    @store = order.store
    @line_items = order.line_items.where(id: line_item_ids).includes(variant: :product)
    @sacolinha_link = sacolinha_url
  end
end
