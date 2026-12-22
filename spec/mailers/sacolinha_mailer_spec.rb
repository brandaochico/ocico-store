# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"
require Rails.root.join("spec/support/sacolinha")

RSpec.describe SacolinhaMailer do
  include SacolinhaSpecHelpers

  let!(:store) { create(:store, name: "ocico store", mail_from_address: "pedidos@ocico.store") }
  let(:order) { create_held_order(user: create(:user), store:, line_items_count: 2) }
  let(:item) { order.line_items.first }

  describe "#reminder_email" do
    let(:mail) { described_class.reminder_email(order, [ item.id ]) }
    let(:text) { mail.text_part.body.to_s }
    let(:date) { I18n.l(order.sacolinha_held_until.to_date) }

    it "says until when the items are held, which ones, and what happens after" do
      expect(mail.to).to eq([ order.email ])
      expect(mail.subject).to eq("Sua Sacolinha: itens guardados até #{date}")
      expect(text).to include("Faltam 7 dias", "pedido ##{order.number}", date, "#{item.quantity} × #{item.name}")
      expect(text).not_to include(order.line_items.second.name)
      expect(text).to include("voltam para a loja e você recebe o reembolso integral", "/sacolinha")
    end
  end

  describe "#expired_email" do
    let(:mail) { described_class.expired_email(order, [ item.id ], item.amount.to_s) }
    let(:text) { mail.text_part.body.to_s }

    it "says which items went back to the store and how much is refunded" do
      expect(mail.subject).to eq("Sacolinha: itens do pedido ##{order.number} reembolsados")
      expect(text).to include("prazo de 45 dias", "#{item.quantity} × #{item.name}", item.display_amount.to_s)
    end
  end
end
