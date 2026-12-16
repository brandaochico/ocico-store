import { Controller } from "@hotwired/stimulus"

// Variant tabs over the product gallery (products/_product_gallery): one
// folder-style tab per variant, each showing that variant's photos.
//
// Kept in step with the purchase options both ways, so the photos on screen
// are always of the variant that goes in the cart:
// - picking a tab clicks that variant's option values in the option selector
//   (cart_line_items/product_selection), whose legacy script then checks the
//   matching hidden variant radio;
// - that radio's change event (whoever caused it) switches the tab
//   (syncFromVariant, bound on document: the radios live outside this element).
export default class extends Controller {
  static targets = ["tab", "panel"]

  select(event) {
    const tab = event.currentTarget
    this.activate(tab)
    this.selectOptions(tab)
  }

  syncFromVariant(event) {
    if (!event.target.matches("[data-js='variant-radio']")) return

    const tab = this.tabTargets.find((tab) => tab.dataset.variantId === event.target.value)
    if (tab) this.activate(tab)
  }

  // Arrow keys move between tabs, as WAI-ARIA's tabs pattern expects.
  navigate(event) {
    const step = { ArrowRight: 1, ArrowLeft: -1 }[event.key]
    if (!step) return

    event.preventDefault()
    const tabs = this.tabTargets
    const next = tabs[(tabs.indexOf(event.currentTarget) + step + tabs.length) % tabs.length]
    next.focus()
    next.click()
  }

  activate(selected) {
    this.tabTargets.forEach((tab, index) => {
      const active = tab === selected
      tab.setAttribute("aria-selected", active)
      tab.tabIndex = active ? 0 : -1
      this.panelTargets[index].hidden = !active
    })
  }

  // Option types in order: choosing the first one can reset the ones after it
  // (the selector hides combinations that don't exist), so later ones go last.
  selectOptions(tab) {
    JSON.parse(tab.dataset.variantTabsOptionValues || "[]").forEach((id, index) => {
      const input = document.querySelector(`input[data-option-index="${index}"][value="${id}"]`)
      if (input && !input.checked) input.click()
    })
  }
}
