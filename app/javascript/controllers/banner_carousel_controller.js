import { Controller } from "@hotwired/stimulus"

// Home banner (app/views/home/_featured_product_banner.html.erb): the arrows
// step through the products marked "Show on banner", wrapping around at
// either end. One slide shows at a time; the others stay in place, invisible
// and inert, so the banner keeps the tallest slide's height.
export default class extends Controller {
  static targets = ["slide"]

  connect() {
    this.index = 0
  }

  previous() {
    this.#show(this.index - 1)
  }

  next() {
    this.#show(this.index + 1)
  }

  #show(index) {
    const count = this.slideTargets.length
    this.index = (index + count) % count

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
  }
}
