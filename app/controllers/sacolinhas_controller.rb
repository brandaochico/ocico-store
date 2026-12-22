# frozen_string_literal: true

# The Sacolinha page (/sacolinha): the customer's held items, by purchase,
# to pick from and ship together for one freight (see app/models/sacolinha.rb).
#
# - #show     the page
# - #freight  the order summary's freight options for the picked items and a
#             CEP, fetched by sacolinha_controller.js as either changes
# - #item     one item's details, in the page's modal (a Turbo frame)
class SacolinhasController < StoreController
  before_action :require_login

  def show
    @bag = bag
  end

  def freight
    line_items = bag.available_line_items(params[:line_item_ids])
    zipcode = self.class.normalize_cep(params[:cep])

    rates = Sacolinha::FreightEstimate.new(line_items:, zipcode:).rates if line_items && zipcode
    render partial: "sacolinhas/freight_options",
      locals: { rates:, zipcode:, items_picked: line_items.present? }
  end

  def item
    @entry = bag.find_entry(params[:id]) or raise ActiveRecord::RecordNotFound

    render layout: !turbo_frame_request?
  end

  # "92020300" or "92020-300" → "92020-300"; nil for anything else.
  def self.normalize_cep(value)
    digits = value.to_s.gsub(/\D/, "")
    "#{digits[0, 5]}-#{digits[5, 3]}" if digits.length == 8
  end

  private

  def bag
    @bag ||= Sacolinha::Bag.new(spree_current_user)
  end

  # The bag lives in the customer's account.
  def require_login
    return if spree_current_user

    session["spree_user_return_to"] = request.fullpath if request.get? && !turbo_frame_request?
    flash[:notice] = t("storefront.sacolinha.login")
    redirect_to login_path
  end

  def accurate_title
    t("storefront.sacolinha.title")
  end
end
