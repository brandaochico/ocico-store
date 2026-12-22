# frozen_string_literal: true

class BreadcrumbsComponent < ViewComponent::Base
  TYPE_TAXONOMY_NAME = "Tipo"

  attr_reader :taxon, :product, :item_classes, :separator, :separator_classes, :container_classes, :wrapper_classes, :order

  def initialize(
    taxon:,
    order:,
    product: nil,
    item_classes: nil,
    separator: "/",
    separator_classes: nil,
    container_classes: "flex",
    wrapper_classes: nil
  )
    @taxon = taxon
    @product = product
    @item_classes = item_classes
    @separator = raw(separator)
    @separator_classes = separator_classes
    @container_classes = container_classes
    @wrapper_classes = wrapper_classes
    @order = order
  end

  def call
    return if current_page?("/")

    content_tag(:div, class: wrapper_classes) do
      content_tag(:nav) do
        content_tag(:ol, class: container_classes, itemscope: "", itemtype: "https://schema.org/BreadcrumbList") do
          raw(items.map(&:mb_chars).join)
        end
      end
    end
  end

  private

  def items
    crumbs.map.with_index do |crumb, index|
      content_tag(:li, itemprop: "itemListElement", itemscope: "", itemtype: "https://schema.org/ListItem") do
        item_link(crumb, index) + (crumb == crumbs.last ? "" : separator_item)
      end
    end
  end

  def separator_item
    content_tag(:span, separator, class: separator_classes)
  end

  def item_link(crumb, index)
    link_to(crumb[:url], itemprop: "item", class: item_classes) do
      content_tag(:span, crumb[:name], itemprop: "name") + meta_tag(index)
    end
  end

  def meta_tag(index)
    tag("meta", { itemprop: "position", content: (index + 1).to_s }, false, false)
  end

  def crumbs
    @crumbs ||= generate_crumbs
  end

  def generate_crumbs
    crumbs = [ { name: t("spree.home"), url: helpers.root_path } ]
    append_dynamic_crumbs(crumbs)
    if crumb_taxon
      add_taxon_crumbs(crumbs, crumb_taxon)
    elsif product_page?
      add_product_crumb(crumbs)
    end
    # A page listing a product type with ?taxon= would otherwise say
    # "Produtos" twice: once for /products, once as the type's section.
    crumbs.uniq { |crumb| crumb[:url] }
  end

  def append_dynamic_crumbs(crumbs)
    action_crumbs = controller_action_map.dig(request.params[:controller], request.params[:action])
    crumbs.concat(action_crumbs) if action_crumbs
    add_order_crumb(crumbs) if order_page?
  end

  # Defines dynamic breadcrumb mappings based on controller and action.
  # Users can extend this hash to add breadcrumbs for additional pages.
  def controller_action_map
    {
      "users" => {
        "show" => [ { name: t("spree.account"), url: helpers.account_path } ],
        "edit" => [
          { name: t("spree.account"), url: helpers.account_path },
          { name: t("spree.actions.edit"), url: helpers.edit_account_path }
        ]
      },
      "carts" => {
        "show" => [ { name: t("spree.cart"), url: helpers.cart_path } ]
      },
      "sacolinhas" => {
        "show" => [ { name: t("storefront.sacolinha.title"), url: helpers.sacolinha_path } ]
      },
      "user_sessions" => {
        "new" => [ { name: t("spree.login"), url: helpers.login_path } ]
      },
      "user_registrations" => {
        "new" => [ { name: t("spree.sign_up"), url: helpers.signup_path } ]
      },
      "user_passwords" => {
        "new" => [ { name: t("spree.forgot_password"), url: helpers.recover_password_path } ]
      },
      "products" => {
        "index" => [ { name: t("spree.products"), url: helpers.products_path } ]
      },
      "collections" => {
        "index" => [ collections_crumb ]
      },
      "checkouts" => {
        "edit" => [ { name: t("spree.checkout"), url: checkout_state_path(request.params[:action]) } ]
      }
    }
  end

  # The taxon a page sits under: the one it lists or, on a product page, the
  # one an admin picked as primary, else the product's collection, else its
  # type (Booster Box, Cartas Avulsas...).
  def crumb_taxon
    return @crumb_taxon if defined?(@crumb_taxon)

    @crumb_taxon = taxon || (product_taxon if product && product_page?)
  end

  def product_taxon
    product.primary_taxon ||
      product_taxon_in(Collections::TAXONOMY_NAME) ||
      product_taxon_in(TYPE_TAXONOMY_NAME)
  end

  def product_taxon_in(taxonomy_name)
    product.taxons.joins(:taxonomy).where(spree_taxonomies: { name: taxonomy_name }).where.not(parent_id: nil).first
  end

  # The trail follows the header, not Solidus's taxonomy tree. Each taxonomy's
  # root taxon is skipped: its listing is every product in the taxonomy, i.e.
  # every product, unfiltered. In its place goes the page the header offers
  # for that taxonomy — /colecoes for a collection, /products for a product
  # type. Cartas Avulsas and the countries are top-level in the header (the
  # countries have no page of their own), so they follow Início directly.
  # Taxonomies the header doesn't list keep the generator's trail.
  def add_taxon_crumbs(crumbs, taxon)
    trail = [ *taxon.ancestors, taxon ]

    case taxon.taxonomy.name
    when Collections::TAXONOMY_NAME
      crumbs << collections_crumb
    when TYPE_TAXONOMY_NAME
      crumbs << products_crumb unless trail.any? { |node| node.name == MainNavigationHelper::SINGLES_TAXON_NAME }
    when LanguageOrigins::TAXONOMY_NAME
      nil
    else
      add_product_crumb(crumbs)
      return crumbs.concat(trail.map { |node| taxon_crumb(node) })
    end

    crumbs.concat(trail.reject(&:root?).map { |node| taxon_crumb(node) })
  end

  def taxon_crumb(taxon)
    { name: taxon.name, url: helpers.taxon_seo_url(taxon) }
  end

  def collections_crumb
    { name: t("storefront.navigation.collections"), url: helpers.collections_path }
  end

  def products_crumb
    { name: t("spree.products"), url: helpers.products_path }
  end

  # Adds order and order number to breadcrumbs on the order show page.
  def add_order_crumb(crumbs)
    return unless order

    crumbs << { name: t("spree.orders"), url: helpers.account_path }
    crumbs << { name: order.number, url: helpers.order_path(order) }
  end

  # Adds a "Products" breadcrumb if it doesn’t already exist in the array.
  def add_product_crumb(crumbs)
    return if crumbs.any? { |crumb| crumb[:name] == t("spree.products") }

    crumbs << products_crumb
  end

  def order_page?
    request.params["controller"] == "orders" && request.params["action"] == "show"
  end

  def product_page?
    request.params["controller"] == "products" && request.params["action"] == "show"
  end
end
