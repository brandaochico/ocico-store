import { Controller } from "@hotwired/stimulus"

// The listings' price range (shared/search/_price_range, PriceRange on the
// server). Two bounds, each possibly empty (no floor / no ceiling), driven
// from two places kept in sync:
//
//   the slider — two handles moving over the stops' indexes (every R$100 up
//     to R$1.000, then every R$1.000 up to R$10.000, equally spaced). A
//     handle at either end leaves its bound empty, so the right end means
//     "and above". The top handle always stays at least one stop above the
//     bottom one.
//   "Valor personalizado" — De/Até, typed the way bank apps take amounts:
//     digits fill in from the cents (3 → 0,03, 9 → 0,39, 9 → 3,99,
//     0 → 39,90). A typed amount moves its handle to the nearest stop that
//     still covers it (down for De, up for Até) and its label shows the
//     exact amount. Até at or below De is flagged and not applied.
//
// Every applied change waits for a short pause, then fetches the page with
// the new bounds and swaps the product grid (#products-results) in place —
// the server filters, so results and pagination stay whole — and puts the
// bounds in the address bar, the filter box's hidden fields and the links
// marked data-price-range-carry ("Ordenar", "Limpar Filtros").
const DEBOUNCE_MS = 300
const MAX_DIGITS = 9 // up to R$9.999.999,99

export default class extends Controller {
  static targets = [
    "slider", "fill", "minRange", "maxRange", "minLabel", "maxLabel",
    "toggle", "chevron", "custom", "minInput", "maxInput", "minBox", "maxBox", "error"
  ]

  static values = {
    steps: Array,
    min: String,
    max: String,
    minParam: String,
    maxParam: String,
    results: { type: String, default: "#products-results" }
  }

  connect() {
    this.min = this.parse(this.minValue)
    this.max = this.parse(this.maxValue)
    this.minRangeTarget.value = this.floorIndex(this.min)
    this.maxRangeTarget.value = this.ceilIndex(this.max)
    this.minInputTarget.value = this.formatInput(this.min)
    this.maxInputTarget.value = this.formatInput(this.max)
    this.render()

    this.resizeObserver = new ResizeObserver(() => this.render())
    this.resizeObserver.observe(this.sliderTarget)
  }

  disconnect() {
    this.resizeObserver?.disconnect()
    clearTimeout(this.timer)
    this.request?.abort()
  }

  // --- slider

  slideMin() {
    const index = Math.min(Number(this.minRangeTarget.value), Number(this.maxRangeTarget.value) - 1)
    this.minRangeTarget.value = index
    this.min = index === 0 ? null : this.stepsValue[index]
    this.minInputTarget.value = this.formatInput(this.min)
    this.changed()
  }

  slideMax() {
    const index = Math.max(Number(this.maxRangeTarget.value), Number(this.minRangeTarget.value) + 1)
    this.maxRangeTarget.value = index
    this.max = index === this.lastIndex ? null : this.stepsValue[index]
    this.maxInputTarget.value = this.formatInput(this.max)
    this.changed()
  }

  // Where the handles overlap (neighbouring stops are closer than a thumb is
  // wide), the one being grabbed goes on top.
  raise(event) {
    this.minRangeTarget.style.zIndex = event.target === this.minRangeTarget ? 2 : 1
    this.maxRangeTarget.style.zIndex = event.target === this.maxRangeTarget ? 2 : 1
  }

  // --- "Valor personalizado"

  toggleCustom() {
    const open = this.customTarget.classList.toggle("hidden") === false
    this.toggleTarget.setAttribute("aria-expanded", open)
    this.chevronTarget.classList.toggle("rotate-90", open)
    if (open) this.minInputTarget.focus()
  }

  typeMin() {
    this.min = this.mask(this.minInputTarget)
    this.typed()
  }

  typeMax() {
    this.max = this.mask(this.maxInputTarget)
    this.typed()
  }

  // Both handles follow the typed amounts once they make a valid range —
  // fixing De can be what makes an earlier Até valid. A valid range always
  // lands them on different stops: De rounds down, Até up, and Até > De.
  typed() {
    if (this.valid) {
      this.minRangeTarget.value = this.floorIndex(this.min)
      this.maxRangeTarget.value = this.ceilIndex(this.max)
    }
    this.changed()
  }

  // Keeps only the digits, read as cents, and rewrites the field formatted
  // ("3990" → "39,90"); the caret goes back to the end, where typing happens.
  // Returns the amount in reais, or null once the field is emptied.
  mask(input) {
    const digits = input.value.replace(/\D/g, "").replace(/^0+/, "").slice(0, MAX_DIGITS)
    const amount = digits ? Number(digits) / 100 : null
    input.value = this.formatInput(amount)
    input.setSelectionRange(input.value.length, input.value.length)
    return amount
  }

  // --- state

  get valid() {
    return this.min === null || this.max === null || this.max > this.min
  }

  get lastIndex() {
    return this.stepsValue.length - 1
  }

  changed() {
    this.render()
    clearTimeout(this.timer)
    if (this.valid) this.timer = setTimeout(() => this.refresh(), DEBOUNCE_MS)
  }

  render() {
    const valid = this.valid
    this.errorTarget.classList.toggle("hidden", valid)
    this.maxBoxTarget.classList.toggle("border-red-600", !valid)
    this.maxInputTarget.setAttribute("aria-invalid", !valid)

    const minShare = Number(this.minRangeTarget.value) / this.lastIndex
    const maxShare = Number(this.maxRangeTarget.value) / this.lastIndex
    this.fillTarget.style.left = `${minShare * 100}%`
    this.fillTarget.style.width = `${(maxShare - minShare) * 100}%`

    this.minLabelTarget.textContent = this.formatLabel(this.min ?? this.stepsValue[0])
    this.maxLabelTarget.textContent = this.formatLabel(this.max ?? this.stepsValue[this.lastIndex])
    this.place(this.minLabelTarget, minShare)
    this.place(this.maxLabelTarget, maxShare)
  }

  // Centres a label on its handle, kept inside the slider at the ends.
  place(label, share) {
    const width = this.sliderTarget.clientWidth
    const thumb = this.minRangeTarget.offsetHeight
    const centre = thumb / 2 + share * (width - thumb)
    const left = Math.min(Math.max(centre - label.offsetWidth / 2, 0), width - label.offsetWidth)
    label.style.left = `${left}px`
  }

  // --- the grid

  async refresh() {
    const url = new URL(window.location.href)
    this.setBound(url.searchParams, this.minParamValue, this.min)
    this.setBound(url.searchParams, this.maxParamValue, this.max)
    url.searchParams.delete("page")

    this.request?.abort()
    this.request = new AbortController()
    const results = document.querySelector(this.resultsValue)
    results?.setAttribute("aria-busy", "true")
    results?.classList.add("opacity-60")

    try {
      const response = await fetch(url, { headers: { Accept: "text/html" }, signal: this.request.signal })
      const page = new DOMParser().parseFromString(await response.text(), "text/html")
      const fresh = page.querySelector(this.resultsValue)
      if (results && fresh) results.innerHTML = fresh.innerHTML
      window.history.replaceState(window.history.state, "", url)
      this.carry()
    } catch (error) {
      if (error.name !== "AbortError") throw error
    } finally {
      results?.removeAttribute("aria-busy")
      results?.classList.remove("opacity-60")
    }
  }

  carry() {
    document.querySelectorAll("a[data-price-range-carry]").forEach((link) => {
      const url = new URL(link.href, window.location.href)
      this.setBound(url.searchParams, this.minParamValue, this.min)
      this.setBound(url.searchParams, this.maxParamValue, this.max)
      link.href = `${url.pathname}${url.search}`
    })
    document.querySelectorAll("input[data-price-range-field]").forEach((field) => {
      const amount = field.dataset.priceRangeField === "min" ? this.min : this.max
      field.value = amount === null ? "" : String(amount)
      field.disabled = amount === null
    })
  }

  setBound(params, name, amount) {
    amount === null ? params.delete(name) : params.set(name, String(amount))
  }

  // --- numbers

  parse(value) {
    const amount = parseFloat(value)
    return Number.isFinite(amount) && amount > 0 ? amount : null
  }

  // The highest stop at or below the amount (index 0 for none).
  floorIndex(amount) {
    if (amount === null) return 0
    const index = this.stepsValue.findLastIndex((step) => step <= amount)
    return Math.min(Math.max(index, 0), this.lastIndex - 1)
  }

  // The lowest stop at or above the amount (the last one for none, or above).
  ceilIndex(amount) {
    if (amount === null) return this.lastIndex
    const index = this.stepsValue.findIndex((step) => step >= amount)
    return index === -1 ? this.lastIndex : Math.max(index, 1)
  }

  // "R$10.000", "R$300", "R$39,90" — cents only when there are some.
  formatLabel(amount) {
    const cents = !Number.isInteger(amount)
    return `R$${amount.toLocaleString("pt-BR", { minimumFractionDigits: cents ? 2 : 0, maximumFractionDigits: 2 })}`
  }

  // "39,90", "1.000,00"; empty for no amount.
  formatInput(amount) {
    if (amount === null) return ""
    return amount.toLocaleString("pt-BR", { minimumFractionDigits: 2, maximumFractionDigits: 2 })
  }
}
