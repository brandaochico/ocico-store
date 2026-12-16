import { Controller } from "@hotwired/stimulus"

// The product page's prices — under the name and on the add-to-cart button —
// follow the variant picked with the tabs (variant_tabs_controller.js checks
// the hidden variant radio; its data-price is that variant's price). Replaces
// the starter theme's product.js, which bound on DOMContentLoaded and so did
// nothing after a Turbo navigation, and never touched the button's price.
export default class extends Controller {
  static targets = ["amount"]

  update(event) {
    const radio = event.target
    if (!radio.matches("[data-js='variant-radio']") || !radio.dataset.price) return

    this.amountTargets.forEach((amount) => {
      amount.innerHTML = radio.dataset.price // display_price markup, built by the server
      if (amount.hasAttribute("content") && radio.dataset.priceAmount) {
        amount.setAttribute("content", radio.dataset.priceAmount)
      }
    })
  }
}
