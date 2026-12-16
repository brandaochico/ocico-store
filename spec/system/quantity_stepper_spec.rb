# frozen_string_literal: true

require 'solidus_starter_frontend_spec_helper'

RSpec.describe 'Quantity counter', type: :system, js: true do
  let!(:store) { create(:store) }
  let!(:product) { create(:product, name: "Solidus mug set") }

  def stock!(count)
    product.master.stock_items.update_all(count_on_hand: count)
  end

  def stepper_button(target)
    find(".quantity-stepper button[data-quantity-stepper-target='#{target}']")
  end

  def displayed_quantity
    find(".quantity-stepper [data-quantity-stepper-target='display']").text
  end

  context "on the product page" do
    it "goes from 1 up to the units on hand, and no further" do
      stock!(2)
      visit product_path(product)

      expect(displayed_quantity).to eq("1")
      expect(stepper_button("decrement")).to be_disabled

      stepper_button("increment").click
      expect(displayed_quantity).to eq("2")
      expect(stepper_button("increment")).to be_disabled
      expect(page).not_to have_field("quantity", type: "number")

      click_button "add-to-cart-button"
      expect(page).to have_css("#order_line_items_attributes_0_quantity[value='2']", visible: :hidden)
    end

    it "counts what's already in the cart against the stock" do
      stock!(2)
      visit product_path(product)
      stepper_button("increment").click
      click_button "add-to-cart-button"
      expect(page).to have_css(".cart-item") # let the add land before leaving

      visit product_path(product)
      expect(page).not_to have_css(".quantity-stepper")
      expect(page).to have_content(I18n.t("storefront.quantity_stepper.all_in_cart"))
      expect(page).to have_button("add-to-cart-button", disabled: true)
    end

    it "replaces the counter with a notice when there's no stock" do
      stock!(0)
      visit product_path(product)

      expect(page).not_to have_css(".quantity-stepper")
      expect(page).to have_content("Este produto não está disponível no momento.")
      expect(page).to have_button("add-to-cart-button", disabled: true)
    end
  end

  context "in the cart" do
    before do
      stock!(3)
      visit product_path(product)
      click_button "add-to-cart-button"
      expect(page).to have_css(".cart-item")
    end

    it "stops at the units on hand" do
      stepper_button("increment").click
      stepper_button("increment").click
      expect(displayed_quantity).to eq("3")
      expect(stepper_button("increment")).to be_disabled

      click_button I18n.t("spree.update")
      expect(page).to have_css("#order_line_items_attributes_0_quantity[value='3']", visible: :hidden)
    end

    it "removes the item when it goes down to 0" do
      stepper_button("decrement").click

      expect(page).not_to have_css(".cart-item")
      expect(page).to have_content(I18n.t("spree.your_cart_is_empty"))
    end
  end
end
