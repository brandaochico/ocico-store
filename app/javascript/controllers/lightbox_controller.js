import { Controller } from "@hotwired/stimulus"

// The product photo viewer (products/_lightbox.html.erb), opened by a gallery
// (product_gallery_controller.js) with a "product-gallery:open" event carrying
// that gallery's photos, the one to start on and a callback that keeps the
// gallery on the photo last seen here.
//
// The <img> fills the screen, less a margin, and shows its photo whole
// (object-contain), so the photo itself is a rectangle centred in it:
// #photo() works out where. Zoom and pan are one transform on the <img>,
// scale `scale` about its centre, then moved by (x, y); "outside the photo"
// is outside that rectangle as transformed, never the element's box.
//
// Desktop: a click on the photo zooms it to the page magnifier's
// magnification (2x at least, one photo pixel per screen pixel when that is
// more) and the photo follows the mouse across the whole screen, an edge
// reached with the mouse still ZOOM_SLACK in from the screen's; another click
// zooms back out. The mouse wheel (or a trackpad's pinch or scroll) zooms in
// and out gradually, from 1x up to MAX_ZOOM, the photo still following the
// mouse. Touch: pinch (scale about the fingers' midpoint), drag a
// zoomed photo, double-tap to zoom at the tap or back out, swipe sideways
// on an unzoomed photo to change photos. The dialog has touch-action: none,
// so the browser never zooms or scrolls the page underneath.
//
// It opens loading (lightbox--loading): only "Carregando fotos..." and the X,
// until every photo of the gallery has loaded at both sizes — the page's and
// the full-size zoom one. Then it shows the photo, and the arrows, swipes and
// zoom work; till then they do nothing, so paging never lands on a photo still
// loading. Photos already loaded (the viewer opened before) skip the wait.
const ZOOM_SLACK = 0.2
const MAX_ZOOM = 6
const TOUCH_MAX_ZOOM = 4
const DOUBLE_TAP_ZOOM = 2.5
const DOUBLE_TAP_MS = 300
const TAP_SLOP = 10 // px a finger may wander and still be tapping
const SWIPE = 60 // px sideways that change photos
const ANIMATION_MS = 200
const WHEEL_SPEED = 0.0015 // zoom per pixel of wheel: one mouse notch is ~15%
const WHEEL_NOTCH = 40 // px: a delta this big is a mouse notch, not a trackpad's glide

export default class extends Controller {
  static targets = ["image", "previous", "next", "closeButton"]

  connect() {
    this.images = []
    this.index = 0
    this.loaded = new Set() // zoom URLs already downloaded
    this.pointers = new Map() // touch pointer id -> { x, y }
    this.#reset()
  }

  disconnect() {
    if (this.element.open) this.element.close()
  }

  // --- opening, closing, changing photos

  open({ detail: { images, index, select } }) {
    if (!images?.length) return

    this.images = images
    this.onSelect = select
    this.element.showModal()
    document.documentElement.classList.add("overflow-hidden")

    const opening = this.opening = {}
    const urls = images.flatMap(({ url, zoomUrl }) => [ url, zoomUrl ]).filter(Boolean)
    if (urls.every((url) => this.loaded.has(url))) return this.#show(index ?? 0)

    this.imageTarget.removeAttribute("src") // never the last photo shown, even for a moment
    this.element.classList.add("lightbox--loading")
    Promise.all(urls.map((url) => this.#load(url))).then(() => {
      if (this.opening !== opening || !this.element.open) return

      this.element.classList.remove("lightbox--loading")
      this.#show(index ?? 0)
    })
  }

  get loading() {
    return this.element.classList.contains("lightbox--loading")
  }

  close() {
    this.element.close()
  }

  // The dialog's own "close" event: the X, a click outside, Esc.
  closed() {
    document.documentElement.classList.remove("overflow-hidden")
    this.element.style.cursor = ""
    this.pointers.clear()
    this.#reset()
    this.onSelect = null
    this.opening = null
    this.element.classList.remove("lightbox--loading")
  }

  previous() {
    if (this.loading) return
    if (this.index > 0) this.#show(this.index - 1)
  }

  next() {
    if (this.loading) return
    if (this.index < this.images.length - 1) this.#show(this.index + 1)
  }

  key(event) {
    if (event.key === "ArrowLeft") this.previous()
    if (event.key === "ArrowRight") this.next()
  }

  resized() {
    if (this.element.open) this.#reset()
  }

  // --- mouse

  click(event) {
    if (event.target.closest("button") || this.loading) return
    if (this.pointerType === "touch") {
      // Taps on the photo are handled as gestures (double-tap); a finger that
      // pinched, dragged or swiped wasn't tapping at all.
      if (!this.moved && !this.#inside(event)) this.close()
      return
    }

    if (!this.#inside(event)) return this.close()
    if (this.scale > 1) {
      this.#animate(() => this.#reset())
    } else {
      this.#animate(() => {
        this.scale = this.#mouseZoom()
        this.#follow(event)
      })
    }
    this.#cursor(event)
  }

  // Over the photo, what a click would do; elsewhere a click closes.
  #cursor(event) {
    this.element.style.cursor = this.#inside(event) ? (this.scale > 1 ? "zoom-out" : "zoom-in") : ""
  }

  // Zooms by how far the wheel turned, about the mouse as the photo follows
  // it. A mouse's notches are eased over a short animation; a trackpad sends
  // many small deltas, which already make a smooth zoom on their own. Never
  // passive: the browser would otherwise scroll or, for a trackpad pinch
  // (ctrlKey), zoom the page.
  wheel(event) {
    event.preventDefault()
    if (this.loading) return
    const pixels = event.deltaMode === WheelEvent.DOM_DELTA_LINE ? event.deltaY * 16 : event.deltaY
    const zoom = () => {
      this.scale = this.#clampScale(this.scale * Math.exp(-pixels * WHEEL_SPEED), MAX_ZOOM)
      if (this.scale < 1.01) return this.#reset()
      this.#follow(event)
    }
    Math.abs(pixels) >= WHEEL_NOTCH ? this.#animate(zoom, ANIMATION_MS / 2) : zoom()
    this.#cursor(event)
  }

  // --- pointers (the mouse following, every touch gesture)

  pointerDown(event) {
    if (event.target.closest("button") || this.loading) return
    this.pointerType = event.pointerType
    if (event.pointerType !== "touch") return

    if (this.pointers.size === 0) this.moved = false
    this.pointers.set(event.pointerId, { x: event.clientX, y: event.clientY })
    this.#startGesture()
  }

  pointerMove(event) {
    if (this.loading) return
    if (event.pointerType !== "touch") {
      if (this.scale > 1) this.#follow(event)
      this.#cursor(event)
      return
    }
    if (!this.pointers.has(event.pointerId)) return

    this.pointers.set(event.pointerId, { x: event.clientX, y: event.clientY })
    if (this.pointers.size >= 2) {
      this.#pinch()
    } else {
      this.#drag()
    }
  }

  pointerUp(event) {
    if (event.pointerType !== "touch" || !this.pointers.has(event.pointerId)) return

    const point = this.pointers.get(event.pointerId)
    this.pointers.delete(event.pointerId)
    if (this.pointers.size > 0) return this.#startGesture() // a pinch became a drag

    if (this.scale < 1.05) {
      this.#settleSwipe()
    } else {
      this.#apply()
    }
    if (!this.moved) this.#tap(point)
  }

  // --- touch gestures

  // Where every gesture measures from: the fingers down now and the photo's
  // transform when they went down, so a pinch that loses a finger carries on
  // as a drag from there instead of jumping.
  #startGesture() {
    const [a, b] = [...this.pointers.values()]
    this.gesture = { start: { ...a }, scale: this.scale, x: this.x, y: this.y }
    if (b) {
      this.moved = true
      this.gesture.distance = Math.hypot(b.x - a.x, b.y - a.y) || 1
      this.gesture.midpoint = { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 }
    }
  }

  // Scales about the midpoint: the photo point that was under the fingers'
  // midpoint stays under it as they spread, close and move.
  #pinch() {
    const [a, b] = [...this.pointers.values()]
    const { distance, midpoint, scale, x, y } = this.gesture
    if (!distance) return this.#startGesture()

    const now = { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 }
    const centre = this.#centre()
    this.scale = this.#clampScale(scale * Math.hypot(b.x - a.x, b.y - a.y) / distance, TOUCH_MAX_ZOOM)
    this.x = now.x - centre.x - this.scale * (midpoint.x - centre.x - x) / scale
    this.y = now.y - centre.y - this.scale * (midpoint.y - centre.y - y) / scale
    this.#clampPosition()
    this.#apply()
  }

  // Moves a zoomed photo with the finger; an unzoomed one slides sideways
  // after it, the start of a swipe.
  #drag() {
    const [finger] = this.pointers.values()
    const dx = finger.x - this.gesture.start.x
    const dy = finger.y - this.gesture.start.y
    if (Math.hypot(dx, dy) > TAP_SLOP) this.moved = true
    if (!this.moved) return

    if (this.scale > 1) {
      this.x = this.gesture.x + dx
      this.y = this.gesture.y + dy
      this.#clampPosition()
    } else {
      this.x = dx
      this.y = 0
    }
    this.#apply()
  }

  #settleSwipe() {
    const dx = this.x
    const forward = dx < 0
    const swiped = this.scale <= 1 && Math.abs(dx) > SWIPE &&
      (forward ? this.index < this.images.length - 1 : this.index > 0)
    if (swiped) return forward ? this.next() : this.previous()

    this.#animate(() => this.#reset())
  }

  // Two taps in quick succession, close together, zoom in at the second (or
  // back out). A single tap on the photo does nothing; one outside it closes
  // the viewer (in click(), which the browser sends after the tap).
  #tap(point) {
    const last = this.lastTap
    const now = performance.now()
    const double = last && now - last.time < DOUBLE_TAP_MS && Math.hypot(point.x - last.x, point.y - last.y) < TAP_SLOP * 3
    this.lastTap = double ? null : { ...point, time: now }
    if (!double || !this.#inside(point)) return

    this.#animate(() => {
      if (this.scale > 1) return this.#reset()

      const centre = this.#centre()
      this.x = point.x - centre.x - DOUBLE_TAP_ZOOM * (point.x - centre.x)
      this.y = point.y - centre.y - DOUBLE_TAP_ZOOM * (point.y - centre.y)
      this.scale = DOUBLE_TAP_ZOOM
      this.#clampPosition()
      this.#apply()
    })
  }

  // --- the photo

  #show(index) {
    this.index = index
    this.#reset()

    const { url, zoomUrl, alt } = this.images[index]
    const image = this.imageTarget
    image.alt = alt || ""
    image.src = this.loaded.has(zoomUrl) ? zoomUrl : url
    this.#load(zoomUrl).then(() => {
      if (this.index === index && this.element.open) image.src = zoomUrl
    })
    // The neighbours too, so the arrows don't land on a blank screen.
    ;[index - 1, index + 1].forEach((neighbour) => this.images[neighbour] && this.#load(this.images[neighbour].zoomUrl))

    const first = index === 0
    const last = index === this.images.length - 1
    if ((first && document.activeElement === this.previousTarget) || (last && document.activeElement === this.nextTarget)) {
      this.closeButtonTarget.focus()
    }
    this.previousTarget.classList.toggle("hidden", first)
    this.nextTarget.classList.toggle("hidden", last)

    this.onSelect?.(index)
  }

  #load(url) {
    if (!url || this.loaded.has(url)) return Promise.resolve()

    const image = new Image()
    image.src = url
    return image.decode().then(() => this.loaded.add(url)).catch(() => {}) // the display size still shows
  }

  // The magnification the product page's magnifier uses: 2x at least, and
  // one photo pixel per screen pixel when that's more.
  #mouseZoom() {
    const native = this.imageTarget.naturalWidth / window.devicePixelRatio
    return this.#clampScale(Math.max(2, native / this.#photo().width), MAX_ZOOM)
  }

  // Each axis on which the zoomed photo is bigger than the screen pans with
  // the mouse, the photo's edges reached ZOOM_SLACK before the screen's; one
  // it fits in stays centred.
  #follow({ clientX, clientY }) {
    const screen = this.element.getBoundingClientRect()
    const photo = this.#photo()
    const centre = this.#centre()
    const along = (pointer, start, length, size, middle) => {
      const scaled = size * this.scale
      if (scaled <= length) return 0
      const fraction = Math.min(1, Math.max(0, ((pointer - start) / length - ZOOM_SLACK) / (1 - 2 * ZOOM_SLACK)))
      return start - fraction * (scaled - length) + scaled / 2 - middle
    }
    this.x = along(clientX, screen.left, screen.width, photo.width, centre.x)
    this.y = along(clientY, screen.top, screen.height, photo.height, centre.y)
    this.#apply()
  }

  // Where the photo sits inside the <img>, untransformed: the <img> fills
  // the stage and the photo is contained in it, centred.
  #photo() {
    const image = this.imageTarget
    const width = image.offsetWidth
    const height = image.offsetHeight
    if (!image.naturalWidth || !image.naturalHeight) return { width, height }

    const fit = Math.min(width / image.naturalWidth, height / image.naturalHeight)
    return { width: image.naturalWidth * fit, height: image.naturalHeight * fit }
  }

  #centre() {
    const image = this.imageTarget
    const stage = image.offsetParent.getBoundingClientRect()
    return { x: stage.left + image.offsetLeft + image.offsetWidth / 2, y: stage.top + image.offsetTop + image.offsetHeight / 2 }
  }

  #inside({ clientX, clientY, x, y }) {
    const pointX = clientX ?? x
    const pointY = clientY ?? y
    const photo = this.#photo()
    const centre = this.#centre()
    return Math.abs(pointX - centre.x - this.x) <= photo.width * this.scale / 2 &&
      Math.abs(pointY - centre.y - this.y) <= photo.height * this.scale / 2
  }

  #clampScale(scale, max) {
    return Math.min(max, Math.max(1, scale))
  }

  // A zoomed photo never leaves a gap between its edge and the screen's on an
  // axis it's bigger than the screen on, and stays centred on one it isn't.
  #clampPosition() {
    const screen = this.element.getBoundingClientRect()
    const photo = this.#photo()
    const centre = this.#centre()
    const clamp = (offset, start, length, size, middle) => {
      const half = size * this.scale / 2
      if (half * 2 <= length) return 0
      return Math.min(start - middle + half, Math.max(start + length - middle - half, offset))
    }
    this.x = clamp(this.x, screen.left, screen.width, photo.width, centre.x)
    this.y = clamp(this.y, screen.top, screen.height, photo.height, centre.y)
  }

  #reset() {
    this.scale = 1
    this.x = 0
    this.y = 0
    this.#apply()
  }

  #apply() {
    this.imageTarget.style.transform = `translate(${this.x}px, ${this.y}px) scale(${this.scale})`
    this.element.classList.toggle("lightbox--zoomed", this.scale > 1)
  }

  #animate(change, duration = ANIMATION_MS) {
    const image = this.imageTarget
    image.style.transition = `transform ${duration}ms ease-out`
    change()
    clearTimeout(this.animation)
    this.animation = setTimeout(() => { image.style.transition = "" }, duration)
  }
}
