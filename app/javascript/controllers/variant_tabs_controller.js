import { Controller } from "@hotwired/stimulus"

// Variant tabs over the product gallery (products/_product_gallery): one
// folder-style tab per variant, each showing that variant's photos.
//
// The tabs are how a variant is picked for purchase: picking one checks the
// matching hidden variant radio (cart_line_items/_product_variants), which is
// what the add-to-cart form sends. That radio's change event updates the
// price, the quantity counter's stock limit and the variant summary under the
// price. syncFromVariant switches the tab when the radio changes some other
// way (bound on document: the radios live outside this element).
//
// ?variante=<id> opens the page on that variant's tab: a listing card
// (product_card_controller.js) links there once it's been switched to it.
// Read here, not on the server, because the page is fragment-cached whole.
export default class extends Controller {
  static targets = ["tab", "panel"]

  connect() {
    const id = new URLSearchParams(window.location.search).get("variante")
    const tab = id && this.tabTargets.find((tab) => tab.dataset.variantId === id)
    if (!tab || tab.getAttribute("aria-selected") === "true") return

    this.activate(tab)
    this.selectVariant(tab)
  }

  select(event) {
    const tab = event.currentTarget
    this.activate(tab)
    this.selectVariant(tab)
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

  selectVariant(tab) {
    const radio = document.querySelector(`[data-js='variant-radio'][value="${tab.dataset.variantId}"]`)
    if (radio && !radio.checked) radio.click()
  }
}
