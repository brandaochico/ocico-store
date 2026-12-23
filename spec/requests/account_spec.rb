# frozen_string_literal: true

require 'solidus_starter_frontend_spec_helper'

# The account page (UsersController): the order list and the account form on
# two tabs of one page, the form saving to that same address.
RSpec.describe 'Account page', type: :request do
  let(:user) { create(:user, email: 'cliente@example.com', password: 'secret123') }

  before { sign_in(user) }

  def html = Nokogiri::HTML(response.body)
  def selected_tab = html.at_css("[role=tab][aria-selected=true]").text.strip
  def panel(name) = html.at_css("#account-panel-#{name}")

  it 'opens on the order list, with the form on the other tab' do
    order = create(:completed_order_with_totals, user:)

    get account_path

    expect(response).to have_http_status(:ok)
    expect(html.css("[role=tab]").map { _1.text.strip }).to eq([ "Meus pedidos", "Editar" ])
    expect(selected_tab).to eq("Meus pedidos")
    expect(panel("pedidos")["hidden"]).to be_nil
    expect(panel("pedidos").text).to include(order.number)
    expect(panel("editar")["hidden"]).not_to be_nil
    expect(panel("editar").at_css("form[action='#{account_path}'] #user_email")["value"]).to eq('cliente@example.com')
  end

  it 'names every column of the order list in Portuguese' do
    create(:completed_order_with_totals, user:)

    get account_path

    headers = panel("pedidos").css("th").map { _1.text.strip }
    expect(headers).to eq([ "Número", "Data", "Status", "Status do pagamento", "Status da entrega", "Total" ])
    expect(response.body).not_to include("Translation missing")
  end

  it 'opens on the form with ?aba=editar' do
    get account_path(aba: 'editar')

    expect(selected_tab).to eq("Editar")
    expect(panel("editar")["hidden"]).to be_nil
    expect(panel("pedidos")["hidden"]).not_to be_nil
  end

  it 'saves the form to the same address and comes back on its tab' do
    patch account_path, params: { user: { email: 'novo@example.com' } }

    expect(response).to redirect_to(account_path(aba: 'editar'))
    expect(user.reload.email).to eq('novo@example.com')

    follow_redirect!
    expect(selected_tab).to eq("Editar")
    expect(response.body).to include("Conta atualizada.")
  end

  it 'shows what was wrong on the form tab, keeping the signed-in e-mail on top' do
    patch account_path, params: { user: { email: '' } }

    expect(response).to have_http_status(:unprocessable_content)
    expect(selected_tab).to eq("Editar")
    expect(panel("editar").at_css("#errorExplanation")).to be_present
    expect(html.at_css("h1").parent.text).to include('cliente@example.com')
    expect(user.reload.email).to eq('cliente@example.com')
  end

  it 'has no separate edit page any more' do
    expect(Rails.application.routes.url_helpers).not_to respond_to(:edit_account_path)
    get '/account/edit'
    expect(response).to have_http_status(:not_found)
  end
end
