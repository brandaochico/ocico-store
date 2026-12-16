import { Controller } from "@hotwired/stimulus"

// The selected variant's options spelled out under the product's price
// (cart_line_items/_variant_summary). Follows the hidden variant radio, which
// the variant tabs check (variant_tabs_controller.js); bound on document
// because the radios live outside this element.
export default class extends Controller {
  static targets = ["value"]

  update(event) {
    if (!event.target.matches("[data-js='variant-radio']")) return

    const presentations = JSON.parse(event.target.dataset.optionPresentations || "{}")
    this.valueTargets.forEach((value) => {
      const presentation = presentations[value.dataset.optionType]
      if (presentation) value.textContent = presentation
    })
  }
}
