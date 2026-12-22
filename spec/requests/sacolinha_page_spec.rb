# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"
require Rails.root.join("spec/support/sacolinha")
require Rails.root.join("spec/support/sacolinha_freight")

# /sacolinha: the held items by purchase, the freight for a pick, and an
# item's details for the modal.
RSpec.describe "The Sacolinha page", type: :request do
  include SacolinhaSpecHelpers
  include SacolinhaFreightSpecHelpers

  let(:user) { create(:user) }

  it "asks a guest to log in, and comes back after" do
    get sacolinha_path

    expect(response).to redirect_to(login_path)
    expect(flash[:notice]).to eq("Entre na sua conta para ver a sua Sacolinha.")
    expect(session["spree_user_return_to"]).to eq(sacolinha_path)
  end

  context "when logged in" do
    before { sign_in(user) }

    it "is linked from the header, between the cart and the account" do
      get sacolinha_path

      header = Nokogiri::HTML(response.body).at_css("header.shop-header")
      links = header.css("a").map { _1["href"] }
      expect(links.index("/sacolinha")).to be > links.index { _1.to_s.include?("/cart") }.to_i
      expect(header.at_css("a.sacolinha-link use")["xlink:href"]).to end_with("#ri-shopping-bag-line")
    end

    it "says so when it's empty, without the button to add everything" do
      get sacolinha_path

      expect(response.body).to include("Sua Sacolinha está vazia.")
      expect(response.body).not_to include("Adicionar todos")
    end

    context "with held purchases" do
      let!(:first) { create_held_order(user:, line_items_count: 2).tap { _1.update_columns(completed_at: 2.days.ago) } }
      let!(:second) { create_held_order(user:) }
      let!(:unpaid) { create_held_order(user:, paid: false) }
      let(:html) { Nokogiri::HTML(response.body) }

      before { get sacolinha_path }

      it "shows a section per purchase, with a checkbox for the whole of it" do
        sections = html.css("section.sacolinha-order")

        expect(sections.map { _1["id"] }).to eq([ unpaid, second, first ].map { "sacolinha-order-#{_1.number}" })
        expect(sections.last.at_css("header").text).to include("Pedido #{first.number}", "Guardado até")
        expect(sections.last.css("[data-sacolinha-target=itemCheckbox]").map { _1["value"].to_i })
          .to match_array(first.line_item_ids)
        expect(sections.last.at_css("[data-sacolinha-target=orderCheckbox]")["data-order"]).to eq(first.number)
      end

      it "puts \"Adicionar todos\" right under the title" do
        header = html.at_css(".sacolinha-page__header")

        expect(header.at_css("h1").text).to include("Sacolinha")
        expect(header.at_css("button[data-action='sacolinha#selectAll']").text.strip).to eq("Adicionar todos")
      end

      it "doesn't let an unpaid purchase be picked yet" do
        section = html.at_css("#sacolinha-order-#{unpaid.number}")

        expect(section.at_css("[data-sacolinha-target=itemCheckbox]")["disabled"]).to be_present
        expect(section.at_css("[data-sacolinha-target=orderCheckbox]")["disabled"]).to be_present
        expect(section.text).to include("Aguardando pagamento")
      end

      it "lists every pickable item in the summary, hidden until picked" do
        items = html.css(".sacolinha-summary [data-sacolinha-target=summaryItem]")

        expect(items.map { _1["data-line-item-id"].to_i }).to match_array(first.line_item_ids + second.line_item_ids)
        expect(items).to all(satisfy { _1.key?("hidden") })
      end

      it "links each item to its details, loaded into the modal" do
        link = html.at_css("#sacolinha-order-#{second.number} a[data-sacolinha-item-link]")

        expect(link["href"]).to eq(sacolinha_item_path(second.line_items.first))
        expect(link["data-turbo-frame"]).to eq("sacolinha_item")
        expect(html.at_css("dialog turbo-frame#sacolinha_item")).to be_present
      end
    end

    describe "an item's details" do
      let!(:order) { create_held_order(user:) }
      let(:line_item) { order.line_items.first }

      it "shows what was bought, without anything to buy" do
        line_item.product.update!(description: "Uma carta muito bonita.")

        get sacolinha_item_path(line_item), headers: { "Turbo-Frame" => "sacolinha_item" }

        expect(response.body).to include('<turbo-frame id="sacolinha_item">', line_item.product.name,
                                         "Pedido #{order.number}", "Uma carta muito bonita.")
        expect(Nokogiri::HTML(response.body).text).to include(line_item.display_amount.to_s)
        expect(response.body).not_to include("add-to-cart", "Você Também Pode Gostar")
        expect(response.body).not_to include("<html")
      end

      it "is only there for the customer's own items" do
        someone_elses = create_held_order(user: create(:user)).line_items.first

        get sacolinha_item_path(someone_elses)

        expect(response).to have_http_status(:not_found)
      end
    end

    describe "the freight for a pick" do
      let!(:order) { create_held_order(user:, line_items_count: 2) }

      before { set_up_melhor_envio(stock_location: order.shipments.first.stock_location) }

      def get_freight(ids: order.line_item_ids, cep: "90010000")
        get sacolinha_freight_path, params: { line_item_ids: ids, cep: }
      end

      it "offers each carrier for exactly the picked items, with its price for the summary" do
        stub_melhor_envio_quote
        get_freight

        radios = Nokogiri::HTML(response.body).css("input[type=radio][name=shipping_method_id]")
        expect(radios.map { [ _1["value"].to_i, _1["data-cost"] ] }).to eq([ [ @pac.id, "R$25,40" ], [ @sedex.id, "R$41,90" ] ])
        expect(response.body).to include("Entrega em 5 a 7 dias úteis")
      end

      it "asks for a CEP" do
        get_freight(cep: "9001")

        expect(response.body).to include("Informe o CEP para calcular o frete.")
      end

      it "asks for items, and won't price someone else's" do
        get_freight(ids: [])
        expect(response.body).to include("Marque ao menos um item")

        get_freight(ids: [ create_held_order(user: create(:user)).line_items.first.id ])
        expect(response.body).to include("Marque ao menos um item")
      end

      it "says when no carrier delivers there" do
        stub_melhor_envio_quote([ MelhorEnvioApi.unavailable(1, "PAC"), MelhorEnvioApi.unavailable(2, "SEDEX") ])
        get_freight

        expect(response.body).to include("Nenhuma transportadora entrega estes itens neste CEP.")
      end
    end
  end

  describe "a held purchase's own page" do
    before { sign_in(user) }

    it "says until when its items are held, and links to the Sacolinha" do
      order = create_held_order(user:)

      get order_path(order)

      notice = Nokogiri::HTML(response.body).at_css(".order-page__sacolinha")
      expect(notice.text).to include("guardados na sua Sacolinha até #{I18n.l(order.sacolinha_held_until.to_date)}")
      expect(notice.at_css("a")["href"]).to eq(sacolinha_path)
    end
  end

  describe "the account's order list" do
    before { sign_in(user) }

    it "says a held purchase is in the Sacolinha, and which orders are its shipments" do
      held = create_held_order(user:)
      dispatch = create(:completed_order_with_totals, user:, sacolinha_dispatch: true)

      get account_path

      rows = Nokogiri::HTML(response.body).css("tbody tr").to_h { [ _1.at_css("a").text.strip, _1 ] }
      expect(rows[held.number].at_css("a.badge-sacolinha")).to have_attributes(text: "Na Sacolinha")
      expect(rows[held.number].at_css("a.badge-sacolinha")["href"]).to eq(sacolinha_path)
      expect(rows[dispatch.number].text).to include("Envio da Sacolinha")
    end

    it "stops saying so once nothing is left in the bag from it" do
      held = create_held_order(user:)
      dispatch = create(:completed_order_with_totals, user:, sacolinha_dispatch: true)
      dispatch.sacolinha_dispatch_items.create!(line_item: held.line_items.first)
      create(:payment, order: dispatch, amount: dispatch.total, state: "completed")

      get account_path

      expect(response.body).not_to include("badge-sacolinha")
    end
  end
end
