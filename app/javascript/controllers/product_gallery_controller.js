import { Controller } from "@hotwired/stimulus"

// Product page gallery (app/views/products/_product_gallery.html.erb):
// clicking a thumbnail shows that image, hovering the image magnifies it
// under the cursor, and clicking the image opens the gallery's photos full
// screen (lightbox_controller.js), which keeps this gallery on the photo it
// was last on. Replaces the starter theme's product.js thumbnail code,
// which bound on DOMContentLoaded and so stopped working after any Turbo
// navigation.
//
// The magnifier only turns on once its image is fully downloaded and
// decoded: it used to open on mouseenter and start loading then, and a big
// zoom image (megabytes, and generated on its first request) left the lens
// magnifying an empty background for seconds. Now the zoom image of the shown
// photo is fetched as soon as it's shown — on mouse devices only, phones never
// get a magnifier. If the mouse is already over the photo when it arrives, the
// lens opens right there. (The zoom-in cursor is always on: a click opens the
// viewer whether the lens is ready or not.)
//
// Before any of that, the gallery loads (data-loading, rendered by
// products/_gallery_panel): the large image stays hidden behind "Carregando
// fotos...", the thumbnails are disabled, clicks and the magnifier do nothing,
// until the large version of every photo in the gallery has loaded. Only then
// does it all turn on, and the magnifier's zoom image start loading. A photo
// that fails to load doesn't hold the gallery up forever: it counts as done.
const ZOOM_SLACK = 0.2

export default class extends Controller {
  static targets = ["main", "thumbnail", "stage", "lens", "loading"]

  connect() {
    this.zoomWidths = new Map() // zoom URL -> its natural width, once decoded
    this.loading = new Set()
    this.#loadPhotos()
  }

  get ready() {
    return !this.element.hasAttribute("data-loading")
  }

  select(event) {
    if (!this.ready) return
    this.#showThumbnail(event.currentTarget)
  }

  // Opens the viewer on the photo shown, with every photo of this gallery.
  open(event) {
    if (!this.hasMainTarget || !this.ready) return
    if (event.type === "keydown") event.preventDefault() // Space would scroll the page

    const thumbnails = this.thumbnailTargets
    const images = thumbnails.length
      ? thumbnails.map(({ dataset }) => ({ url: dataset.url, zoomUrl: dataset.zoomUrl, alt: dataset.alt }))
      : [ { url: this.mainTarget.currentSrc || this.mainTarget.src, zoomUrl: this.mainTarget.dataset.zoomUrl, alt: this.mainTarget.alt } ]
    const index = Math.max(0, thumbnails.findIndex((thumbnail) => thumbnail.getAttribute("aria-current") === "true"))

    this.zoomOut()
    this.dispatch("open", {
      target: window,
      detail: { images, index, select: (shown) => thumbnails[shown] && this.#showThumbnail(thumbnails[shown]) }
    })
  }

  #showThumbnail(button) {
    this.mainTarget.src = button.dataset.url
    this.mainTarget.alt = button.dataset.alt || ""
    this.mainTarget.dataset.zoomUrl = button.dataset.zoomUrl
    // A photo fills the square, a cut-out sits whole in it (data-fit).
    this.mainTarget.classList.remove("object-contain", "object-cover")
    this.mainTarget.classList.add(...(button.dataset.fit || "object-contain").split(" "))

    this.thumbnailTargets.forEach((thumbnail) => {
      const selected = thumbnail === button
      thumbnail.setAttribute("aria-current", selected)
      thumbnail.classList.toggle("border-primary", selected)
      thumbnail.classList.toggle("border-transparent", !selected)
    })

    this.zoomOut()
    this.#prepareZoom()
  }

  // Only for a real mouse: on touch screens "hover" is a tap, and a magnifier
  // stuck on after it would just hide the photo.
  zoomIn(event) {
    if (!this.hasLensTarget || !this.hasMainTarget || !this.canHover || !this.ready) return

    this.lastPointer = event
    if (this.zoomWidths.has(this.zoomUrl)) this.#openLens()
  }

  zoomMove(event) {
    this.lastPointer = event
    if (!this.hasLensTarget || this.lensTarget.classList.contains("hidden")) return

    const box = this.#imageBox()
    const x = this.#reach((event.clientX - box.left) / box.width)
    const y = this.#reach((event.clientY - box.top) / box.height)
    this.lensTarget.style.backgroundPosition = `${x}% ${y}%`
  }

  zoomOut() {
    if (this.hasLensTarget) this.lensTarget.classList.add("hidden")
  }

  get canHover() {
    return window.matchMedia("(hover: hover) and (pointer: fine)").matches
  }

  get zoomUrl() {
    return this.hasMainTarget ? this.mainTarget.dataset.zoomUrl : undefined
  }

  // Every photo's large version, then the gallery turns on.
  // (A page Turbo restores from its cache comes back already loaded.)
  #loadPhotos() {
    if (!this.hasMainTarget) return
    if (this.ready) return this.#prepareZoom()

    const urls = this.thumbnailTargets.length
      ? this.thumbnailTargets.map((thumbnail) => thumbnail.dataset.url)
      : [ this.mainTarget.currentSrc || this.mainTarget.src ]
    Promise.all([ ...new Set(urls) ].map((url) => this.#decode(url))).then(() => {
      if (this.element.isConnected) this.#enable()
    })
  }

  #decode(url) {
    const image = new Image()
    image.src = url
    return image.decode().catch(() => {})
  }

  #enable() {
    this.element.removeAttribute("data-loading")
    if (this.hasLoadingTarget) this.loadingTarget.remove()
    this.mainTarget.classList.remove("invisible")
    this.stageTarget.classList.replace("cursor-progress", "cursor-zoom-in")
    this.stageTarget.removeAttribute("aria-disabled")
    this.stageTarget.tabIndex = 0
    this.thumbnailTargets.forEach((thumbnail) => { thumbnail.disabled = false })
    this.#prepareZoom()
  }

  // Fetches and decodes the shown photo's zoom image, then enables the zoom.
  #prepareZoom() {
    const url = this.zoomUrl
    if (!this.ready || !url || !this.hasLensTarget || !this.canHover || this.zoomWidths.has(url) || this.loading.has(url)) return

    this.loading.add(url)
    const image = new Image()
    image.src = url
    image.decode()
      .then(() => {
        this.zoomWidths.set(url, image.naturalWidth)
        if (this.zoomUrl !== url) return

        // Asked of the browser, not tracked: the mouse may have been over the
        // photo since before this controller connected, with no mouseenter.
        if (this.stageTarget.matches(":hover")) this.#openLens()
      })
      .catch(() => {}) // no zoom image, no magnifier: the photo itself still shows
      .finally(() => this.loading.delete(url))
  }

  // The lens is 2x the stage at least, and one
  // image pixel per screen pixel when that is bigger — otherwise a 2200px
  // photo drawn 1200px wide would throw most of its detail away on an
  // ordinary screen. A small photo still magnifies, just softer.
  #openLens() {
    const url = this.zoomUrl
    const nativeWidth = this.zoomWidths.get(url) / window.devicePixelRatio
    const doubleWidth = this.stageTarget.getBoundingClientRect().width * 2

    this.lensTarget.style.backgroundImage = `url("${url}")`
    // Never "": the 2x default is this same inline style, so clearing it left
    // the browser's `auto` — a small photo then drew at its own size, smaller
    // than the stage, and hovering zoomed *out*.
    this.lensTarget.style.backgroundSize = nativeWidth > doubleWidth ? `${nativeWidth}px auto` : "200% auto"
    this.lensTarget.classList.remove("hidden")
    if (this.lastPointer) {
      this.zoomMove(this.lastPointer)
    } else {
      this.lensTarget.style.backgroundPosition = "50% 50%" // until the mouse moves
    }
  }

  // Where the photo actually sits on screen. A cut-out (object-contain) is
  // narrower than the stage, with empty bands beside it; mapping the cursor
  // over the whole stage put the card's own edges well inside the range, out
  // of reach. A photo that fills the stage (object-cover) maps over the stage.
  #imageBox() {
    const stage = this.stageTarget.getBoundingClientRect()
    const image = this.mainTarget
    if (!image.classList.contains("object-contain") || !image.naturalWidth) return stage

    const scale = Math.min(stage.width / image.naturalWidth, stage.height / image.naturalHeight)
    const width = image.naturalWidth * scale
    const height = image.naturalHeight * scale
    return {
      left: stage.left + (stage.width - width) / 2,
      top: stage.top + (stage.height - height) / 2,
      width,
      height
    }
  }

  // Slack at the edges: the lens reaches the photo's edge while the cursor is
  // still ZOOM_SLACK (a fraction of the photo) inside it, instead of only at
  // its last pixel — reaching a card's corner used to take millimetre aim.
  #reach(fraction) {
    return this.#percent((fraction - ZOOM_SLACK) / (1 - 2 * ZOOM_SLACK))
  }

  #percent(fraction) {
    return Math.min(100, Math.max(0, fraction * 100))
  }
}
