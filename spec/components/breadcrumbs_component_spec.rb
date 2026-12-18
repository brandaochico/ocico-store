# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe BreadcrumbsComponent, type: :component do
  let(:request_url) { '/' }

  let(:breadcrumb_items) do
    page.all('a[itemprop=item]').map(&:text)
  end

  let(:breadcrumb_links) do
    page.all('a[itemprop=item]').map { |link| [ link.text, link[:href] ] }
  end

  shared_context 'with no taxon and no order' do
    let(:taxon) { nil }
    let(:order) { nil }
  end

  shared_context 'with taxon' do
    let(:taxon) { create(:taxon, name: 'some taxon') }
    let(:order) { nil }
  end

  shared_context 'with order' do
    let(:order) { create(:order) }
    let(:taxon) { nil }
  end

  context 'when rendered' do
    before do
      with_request_url(request_url) do
        render_inline(described_class.new(taxon: taxon, order: order))
      end
    end

    context 'when the taxon is nil' do
      include_context 'with no taxon and no order'

      it 'does not render any breadcrumb items' do
        expect(breadcrumb_items.size).to eq(0)
      end
    end

    context 'when the taxon is present' do
      include_context 'with taxon'

      context 'when the current page is the root page' do
        let(:request_url) { '/' }

        it 'does not render any breadcrumb items' do
          expect(breadcrumb_items.size).to eq(0)
        end
      end

      context 'when the current page is not the root page' do
        let(:request_url) { '/produtos' }

        it 'renders a breadcrumb for the taxon and its ancestors' do
          expect(breadcrumb_items.size).to eq(4)
          expect(breadcrumb_items[-4]).to eq(I18n.t("spree.home"))
          expect(breadcrumb_items[-3]).to eq(I18n.t("spree.products"))
          expect(breadcrumb_items[-2]).to eq(taxon.parent.name) # default taxonomy taxon root
          expect(breadcrumb_items[-1]).to eq(taxon.name)
        end
      end
    end

    context 'when the current page is login' do
      include_context 'with no taxon and no order'
      let(:request_url) { '/login' }

      it 'renders a breadcrumb for login page' do
        expect(breadcrumb_items.size).to eq(2)
        expect(breadcrumb_items[-2]).to eq(I18n.t("spree.home"))
        expect(breadcrumb_items[-1]).to eq(I18n.t("spree.login"))
      end
    end

    context 'when the current page is account' do
      include_context 'with no taxon and no order'
      let(:request_url) { '/account' }

      it 'renders a breadcrumb for account page' do
        expect(breadcrumb_items.size).to eq(2)
        expect(breadcrumb_items[-2]).to eq(I18n.t("spree.home"))
        expect(breadcrumb_items[-1]).to eq(I18n.t("spree.account"))
      end
    end

    context 'when the current page is account edit' do
      include_context 'with no taxon and no order'
      let(:request_url) { '/account/edit' }

      it 'renders a breadcrumb for account edit page' do
        expect(breadcrumb_items.size).to eq(3)
        expect(breadcrumb_items[-3]).to eq(I18n.t("spree.home"))
        expect(breadcrumb_items[-2]).to eq(I18n.t("spree.account"))
        expect(breadcrumb_items[-1]).to eq(I18n.t("spree.actions.edit"))
      end
    end

    context 'when the current page is cart' do
      include_context 'with no taxon and no order'
      let(:request_url) { '/cart' }

      it 'renders a breadcrumb for cart page' do
        expect(breadcrumb_items.size).to eq(2)
        expect(breadcrumb_items[-2]).to eq(I18n.t("spree.home"))
        expect(breadcrumb_items[-1]).to eq(I18n.t("spree.cart"))
      end
    end

    context 'when the current page is sign up' do
      include_context 'with no taxon and no order'
      let(:request_url) { '/signup' }

      it 'renders a breadcrumb for sign up page' do
        expect(breadcrumb_items.size).to eq(2)
        expect(breadcrumb_items[-2]).to eq(I18n.t("spree.home"))
        expect(breadcrumb_items[-1]).to eq(I18n.t("spree.sign_up"))
      end
    end

    context 'when the current page is password recovery' do
      include_context 'with no taxon and no order'
      let(:request_url) { '/password/recover' }

      it 'renders a breadcrumb for password recovery page' do
        expect(breadcrumb_items.size).to eq(2)
        expect(breadcrumb_items[-2]).to eq(I18n.t("spree.home"))
        expect(breadcrumb_items[-1]).to eq(I18n.t("spree.forgot_password"))
      end
    end

    context 'when the current page is product index' do
      include_context 'with no taxon and no order'
      let(:request_url) { '/produtos' }

      it 'renders a breadcrumb for product index page' do
        expect(breadcrumb_items.size).to eq(2)
        expect(breadcrumb_items[-2]).to eq(I18n.t("spree.home"))
        expect(breadcrumb_items[-1]).to eq(I18n.t("spree.products"))
      end
    end

    context 'when the current page is checkout' do
      include_context 'with no taxon and no order'
      let(:request_url) { '/checkout' }

      it 'renders a breadcrumb for checkout page' do
        expect(breadcrumb_items.size).to eq(2)
        expect(breadcrumb_items[-2]).to eq(I18n.t("spree.home"))
        expect(breadcrumb_items[-1]).to eq(I18n.t("spree.checkout"))
      end
    end

    context 'when the current page is order show page' do
      include_context 'with order'
      let(:request_url) { "/orders/#{order.number}" }

      it 'renders a breadcrumb for order show page' do
        expect(breadcrumb_items.size).to eq(3)
        expect(breadcrumb_items[-3]).to eq(I18n.t("spree.home"))
        expect(breadcrumb_items[-2]).to eq(I18n.t("spree.orders"))
        expect(breadcrumb_items[-1]).to eq(order.number)
      end
    end
  end

  # The trail follows the header rather than Solidus's taxonomy tree: the root
  # taxon of each taxonomy lists every product, so it never appears.
  describe 'the trail for the header\'s taxonomies' do
    def taxon_in(taxonomy_name, name)
      taxonomy = Spree::Taxonomy.find_by(name: taxonomy_name) || create(:taxonomy, name: taxonomy_name)
      create(:taxon, name:, taxonomy:, parent: taxonomy.root)
    end

    def render_at(url, taxon: nil, product: nil)
      with_request_url(url) do
        render_inline(described_class.new(taxon:, product:, order: nil))
      end
    end

    let(:home) { [ I18n.t("spree.home"), "/" ] }
    let(:collections) { [ I18n.t("storefront.navigation.collections"), "/colecoes" ] }
    let(:products) { [ I18n.t("spree.products"), "/produtos" ] }

    it 'puts a collection under the page listing every collection' do
      collection = taxon_in(Collections::TAXONOMY_NAME, "Obsidian Flames")
      render_at("/t/#{collection.permalink}", taxon: collection)

      expect(breadcrumb_links).to eq([ home, collections, [ "Obsidian Flames", "/colecoes/obsidian-flames" ] ])
    end

    it 'puts a product type under all products' do
      boxes = taxon_in("Tipo", "Booster Box")
      render_at("/t/#{boxes.permalink}", taxon: boxes)

      expect(breadcrumb_items).to eq([ I18n.t("spree.home"), I18n.t("spree.products"), "Booster Box" ])
    end

    it 'puts the singles right after Início, as the header does' do
      singles = taxon_in("Tipo", MainNavigationHelper::SINGLES_TAXON_NAME)
      render_at("/t/#{singles.permalink}", taxon: singles)

      expect(breadcrumb_items).to eq([ I18n.t("spree.home"), MainNavigationHelper::SINGLES_TAXON_NAME ])
    end

    it 'puts a country right after Início, since the countries have no page' do
      japan = taxon_in(LanguageOrigins::TAXONOMY_NAME, "Japão 🇯🇵")
      render_at("/t/#{japan.permalink}", taxon: japan)

      expect(breadcrumb_items).to eq([ I18n.t("spree.home"), "Japão 🇯🇵" ])
    end

    it 'gives the page listing every collection its own crumb' do
      render_at("/colecoes")

      expect(breadcrumb_links).to eq([ home, collections ])
    end

    it 'says Produtos once on all products filtered by a product type' do
      boxes = taxon_in("Tipo", "Booster Box")
      render_at("/produtos?taxon=#{boxes.id}", taxon: boxes)

      expect(breadcrumb_items).to eq([ I18n.t("spree.home"), I18n.t("spree.products"), "Booster Box" ])
    end

    describe 'on a product page' do
      let(:product) { create(:product) }

      it 'follows the product\'s collection first' do
        product.taxons << taxon_in("Tipo", "Booster Box")
        product.taxons << taxon_in(Collections::TAXONOMY_NAME, "Obsidian Flames")
        render_at("/produtos/outros/#{product.slug}", product:)

        expect(breadcrumb_items).to eq([ I18n.t("spree.home"), I18n.t("storefront.navigation.collections"), "Obsidian Flames" ])
      end

      it 'follows its type when it has no collection' do
        product.taxons << taxon_in("Tipo", MainNavigationHelper::SINGLES_TAXON_NAME)
        render_at("/produtos/outros/#{product.slug}", product:)

        expect(breadcrumb_items).to eq([ I18n.t("spree.home"), MainNavigationHelper::SINGLES_TAXON_NAME ])
      end

      it 'prefers the primary taxon an admin picked' do
        product.taxons << taxon_in(Collections::TAXONOMY_NAME, "Obsidian Flames")
        product.update!(primary_taxon: taxon_in("Tipo", "Booster Box"))
        render_at("/produtos/outros/#{product.slug}", product:)

        expect(breadcrumb_items).to eq([ I18n.t("spree.home"), I18n.t("spree.products"), "Booster Box" ])
      end

      it 'falls back to all products when it is filed nowhere' do
        render_at("/produtos/outros/#{product.slug}", product:)

        expect(breadcrumb_links).to eq([ home, products ])
      end
    end
  end
end
