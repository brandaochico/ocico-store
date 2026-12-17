import { Controller } from "@hotwired/stimulus"

// Publishes, as --fill-viewport-height on the element, how much of the screen
// is left below the element's top when the page is scrolled to the top — the
// home page's featured row uses it to fill the first screen exactly. Measured
// rather than calculated in CSS because what sits above (header, breadcrumbs,
// a flash message) changes height with the screen width and the page.
export default class extends Controller {
  static values = { gap: { type: Number, default: 24 } }

  connect() {
    this.measure = this.measure.bind(this)
    this.measure()
    window.addEventListener("resize", this.measure)
    // Web fonts can change the header's height after the first paint.
    document.fonts?.ready.then(this.measure)
  }

  disconnect() {
    window.removeEventListener("resize", this.measure)
  }

  measure() {
    const top = this.element.getBoundingClientRect().top + window.scrollY
    const height = window.innerHeight - top - this.gapValue
    this.element.style.setProperty("--fill-viewport-height", `${height}px`)
  }
}
