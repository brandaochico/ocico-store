import { Controller } from "@hotwired/stimulus"

// The selected variant's options spelled out under the product's price
// (cart_line_items/_variant_summary). Follows the hidden variant radio, which
// the variant tabs check (variant_tabs_controller.js); bound on document
// because the radios live outside this element. A line for an option the
// selected variant doesn't have is hidden, not left showing the last one's.
export default class extends Controller {
  static targets = ["line"]

  update(event) {
    if (!event.target.matches("[data-js='variant-radio']")) return

    const presentations = JSON.parse(event.target.dataset.optionPresentations || "{}")
    this.lineTargets.forEach((line) => {
      const presentation = presentations[line.dataset.optionType]
      line.hidden = !presentation
      line.querySelector("[data-variant-summary-target='value']").textContent = presentation || ""
    })
  }
}
