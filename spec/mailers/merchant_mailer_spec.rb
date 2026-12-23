# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe MerchantMailer do
  let!(:store) { create(:store, name: "ocico store", mail_from_address: "pedidos@ocico.store") }
  let(:order) { create(:completed_order_with_totals, store:) }
  let(:text) { mail.text_part.body.to_s }

  subject(:mail) { described_class.order_paid_email(order) }

  context "with a completed payment (Pix/Boleto)" do
    before { create(:payment, order:, state: "completed", amount: order.total) }

    it "goes to the store's inbox, from the store, with replies going to the customer" do
      expect(mail.to).to eq([ "contato@ocico.store" ])
      expect(mail[:from].to_s).to eq("ocico store <pedidos@ocico.store>")
      expect(mail.reply_to).to eq([ order.email ])
    end

    it "says which order was paid and how much" do
      expect(mail.subject).to eq("Pedido pago ##{order.number} (#{order.display_total})")
      expect(text).to include("Pagamento aprovado no pedido ##{order.number}: #{order.display_total}.")
    end

    it "lists what to pack and where to send it" do
      item = order.line_items.first

      expect(text).to include("- #{item.quantity} × #{item.variant.product.name}", item.display_amount.to_s)
      expect(text).to include(order.ship_address.address1, order.ship_address.city, order.ship_address.zipcode)
      expect(text).to include(order.email)
    end

    it "gives the recipient's CPF, for the shipping label" do
      order.update!(ship_address: create(:address, tax_document: "52998224725"))

      expect(text).to include("CPF/CNPJ do destinatário: 529.982.247-25")
      expect(mail.html_part.body.to_s).to include("CPF/CNPJ do destinatário: 529.982.247-25")
    end

    it "links to the order in the admin" do
      expect(text).to include("/admin/orders/#{order.number}/edit")
    end

    it "doesn't ask for a capture — the money is already in" do
      expect(text).not_to include("capture o pagamento")
    end
  end

  context "with an authorized card payment" do
    before { create(:payment, order:, state: "pending", amount: order.total) }

    it "reminds the store to capture it when shipping" do
      expect(text).to include("Cartão autorizado, ainda não cobrado")
    end
  end

  context "with a purchase held in the Sacolinha" do
    require Rails.root.join("spec/support/sacolinha")
    include SacolinhaSpecHelpers

    let(:order) { hold!(create(:completed_order_with_totals, store:)) }

    before { create(:payment, order:, state: "pending", amount: order.total) }

    it "says to pack it away, not ship it" do
      expect(mail.subject).to eq("Sacolinha: pedido pago ##{order.number} (#{order.display_total}) — guardar, não enviar")
      expect(text).to include("Compra para a Sacolinha: separe e guarde os itens, sem enviar.")
      expect(text).to include("- #{order.line_items.first.quantity} × #{order.line_items.first.variant.product.name}")
    end

    it "has no delivery address, and no capture to remember — it's automatic" do
      expect(text).not_to include(order.ship_address.zipcode)
      expect(text).not_to include("Cartão autorizado, ainda não cobrado")
      expect(text).to include("Cartão capturado automaticamente")
    end
  end

  context "with a Sacolinha dispatch" do
    require Rails.root.join("spec/support/sacolinha")
    include SacolinhaSpecHelpers

    let(:held) { create_held_order(user: create(:user), store:, line_items_count: 2) }
    let(:order) do
      create(:completed_order_with_totals, store:, user: held.user, sacolinha_dispatch: true).tap do |dispatch|
        held.line_items.each { |item| dispatch.sacolinha_dispatch_items.create!(line_item: item) }
      end
    end

    before { create(:payment, order:, state: "pending", amount: order.total) }

    it "lists the held items to pack, each from its own order, and where to send them" do
      expect(mail.subject).to eq("Envio da Sacolinha pago ##{order.number} (#{order.display_total})")
      expect(text).to include("Envio da Sacolinha: o cliente pagou o frete")
      held.line_items.each do |item|
        expect(text).to include("- #{item.quantity} × #{item.variant.product.name}", "guardado no pedido #{held.number}")
      end
      expect(text).to include(order.ship_address.zipcode)
    end

    it "keeps the usual capture reminder: the freight is captured on shipping" do
      expect(text).to include("Cartão autorizado, ainda não cobrado")
    end
  end
end
