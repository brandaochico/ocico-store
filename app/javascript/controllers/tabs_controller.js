import { Controller } from "@hotwired/stimulus"

// Folder-style tabs (.folder-tabs in application.tailwind.css), following
// WAI-ARIA's tabs pattern: one role="tab" button per role="tabpanel", paired
// by position; picking a tab shows its panel and hides the others, and the
// arrow keys move between tabs. The server renders which tab starts selected.
//
// With a param value, the selected tab's data-tab is kept in the address
// (?<param>=<tab>), so reloading or sharing the page opens the same tab; the
// first tab is the plain address. The account page (users/show) uses
// ?aba=editar this way.
//
// variant_tabs_controller.js extends this for the product gallery.
export default class extends Controller {
  static targets = ["tab", "panel"]
  static values = { param: String }

  select(event) {
    this.activate(event.currentTarget)
    if (this.hasParamValue) this.remember(event.currentTarget)
  }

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

  remember(tab) {
    const url = new URL(window.location.href)
    if (tab === this.tabTargets[0]) {
      url.searchParams.delete(this.paramValue)
    } else {
      url.searchParams.set(this.paramValue, tab.dataset.tab)
    }
    window.history.replaceState(window.history.state, "", url)
  }
}
