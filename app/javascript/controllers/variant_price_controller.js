import { Controller } from "@hotwired/stimulus"

// The product page's prices — under the name and on the add-to-cart button —
// follow the variant picked with the tabs (variant_tabs_controller.js checks
// the hidden variant radio; its data-price is that variant's price). Replaces
// the starter theme's product.js, which bound on DOMContentLoaded and so did
// nothing after a Turbo navigation, and never touched the button's price.
//
// A variant on sale (its radio's data-original-price holds the struck-through
// price's markup, blank otherwise) shows that price above the header's, and
// the header's price takes its sale look — the classes in its
// data-sale-class/data-regular-class (products/_product_header). The
// button's price stays as it is: it's the price paid either way.
//
// The line above the name about the units left (StockNoticeHelper) follows
// too: each radio's data-stock-notice holds its markup, blank for none.
export default class extends Controller {
  static targets = ["amount", "salePrice", "original", "originalAmount", "stockNotice"]

  update(event) {
    const radio = event.target
    if (!radio.matches("[data-js='variant-radio']") || !radio.dataset.price) return

    this.amountTargets.forEach((amount) => {
      amount.innerHTML = radio.dataset.price // display_price markup, built by the server
      if (amount.hasAttribute("content") && radio.dataset.priceAmount) {
        amount.setAttribute("content", radio.dataset.priceAmount)
      }
    })

    const notice = radio.dataset.stockNotice || ""
    this.stockNoticeTargets.forEach((target) => { target.innerHTML = notice })

    const original = radio.dataset.originalPrice || ""
    this.originalAmountTargets.forEach((amount) => { amount.innerHTML = original })
    this.originalTargets.forEach((element) => element.classList.toggle("hidden", !original))
    this.salePriceTargets.forEach((price) => {
      const [on, off] = original
        ? [price.dataset.saleClass, price.dataset.regularClass]
        : [price.dataset.regularClass, price.dataset.saleClass]
      price.classList.remove(...off.split(" "))
      price.classList.add(...on.split(" "))
    })
  }
}
