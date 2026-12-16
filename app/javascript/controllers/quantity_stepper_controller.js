import { Controller } from "@hotwired/stimulus"

// The "− n +" quantity counter (shared/_quantity_stepper) on the product page
// and in the cart. The number lives in a hidden field, so it can only change
// through the buttons, and never past `min`/`max` (max = units in stock;
// absent means the variant doesn't track inventory).
//
// On the product page the stock depends on the selected variant: every
// variant radio (or the hidden master field) carries data-stock and
// data-sold-out, and syncVariant swaps the counter for a message and disables
// the add-to-cart button when there's nothing left to add.
//
// In the cart, submitOnZero submits the cart form when the counter reaches 0,
// which removes the line item.
export default class extends Controller {
  static targets = ["input", "display", "decrement", "increment", "counter", "soldOut", "allInCart", "submit"]
  static values = {
    min: { type: Number, default: 1 },
    max: { type: Number, default: Infinity },
    submitOnZero: Boolean
  }

  connect() {
    const variant = this.element.closest("form")?.querySelector(
      "[data-js='variant-radio']:checked, input[type='hidden'][name='variant_id']"
    )
    if (variant) this.applyVariant(variant)
    this.render()
  }

  decrement() {
    this.setQuantity(this.quantity - 1)
  }

  increment() {
    this.setQuantity(this.quantity + 1)
  }

  // change@document: the variant radios sit outside this controller's element.
  syncVariant(event) {
    if (event.target.matches("[data-js='variant-radio']")) {
      this.applyVariant(event.target)
      this.render()
    }
  }

  applyVariant(variant) {
    const stock = variant.dataset.stock
    this.maxValue = stock === "" || stock === undefined ? Infinity : Number(stock)
    this.soldOut = variant.dataset.soldOut === "true"
    if (this.maxValue >= this.minValue) {
      this.inputTarget.value = Math.min(Math.max(this.quantity, this.minValue), this.maxValue)
    }
  }

  setQuantity(value) {
    const quantity = Math.min(Math.max(value, this.minValue), this.maxValue)
    if (quantity === this.quantity) return

    this.inputTarget.value = quantity
    this.inputTarget.dispatchEvent(new Event("change", { bubbles: true }))
    this.render()

    if (this.submitOnZeroValue && quantity === 0) {
      this.element.closest("form")?.requestSubmit()
    }
  }

  render() {
    const quantity = this.quantity
    this.displayTarget.textContent = quantity
    this.decrementTarget.disabled = quantity <= this.minValue
    this.incrementTarget.disabled = quantity >= this.maxValue

    // Product page only: nothing left to add for this variant.
    if (!this.hasCounterTarget) return
    const unavailable = this.maxValue < this.minValue
    this.counterTarget.hidden = unavailable
    if (this.hasSoldOutTarget) this.soldOutTarget.hidden = !(unavailable && this.soldOut)
    if (this.hasAllInCartTarget) this.allInCartTarget.hidden = !(unavailable && !this.soldOut)
    if (this.hasSubmitTarget) this.submitTarget.disabled = unavailable
  }

  get quantity() {
    return parseInt(this.inputTarget.value, 10) || 0
  }
}
