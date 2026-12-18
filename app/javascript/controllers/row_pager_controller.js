import { Controller } from "@hotwired/stimulus"

// A home page row of product cards (home/_collection, paged): from md up, the
// arrows at its sides scroll it a page — as many whole cards as fit — at a
// time; each arrow hides at its end (not circular) and both when everything
// fits. On phones the arrows never show (CSS): the row scrolls with a finger.
// Cards snap to the row's start (snap-start), so a page always lands on one.
export default class extends Controller {
  static targets = ["track", "previous", "next"]

  connect() {
    this.update()
    this.resize = new ResizeObserver(() => this.update())
    this.resize.observe(this.trackTarget)
  }

  disconnect() {
    this.resize?.disconnect()
    cancelAnimationFrame(this.frame)
  }

  previous() {
    this.trackTarget.scrollBy({ left: -this.#page, behavior: "smooth" })
  }

  next() {
    this.trackTarget.scrollBy({ left: this.#page, behavior: "smooth" })
  }

  // On scroll (once a frame) and resize: an arrow shows while there's more
  // that way.
  update() {
    cancelAnimationFrame(this.frame)
    this.frame = requestAnimationFrame(() => {
      const { scrollLeft, scrollWidth, clientWidth } = this.trackTarget
      this.previousTarget.hidden = scrollLeft <= 1
      this.nextTarget.hidden = scrollLeft + clientWidth >= scrollWidth - 1
    })
  }

  // The cards that fit whole, each with the space after it. The small
  // allowance: four cards fit exactly, which sub-pixel widths can make 3.999.
  get #page() {
    const [first, second] = this.trackTarget.children
    if (!first) return this.trackTarget.clientWidth

    const step = second ? second.offsetLeft - first.offsetLeft : first.offsetWidth
    const style = getComputedStyle(this.trackTarget)
    const room = this.trackTarget.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight)
    return Math.max(1, Math.floor((room + step - first.offsetWidth) / step + 0.05)) * step
  }
}
