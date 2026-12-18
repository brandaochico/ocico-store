import { Controller } from "@hotwired/stimulus"

// A listing's product card (ProductCardComponent, browsable; .product-card in
// application.tailwind.css).
//
// Variants: the arrows, or a sideways swipe on a touch screen, go through the
// product's variants (the product page's tabs) round and round — past the
// last back to the first, and the other way. The card's photo, its price and
// both links (to the page open on that variant's tab) follow.
//
// Photos: hovering with a mouse shows the variant's photos in turn, each for
// PHOTO_MS, cross-fading, with a dot per photo (the current one pink); leaving
// goes back to its first. Never on touch screens. Only the photo on show
// loads with the page; each other one loads when it's about to show, and the
// fade waits for it.
const PHOTO_MS = 1500
const SWIPE = 40 // px sideways that count as a swipe
const CLICK_AFTER_SWIPE_MS = 400

export default class extends Controller {
  static targets = ["photo", "link", "price", "dots"]
  static values = { variants: Array }

  connect() {
    this.variant = 0
    this.photo = 0
    if (!this.hasPhotoTarget) return

    // Two stacked layers: the next photo fades in on the one not showing.
    this.front = this.photoTarget
    this.back = this.front.cloneNode(false)
    this.back.removeAttribute("itemprop")
    this.back.removeAttribute("data-product-card-target")
    this.back.removeAttribute("src")
    this.back.alt = ""
    this.back.style.opacity = "0"
    this.front.after(this.back)
  }

  disconnect() {
    this.#stopSlideshow()
    this.back?.remove()
  }

  // --- variants

  previous() {
    this.#showVariant(this.variant - 1)
  }

  next() {
    this.#showVariant(this.variant + 1)
  }

  #showVariant(index) {
    const count = this.variantsValue.length
    if (count < 2) return

    this.variant = (index + count) % count
    const { url } = this.variantsValue[this.variant]
    this.linkTargets.forEach((link) => { link.href = url })
    this.priceTargets.forEach((price, position) => { price.hidden = position !== this.variant })

    this.photo = 0
    this.#show(this.#photos[0])
    this.#renderDots()
    if (this.hovering) this.#startSlideshow()
  }

  get #photos() {
    return this.variantsValue[this.variant]?.photos || []
  }

  // --- hover: lift (CSS) and the photos in turn

  hover(event) {
    if (event.pointerType !== "mouse") return

    this.hovering = true
    this.element.classList.add("product-card--hovered")
    this.#renderDots()
    this.#startSlideshow()
  }

  leave(event) {
    if (event.pointerType !== "mouse") return

    this.hovering = false
    this.element.classList.remove("product-card--hovered")
    this.#stopSlideshow()
    if (this.photo !== 0) {
      this.photo = 0
      this.#show(this.#photos[0])
    }
    this.#renderDots()
  }

  #startSlideshow() {
    this.#stopSlideshow()
    if (this.#photos.length < 2) return

    this.#preload(this.#photos[1])
    this.timer = setInterval(() => {
      const photos = this.#photos
      this.photo = (this.photo + 1) % photos.length
      this.#show(photos[this.photo])
      this.#preload(photos[(this.photo + 1) % photos.length])
      this.#renderDots()
    }, PHOTO_MS)
  }

  #stopSlideshow() {
    clearInterval(this.timer)
  }

  // A dot per photo of the variant shown, while hovered and only when it has
  // more than one.
  #renderDots() {
    if (!this.hasDotsTarget) return

    const count = this.hovering ? this.#photos.length : 0
    if (this.dotsTarget.children.length !== count) {
      this.dotsTarget.replaceChildren(...Array.from({ length: count }, () => {
        const dot = document.createElement("span")
        dot.className = "product-card__dot"
        return dot
      }))
    }
    this.dotsTarget.hidden = count < 2
    Array.from(this.dotsTarget.children).forEach((dot, index) => {
      dot.classList.toggle("product-card__dot--current", index === this.photo)
    })
  }

  // --- the photo

  // Fades the photo in on the layer not showing, once it's decoded; a later
  // call wins over one still loading.
  async #show(photo) {
    if (!photo || !this.back) return

    const token = (this.showing = (this.showing || 0) + 1)
    const incoming = this.back
    incoming.className = `${this.#baseClasses} ${photo.fit}`
    incoming.alt = photo.alt
    if (incoming.getAttribute("src") !== photo.src) incoming.src = photo.src
    try { await incoming.decode() } catch { /* still shown: the fade just doesn't wait */ }
    if (token !== this.showing) return

    incoming.style.opacity = "1"
    this.front.style.opacity = "0"
    this.back = this.front
    this.front = incoming
  }

  #preload(photo) {
    if (photo) new Image().src = photo.src
  }

  get #baseClasses() {
    return "product-card__photo absolute inset-0 h-full w-full"
  }

  // --- touch: a sideways swipe anywhere on the card changes variants

  touchStart(event) {
    if (event.pointerType === "mouse") return
    this.touch = { x: event.clientX, y: event.clientY }
  }

  touchEnd(event) {
    if (!this.touch || event.pointerType === "mouse") return

    const dx = event.clientX - this.touch.x
    const dy = event.clientY - this.touch.y
    this.touch = null
    if (this.variantsValue.length < 2 || Math.abs(dx) < SWIPE || Math.abs(dx) < Math.abs(dy) * 1.5) return

    this.swipedAt = performance.now()
    dx < 0 ? this.next() : this.previous()
  }

  touchCancel() {
    this.touch = null
  }

  // A swipe that ends over a link isn't a tap on it.
  click(event) {
    if (this.swipedAt && performance.now() - this.swipedAt < CLICK_AFTER_SWIPE_MS) {
      event.preventDefault()
      event.stopPropagation()
    }
  }
}
