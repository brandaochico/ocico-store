# frozen_string_literal: true

require 'solidus_starter_frontend_spec_helper'
require Rails.root.join("spec/support/banners")

# Each home block picks its products on purpose (HomeController).
RSpec.describe 'Home page', type: :request do
  let!(:store) { create(:store) }
  let(:tipo) { create(:taxonomy, name: "Tipo") }
  let!(:singles) { create(:taxon, name: "Cartas Avulsas", taxonomy: tipo, parent: tipo.root) }

  def product(name, days_ago:, featured: false, single: false, banner: false)
    create(:product, name:, available_on: days_ago.days.ago, featured:, show_on_banner: banner).tap do |p|
      p.taxons << singles if single
    end
  end

  def names(block) = assigns(block).map(&:name)

  it "renders the storefront layout" do
    get root_path

    expect(response).to have_http_status(:ok)
    expect(response).to render_template(layout: 'layouts/storefront')
  end

  it "features only the products marked in the admin, most recently edited first, at most four" do
    product("Comum", days_ago: 1)
    older = product("Destaque antigo", days_ago: 9, featured: true)
    product("Destaque novo", days_ago: 9, featured: true)
    older.touch
    3.times { |i| product("Outro destaque #{i}", days_ago: 9, featured: true).update_columns(updated_at: 1.year.ago) }

    get root_path

    expect(names(:featured_products).first).to eq("Destaque antigo")
    expect(names(:featured_products)).to include("Destaque novo")
    expect(names(:featured_products)).not_to include("Comum")
    expect(names(:featured_products).size).to eq(4)
  end

  describe "top banners" do
    def band = Nokogiri::HTML(response.body).at_css("[data-controller='fill-viewport'] > .torn-edge > section[aria-roledescription=carousel]")

    it "shows the active banners first on the page, in their order, each with its desktop and mobile art" do
      second = Banners.create(name: "Segundo", background_color: "#3fb0e8")
      first = Banners.create(name: "Primeiro", background_color: "#7be38c")
      Banners.create(name: "Inativo", active: false)
      Banner.reposition!(first.id => "1")
      product("Destaque", days_ago: 1, featured: true)

      get root_path

      slides = band.css("[role=group]")
      expect(slides.map { it.at_css("img")["alt"] }).to eq(%w[Primeiro Segundo])
      expect(slides.map { it["data-banner-color"] }).to eq(%w[#7be38c #3fb0e8])
      expect(band["style"]).to include("#7be38c")
      expect(slides.first.at_css("source[media='(min-width: 768px)']")["srcset"]).to include("banner_desktop")
      expect(slides.first.at_css("img")["src"]).to include("banner_mobile")
      expect(band.at_xpath("ancestor::div[@data-controller='fill-viewport']").css("> section").last.text).to include("Destaque") # the featured row comes after
    end

    it "has the carousel's arrows only with more than one" do
      Banners.create

      get root_path
      expect(band["data-controller"]).to be_nil
      expect(band.css("button")).to be_empty

      Banners.create
      get root_path
      expect(band["data-controller"]).to eq("banner-carousel")
      expect(band.css("button[data-action]").map { it["data-action"] }).to eq(%w[banner-carousel#previous banner-carousel#go banner-carousel#go banner-carousel#next])
      expect(band.css("button[data-action^='banner-carousel#previous'], button[data-action^='banner-carousel#next']").map { it["aria-label"] }).to eq([ "Banner anterior", "Próximo banner" ])
    end

    it "has a dot per banner and moves on by itself every 5 seconds, only with more than one" do
      Banners.create

      get root_path
      expect(band["data-banner-carousel-interval-value"]).to be_nil
      expect(band.css(".banner-dots")).to be_empty

      Banners.create
      Banners.create
      get root_path
      expect(band["data-banner-carousel-interval-value"]).to eq("5000")
      dots = band.css(".banner-dots button")
      expect(dots.map { it["aria-label"] }).to eq([ "Ir para o banner 1", "Ir para o banner 2", "Ir para o banner 3" ])
      expect(dots.map { it["aria-current"] }).to eq(%w[true false false])
      expect(dots.map { it["data-banner-carousel-index-param"] }).to eq(%w[0 1 2])
      expect(dots.map { it["data-action"] }).to all(eq("banner-carousel#go"))
    end

    it "starts and ends in a torn paper edge: the band masked to its outlines, a fibre strip behind each" do
      Banners.create

      get root_path

      section = band
      expect(section["class"]).to include("torn-edge__paper")
      strips = section.parent.css("> .torn-edge__strip")
      expect(strips.map { it["class"] }).to eq([ "torn-edge__strip torn-edge__strip--top", "torn-edge__strip" ])
      expect(strips.map { it["aria-hidden"] }).to all(eq("true"))
      expect(strips.last.next_element).to eq(section) # both painted under the band

      %w[paper strip paper-top strip-top].each do |outline|
        get "/assets/torn-edge/#{outline}.svg"
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("<path")
      end
    end

    it "is left out with no active banner" do
      Banners.create(active: false)

      get root_path

      expect(band).to be_nil
    end
  end

  describe "featured cards" do
    def cards = Nokogiri::HTML(response.body).css("[data-controller='fill-viewport'] > section > div > a")

    it "are links to the product as a whole, with the button only its look" do
      featured = product("Destaque", days_ago: 1, featured: true)

      get root_path

      expect(cards.size).to eq(1)
      expect(cards.first["href"]).to end_with("/produtos/outros/#{featured.slug}")
      expect(cards.first.text).to include("Destaque", "Comprar")
      expect(cards.first.css("a")).to be_empty
    end

    it "show a market value struck through next to the first variant's price, as a sale" do
      featured = product("Destaque", days_ago: 1, featured: true)
      featured.update!(market_value: 1250)
      create(:variant, product: featured, price: 999.9).update!(position: 1)
      create(:variant, product: featured, price: 500).update!(position: 2)

      get root_path

      expect(cards.first.at_css("s").text.squish).to eq("Valor de mercado: R$1.250,00")
      expect(cards.first.at_css("strong").text.squish).to eq("Nosso preço: R$999,90")
      expect(cards.first.at_css("strong")["class"]).to include("text-sale") # dark green, as a sale
    end

    it "show neither value without a market value" do
      product("Destaque", days_ago: 1, featured: true)

      get root_path

      expect(cards.first.css("s, strong")).to be_empty
    end
  end

  it "fills 'Cartas em Destaque' with the newest singles and links it to the singles listing" do
    product("Carta velha", days_ago: 30, single: true)
    product("Carta nova", days_ago: 1, single: true)
    product("Booster Box", days_ago: 1)

    get root_path

    expect(names(:collection_products)).to eq([ "Carta nova", "Carta velha" ])
    expect(response.body).to include(%(href="/cartas"))
  end

  it "puts the newest sealed products in the call-to-action block" do
    product("Carta", days_ago: 1, single: true)
    product("ETB", days_ago: 2)
    product("Booster Box", days_ago: 1)

    get root_path

    expect(names(:cta_collection_products)).to eq([ "Booster Box", "ETB" ])
  end

  it "shows the newest sealed products in 'Chegaram Agora' without repeating ones already on the page" do
    product("Destaque", days_ago: 0, featured: true)
    5.times { |i| product("Lacrado #{i}", days_ago: i + 1) }

    get root_path

    expect(names(:new_arrivals)).to eq([ "Lacrado 3", "Lacrado 4" ])
    shown = %i[featured_products collection_products cta_collection_products new_arrivals].flat_map { names(it) }
    expect(shown).to eq(shown.uniq)
  end

  it "never shows singles in 'Chegaram Agora', which Cartas em Destaque already covers" do
    14.times { |i| product("Carta #{i}", days_ago: i + 1, single: true) }
    product("Booster Box", days_ago: 20)

    get root_path

    expect(names(:collection_products)).to eq((0..11).map { "Carta #{it}" })
    expect(names(:new_arrivals)).to be_empty
  end

  it "fills its two rows with up to 12 products each, paged with arrows" do
    13.times { |i| product("Carta #{i}", days_ago: i + 1, single: true) }
    16.times { |i| product("Lacrado #{i}", days_ago: i + 1) }

    get root_path

    expect(names(:collection_products).size).to eq(12)
    expect(names(:new_arrivals).size).to eq(12)
    rows = Nokogiri::HTML(response.body).css("[data-controller='row-pager']")
    expect(rows.size).to eq(2)
    expect(rows.map { it.css("[data-row-pager-target=previous], [data-row-pager-target=next]").size }).to eq([ 2, 2 ])
  end

  it "makes the cards in its rows and beside the call to action browsable, unlike 'Você também pode gostar'" do
    product("Carta", days_ago: 1, single: true)
    product("Booster Box", days_ago: 2)

    get root_path

    browsable = Nokogiri::HTML(response.body).css("li[data-controller='product-card']").map { it.at_css("[itemprop=name]").text.squish }
    expect(browsable).to contain_exactly("Carta", "Booster Box")
  end

  describe "banner" do
    def banner = Nokogiri::HTML(response.body).at_css("section[aria-roledescription='carousel']")
    def slides = banner.css("[aria-roledescription='slide']")

    it "rotates through the products marked in the admin, most recently edited first, at most three" do
      product("Comum", days_ago: 0)
      older = product("Banner antigo", days_ago: 5, banner: true)
      product("Banner novo", days_ago: 5, banner: true)
      older.touch
      2.times { |i| product("Outro banner #{i}", days_ago: 5, banner: true).update_columns(updated_at: 1.year.ago) }

      get root_path

      expect(names(:banner_products).first).to eq("Banner antigo")
      expect(names(:banner_products)).to include("Banner novo")
      expect(names(:banner_products)).not_to include("Comum")
      expect(slides.size).to eq(3)
      expect(slides.drop(1)).to all(satisfy { it.key?("inert") && it["aria-hidden"] == "true" })
      expect(banner.css("button[data-action^='banner-carousel#']").size).to eq(2)
    end

    it "has no arrows for a single product" do
      product("Banner", days_ago: 1, banner: true)

      get root_path

      expect(slides.size).to eq(1)
      expect(slides.first.key?("inert")).to be(false)
      expect(banner.css("button")).to be_empty
    end

    it "isn't shown when no product is marked" do
      3.times { |i| product("Lacrado #{i}", days_ago: i) }

      get root_path

      expect(banner).to be_nil
    end
  end
end
