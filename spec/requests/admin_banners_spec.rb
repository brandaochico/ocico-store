# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"
require Rails.root.join("spec/support/banners")

# Banners in solidus_admin (SolidusAdmin::BannersController): the list with
# its typed "Order" column, and the page to add or edit one.
RSpec.describe "Banners in the admin", type: :request do
  let!(:store) { create(:store) }

  before { sign_in(create(:admin_user), scope: :spree_admin) }

  def page = Nokogiri::HTML(response.body)

  it "lists the banners in their order, each with an order field" do
    second = Banners.create(name: "Segundo")
    first = Banners.create(name: "Primeiro")
    Banner.reposition!(first.id => "1")

    get solidus_admin.banners_path

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include("translation missing")
    expect(page.css("tbody tr").map { it.at_css("a.body-link").text }).to eq(%w[Primeiro Segundo])
    field = page.at_css("input[name='positions[#{second.id}]']")
    expect(field["value"]).to eq("2")
    expect(field["form"]).to eq(page.at_css("form[action='#{solidus_admin.positions_banners_path}']")["id"])
  end

  it "has a menu item" do
    get solidus_admin.banners_path

    expect(page.at_css("nav a[href='#{solidus_admin.banners_path}']")).to be_present
  end

  it "adds a banner with its images and colour, last in the order" do
    Banners.create

    get solidus_admin.new_banner_path
    expect(response.body).not_to include("translation missing")
    expect(page.at_css("input[type=file][name='banner[desktop_image]']")["accept"]).to eq("image/png,image/webp")

    post solidus_admin.banners_path, params: { banner: {
      name: "Transparência", background_color: "#7BE38C", active: "1",
      desktop_image: Banners.image("banner_desktop.png"), mobile_image: Banners.image("banner_mobile.png")
    } }

    expect(response).to redirect_to(solidus_admin.banners_path)
    banner = Banner.find_by!(name: "Transparência")
    expect(banner).to have_attributes(background_color: "#7be38c", active: true, position: 2)
    expect(banner.desktop_image.filename.to_s).to eq("banner_desktop.png")
    expect(banner.mobile_image.filename.to_s).to eq("banner_mobile.png")
  end

  it "won't add one without its images" do
    post solidus_admin.banners_path, params: { banner: { name: "Sem arte", background_color: "#ffffff" } }

    expect(response).to have_http_status(:unprocessable_content)
    expect(Banner.count).to eq(0)
  end

  it "keeps the stored images when saved without picking new ones" do
    banner = Banners.create
    blob = banner.desktop_image.blob

    get solidus_admin.edit_banner_path(banner)
    expect(page.css("img").map { it["src"] }).to include(a_string_including("banner_desktop"))

    patch solidus_admin.banner_path(banner), params: { banner: { name: "Novo nome", background_color: "#000000", active: "0", desktop_image: "" } }

    expect(banner.reload).to have_attributes(name: "Novo nome", background_color: "#000000", active: false)
    expect(banner.desktop_image.blob).to eq(blob)
  end

  it "saves the order typed in the list" do
    a = Banners.create(name: "A")
    b = Banners.create(name: "B")
    c = Banners.create(name: "C")

    patch solidus_admin.positions_banners_path, params: { positions: { a.id => "2", b.id => "3", c.id => "1" } }

    expect(response).to redirect_to(solidus_admin.banners_path)
    expect(Banner.ordered.map(&:name)).to eq(%w[C A B])
  end

  it "deletes the ones picked" do
    keep = Banners.create(name: "Fica")
    gone = Banners.create(name: "Sai")

    delete solidus_admin.banners_path, params: { id: [ gone.id ] }

    expect(Banner.all).to eq([ keep ])
  end

  it "is for admins only" do
    sign_in(create(:user), scope: :spree_admin)

    get solidus_admin.banners_path

    expect(response).not_to have_http_status(:ok)
  end
end
