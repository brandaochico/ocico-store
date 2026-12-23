# frozen_string_literal: true

require 'solidus_starter_frontend_spec_helper'

# The account page's tabs (users/show, tabs_controller.js): switching between
# the order list and the account form without leaving the page, the address
# following along so a reload opens the same tab.
RSpec.describe 'Account tabs', type: :system, js: true do
  let!(:store) { create(:store) }
  let(:user) { create(:user, email: 'cliente@example.com', password: 'secret123') }
  let!(:order) { create(:completed_order_with_totals, user:) }

  before do
    visit login_path
    fill_in I18n.t("spree.email"), with: user.email
    fill_in "#{I18n.t("spree.password")}:", with: user.password
    click_button I18n.t("spree.login")
    visit account_path
  end

  def selected_tab = find("[role=tab][aria-selected=true]").text

  it 'switches between the orders and the form, keeping the tab in the address' do
    expect(selected_tab).to eq("Meus pedidos")
    expect(page).to have_link(order.number)
    expect(page).to have_no_field("user_email")

    click_button "Editar"

    expect(selected_tab).to eq("Editar")
    expect(page).to have_field("user_email", with: 'cliente@example.com')
    expect(page).to have_no_link(order.number)
    expect(page).to have_current_path(account_path(aba: 'editar'))

    refresh
    expect(selected_tab).to eq("Editar")

    click_button "Meus pedidos"

    expect(page).to have_link(order.number)
    expect(page).to have_current_path(account_path)
  end

  it 'moves between tabs with the arrow keys' do
    find("[role=tab]", text: "Meus pedidos").send_keys(:arrow_right)

    expect(selected_tab).to eq("Editar")
    expect(page).to have_field("user_email")
  end

  it 'saves the form and stays on its tab' do
    click_button "Editar"
    fill_in "user_email", with: 'novo@example.com'
    click_button I18n.t("spree.update")

    expect(page).to have_content("Conta atualizada.")
    expect(selected_tab).to eq("Editar")
    expect(page).to have_field("user_email", with: 'novo@example.com')
    expect(user.reload.email).to eq('novo@example.com')
  end
end
