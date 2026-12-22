import { Controller } from "@hotwired/stimulus"

// Delivery step: when the customer picks another shipping rate, show its
// freight and the resulting total in the order summary straight away. Both
// amounts come pre-formatted from the server (one pair per rate). The line's
// label says "Sacolinha" instead of "Frete" for "Guardar na Sacolinha".
export default class extends Controller {
  static targets = [ "shipping", "total", "shippingLabel" ]

  select({ params: { shipping, total, hold } }) {
    if (this.hasShippingTarget) this.shippingTarget.textContent = shipping
    if (this.hasTotalTarget) this.totalTarget.textContent = total
    if (this.hasShippingLabelTarget) {
      const label = this.shippingLabelTarget
      label.textContent = hold ? label.dataset.holdLabel : label.dataset.freightLabel
    }
  }
}
