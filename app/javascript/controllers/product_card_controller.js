import { Controller } from "@hotwired/stimulus"

// A listing's product card (ProductCardComponent, browsable; .product-card in
// application.tailwind.css).
//
// Variants: the arrows, or a sideways swipe on a touch screen, go through the
// product's variants (the product page's tabs) round and round — past the
// last back to the first, and the other way. The card's photo, its price and
// both links (to the page open on that variant's tab) follow. The photo slides:
// "next" pushes the shown one out to the left and the next variant's in from
// the right, "previous" the other way (a swipe goes the way the finger did).
// The "🔥 Última unidade!" tag shows for the variants with one unit left. In a
// home row, which scrolls sideways from md up, a swipe there is the row's: the
// card leaves it alone (and .product-card--in-row gives the browser back the
// sideways pan).
//
// Photos: hovering with a mouse shows the variant's photos in turn, each for
// PHOTO_MS, cross-fading, with a dot per photo (the current one pink); leaving
// goes back to its first. Never on touch screens. Only the photo on show
// loads with the page; each other one loads when it's about to show, and the
// fade waits for it.
const PHOTO_MS = 1500
const SLIDE_MS = 350
const SWIPE = 40 // px sideways that count as a swipe
const CLICK_AFTER_SWIPE_MS = 400
const ROW_SCROLLS = "(min-width: 48rem)" // Tailwind's md: home/_collection scrolls sideways

export default class extends Controller {
  static targets = ["photo", "link", "price", "dots", "lastUnit"]
  static values = { variants: Array, inRow: Boolean }

  connect() {
    this.variant = 0
    this.photo = 0
    if (!this.hasPhotoTarget) return

    // Two stacked layers: the next photo fades or slides in on the one not
    // showing.
    this.front = this.photoTarget
    this.clone = this.front.cloneNode(false)
    this.clone.removeAttribute("itemprop")
    this.clone.removeAttribute("data-product-card-target")
    this.clone.removeAttribute("src")
    this.clone.alt = ""
    this.clone.style.opacity = "0"
    this.front.after(this.clone)
    this.back = this.clone
  }

  disconnect() {
    this.#stopSlideshow()
    this.#settle()
    clearTimeout(this.slideTimer)
    // Back to the page's own photo, the way Turbo's cache should keep it.
    this.photoTarget.style.cssText = ""
    this.clone?.remove()
  }

  // --- variants

  previous() {
    this.#showVariant(this.variant - 1, -1)
  }

  next() {
    this.#showVariant(this.variant + 1, 1)
  }

  #showVariant(index, direction) {
    const count = this.variantsValue.length
    if (count < 2) return

    this.variant = (index + count) % count
    const { url, lastUnit } = this.variantsValue[this.variant]
    this.linkTargets.forEach((link) => { link.href = url })
    this.lastUnitTargets.forEach((tag) => { tag.hidden = !lastUnit })
    this.priceTargets.forEach((price, position) => { price.hidden = position !== this.variant })

    this.photo = 0
    this.#slide(this.#photos[0], direction)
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
    const incoming = await this.#load(photo)
    if (!incoming) return

    incoming.style.opacity = "1"
    this.front.style.opacity = "0"
    this.#swap()
  }

  // Slides the photo in on the layer not showing, from the side `direction`
  // points to (1: from the right), pushing the shown one out the other side.
  async #slide(photo, direction) {
    const incoming = await this.#load(photo)
    if (!incoming) return

    const outgoing = this.front
    for (const layer of [ incoming, outgoing ]) layer.style.transition = "none"
    incoming.style.transform = `translateX(${direction * 100}%)`
    incoming.style.opacity = "1"
    void incoming.offsetWidth // start from there, not from where it was

    const slide = `transform ${SLIDE_MS}ms ease-in-out`
    incoming.style.transition = slide
    outgoing.style.transition = slide
    incoming.style.transform = "translateX(0)"
    outgoing.style.transform = `translateX(${-direction * 100}%)`
    this.#swap()
    this.slideTimer = setTimeout(() => this.#settle(), SLIDE_MS)
  }

  // Puts the photo on the layer not showing and waits for it to decode; a
  // later call wins over one still loading (null for the one that lost). A
  // slide still running is finished first.
  async #load(photo) {
    if (!photo || !this.back) return null

    const token = (this.showing = (this.showing || 0) + 1)
    clearTimeout(this.slideTimer)
    this.#settle()
    const incoming = this.back
    incoming.className = `${this.#baseClasses} ${photo.fit}`
    incoming.alt = photo.alt
    if (incoming.getAttribute("src") !== photo.src) incoming.src = photo.src
    try { await incoming.decode() } catch { /* still shown: the change just doesn't wait */ }
    return token === this.showing ? incoming : null
  }

  // The layer just brought in is the one showing now.
  #swap() {
    [ this.front, this.back ] = [ this.back, this.front ]
  }

  // After a slide: the layer pushed out goes back, hidden, to where the next
  // fade or slide expects it, without animating its way there.
  #settle() {
    if (!this.back || !this.front) return

    const hidden = this.back
    hidden.style.transition = "none"
    hidden.style.opacity = "0"
    hidden.style.transform = ""
    this.front.style.transform = ""
    void hidden.offsetWidth
    hidden.style.transition = ""
    this.front.style.transition = ""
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
    if (this.inRowValue && window.matchMedia(ROW_SCROLLS).matches) return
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
