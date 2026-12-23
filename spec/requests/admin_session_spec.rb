# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# The store and the admin are two separate sign-ins (AdminAuthentication).
RSpec.describe "Admin sign-in", type: :request do
  let!(:store) { create(:store) }
  let!(:admin) { create(:admin_user, email: "admin@example.com", password: "secret123") }
  let!(:customer) { create(:user, email: "cliente@example.com", password: "secret123") }

  def sign_in_to_store(user, **extra)
    post create_new_session_path, params: { spree_user: { email: user.email, password: "secret123", **extra } }
  end

  def sign_in_to_admin(user, **extra)
    post spree.admin_create_new_session_path, params: { spree_admin: { email: user.email, password: "secret123", **extra } }
  end

  def expect_signed_in_to_store_as(user)
    get account_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(user.email)
  end

  def expect_signed_out_of_store
    get account_path
    expect(response).to redirect_to(login_path)
  end

  def expect_signed_in_to_admin
    get solidus_admin.banners_path
    expect(response).to have_http_status(:ok)
    get spree.admin_collections_path
    expect(response).to have_http_status(:ok)
  end

  def expect_signed_out_of_admin
    [ solidus_admin.banners_path, spree.admin_collections_path ].each do |path|
      get path
      expect(response).to redirect_to(spree.admin_login_path)
    end
  end

  it "shows a customer signed in to the store the admin's login page, and lets an admin in from there" do
    sign_in_to_store(customer)
    expect_signed_out_of_admin

    get spree.admin_login_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("spree_admin[email]")

    sign_in_to_admin(admin)
    expect_signed_in_to_admin
    expect_signed_in_to_store_as(customer)
  end

  it "doesn't let an admin's account signed in to the store into the admin" do
    sign_in_to_store(admin)

    expect_signed_out_of_admin
  end

  it "doesn't sign in to the store from the admin" do
    sign_in_to_admin(admin)

    expect_signed_in_to_admin
    expect_signed_out_of_store
  end

  it "refuses a customer's account and a wrong password" do
    [ [ customer, {} ], [ admin, { password: "errada" } ] ].each do |user, extra|
      sign_in_to_admin(user, **extra)

      expect(response).to have_http_status(:unprocessable_content)
      expect_signed_out_of_admin
    end
  end

  it "signs out of one and stays in the other" do
    sign_in_to_store(customer)
    sign_in_to_admin(admin)

    delete logout_path
    expect_signed_out_of_store
    expect_signed_in_to_admin

    sign_in_to_store(customer)
    delete spree.admin_logout_path
    expect(response).to redirect_to(spree.admin_login_path)
    expect_signed_out_of_admin
    expect_signed_in_to_store_as(customer)
  end

  it "goes back to the page asked for, each on its own side" do
    get spree.admin_collections_path
    sign_in_to_store(customer)
    expect(response.location).not_to include("/admin")

    sign_in_to_admin(admin)
    expect(response).to redirect_to(spree.admin_collections_path)
  end

  it "remembers the admin on the admin only" do
    sign_in_to_admin(admin, remember_me: "1")

    expect(cookies["remember_spree_admin_token"]).to be_present
    expect(cookies["remember_spree_user_token"]).to be_blank
  end

  it "leaves the visitor's cart alone" do
    cart = create(:order_with_line_items, user: nil, email: nil, store:)
    get root_path
    cart.update!(guest_token: signed_guest_token)

    sign_in_to_admin(admin)
    expect(cart.reload.user).to be_nil

    delete spree.admin_logout_path
    expect(signed_guest_token).to eq(cart.guest_token)

    sign_in_to_store(customer)
    expect(cart.reload.user).to eq(customer)
  end

  it "keeps the admin signed in after changing their own password" do
    sign_in_to_admin(admin)

    put spree.admin_user_path(admin, solidus_admin: false),
      params: { user: { password: "outra-senha", password_confirmation: "outra-senha" } }

    expect(admin.reload.valid_password?("outra-senha")).to be(true)
    expect_signed_in_to_admin
    expect_signed_out_of_store
  end

  it "keeps the admin in its own language after signing in" do
    order = create(:completed_order_with_totals, store:)
    get spree.admin_login_path
    sign_in_to_admin(admin)

    get spree.edit_admin_order_path(order)

    expect(response).to have_http_status(:ok)
    expect(session[:admin_locale].to_s).to eq("en")
  end

  it "opens the admin's password recovery to someone signed in to the store" do
    sign_in_to_store(customer)

    get spree.admin_recover_password_path

    expect(response).to have_http_status(:ok)
  end

  it "previews an unavailable product in the store when signed in to the admin" do
    product = create(:product, available_on: 1.year.from_now)
    sign_in_to_admin(admin)

    get product_path(product)

    expect(response).to have_http_status(:ok)
  end

  def signed_guest_token
    ActionDispatch::Cookies::CookieJar.build(request, cookies.to_hash).signed[:guest_token]
  end
end
