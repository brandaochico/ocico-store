import { Controller } from "@hotwired/stimulus"

// The home page's carousels — the product banner
// (app/views/home/_featured_product_banner.html.erb) and the top banners
// (_top_banners.html.erb): the arrows step through the slides, wrapping
// around at either end. One slide shows at a time; the others stay in place,
// invisible and inert, so the banner keeps the tallest slide's height. A
// slide with a data-banner-color paints the carousel that colour, and the
// element's own CSS transition fades it from the last one's.
//
// Optional, both used by the top banners only:
// - dot targets, one per slide, in order: the current one gets
//   aria-current="true", and clicking one (go, with its index param) shows
//   its slide.
// - an interval value (ms): the carousel moves on to the next slide by
//   itself that often, wrapping around. Every slide change — automatic or by
//   hand — starts the wait over, so a slide picked by hand stays the full
//   interval.
export default class extends Controller {
  static targets = ["slide", "dot"]
  static values = { interval: Number }

  connect() {
    this.index = 0
    this.#schedule()
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  previous() {
    this.#show(this.index - 1)
  }

  next() {
    this.#show(this.index + 1)
  }

  go(event) {
    this.#show(event.params.index)
  }

  #show(index) {
    const count = this.slideTargets.length
    this.index = (index + count) % count

    const color = this.slideTargets[this.index].dataset.bannerColor
    if (color) this.element.style.backgroundColor = color

    this.slideTargets.forEach((slide, position) => {
      const hidden = position !== this.index
      slide.classList.toggle("invisible", hidden)
      slide.classList.toggle("opacity-0", hidden)
      slide.inert = hidden
      if (hidden) {
        slide.setAttribute("aria-hidden", "true")
      } else {
        slide.removeAttribute("aria-hidden")
      }
    })

    this.dotTargets.forEach((dot, position) => {
      dot.setAttribute("aria-current", position === this.index)
    })

    this.#schedule()
  }

  #schedule() {
    clearTimeout(this.timer)
    if (this.intervalValue > 0) {
      this.timer = setTimeout(() => this.next(), this.intervalValue)
    }
  }
}
