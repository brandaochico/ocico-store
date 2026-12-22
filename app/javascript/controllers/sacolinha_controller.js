import { Controller } from "@hotwired/stimulus"

// The Sacolinha page (sacolinhas/show): picking held items, the order
// summary that follows the picks, its freight, and an item's details modal.
//
// - Picking: a checkbox per item, one per purchase (all of its items at once,
//   half-checked when only some are) and "Adicionar todos". Items that can't
//   be shipped yet are disabled and never picked.
// - Summary: the picked items show (all are rendered, hidden until picked),
//   the count follows, and once there's a CEP the freight options for exactly
//   those items are fetched from the server (300 ms after the last change; a
//   newer fetch aborts an older one). The method picked survives a refetch
//   when it's still offered; otherwise the cheapest is picked, as checkout does.
//   Freight and total come formatted from the server.
// - A click on an item's row, outside its checkbox, opens its details in a
//   modal <dialog> (a Turbo frame inside it loads them).
export default class extends Controller {
  static targets = [
    "itemCheckbox", "orderCheckbox", "addAll",
    "summaryItem", "emptyNote", "count", "cep", "freight", "freightValue", "total",
    "submit", "lineItemIds", "shippingMethodId", "zipcode",
    "dialog", "frame", "loading"
  ]

  static values = {
    freightUrl: String,
    calculating: String,
    freightError: String,
    pickItems: String,
    enterCep: String,
    itemsOne: String,
    itemsOther: String
  }

  connect() {
    this.chosenMethodId = null
    this.formatCep()
    this.refresh()
  }

  disconnect() {
    clearTimeout(this.timer)
    this.request?.abort()
    document.documentElement.classList.remove("overflow-hidden")
  }

  // Picking ------------------------------------------------------------------

  selectAll() {
    this.pickable.forEach((checkbox) => { checkbox.checked = true })
    this.refresh()
  }

  toggleOrder(event) {
    const order = event.target.dataset.order
    this.pickable
      .filter((checkbox) => checkbox.dataset.order === order)
      .forEach((checkbox) => { checkbox.checked = event.target.checked })
    this.refresh()
  }

  toggleItem() {
    this.refresh()
  }

  get pickable() {
    return this.itemCheckboxTargets.filter((checkbox) => !checkbox.disabled)
  }

  get pickedIds() {
    return this.pickable.filter((checkbox) => checkbox.checked).map((checkbox) => checkbox.value)
  }

  refresh() {
    const ids = this.pickedIds

    this.summaryItemTargets.forEach((item) => { item.hidden = !ids.includes(item.dataset.lineItemId) })
    if (this.hasEmptyNoteTarget) this.emptyNoteTarget.hidden = ids.length > 0
    if (this.hasCountTarget) {
      this.countTarget.textContent = ids.length === 1 ? this.itemsOneValue : this.itemsOtherValue.replace("{count}", ids.length)
    }

    this.orderCheckboxTargets.forEach((orderCheckbox) => {
      const items = this.pickable.filter((checkbox) => checkbox.dataset.order === orderCheckbox.dataset.order)
      const picked = items.filter((checkbox) => checkbox.checked).length
      orderCheckbox.checked = items.length > 0 && picked === items.length
      orderCheckbox.indeterminate = picked > 0 && picked < items.length
    })
    if (this.hasAddAllTarget) {
      this.addAllTarget.disabled = this.pickable.length === 0 || this.pickable.every((checkbox) => checkbox.checked)
    }

    this.scheduleFreight()
  }

  // Freight ------------------------------------------------------------------

  cepChanged() {
    this.formatCep()
    this.scheduleFreight()
  }

  // Typed as digits, shown as 00000-000.
  formatCep() {
    if (!this.hasCepTarget) return

    const digits = this.cepTarget.value.replace(/\D/g, "").slice(0, 8)
    this.cepTarget.value = digits.length > 5 ? `${digits.slice(0, 5)}-${digits.slice(5)}` : digits
  }

  get cepDigits() {
    return this.hasCepTarget ? this.cepTarget.value.replace(/\D/g, "") : ""
  }

  scheduleFreight() {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.loadFreight(), 300)
  }

  async loadFreight() {
    if (!this.hasFreightTarget) return

    const ids = this.pickedIds
    this.request?.abort()

    if (ids.length === 0 || this.cepDigits.length !== 8) {
      this.showFreightNote(ids.length === 0 ? this.pickItemsValue : this.enterCepValue)
      return
    }

    this.request = new AbortController()
    this.showFreightNote(this.calculatingValue)
    this.freightTarget.setAttribute("aria-busy", "true")

    const url = new URL(this.freightUrlValue, window.location.href)
    ids.forEach((id) => url.searchParams.append("line_item_ids[]", id))
    url.searchParams.set("cep", this.cepDigits)

    try {
      const response = await fetch(url, { signal: this.request.signal, headers: { Accept: "text/html" } })
      if (!response.ok) throw new Error(`HTTP ${response.status}`)

      this.freightTarget.innerHTML = await response.text()
      this.restoreRate()
    } catch (error) {
      if (error.name === "AbortError") return
      this.showFreightNote(this.freightErrorValue)
    } finally {
      this.freightTarget.removeAttribute("aria-busy")
    }
  }

  showFreightNote(text) {
    const note = document.createElement("p")
    note.className = "text-gray-500 dark:text-sand"
    note.textContent = text
    this.freightTarget.replaceChildren(note)
    this.pickRate()
  }

  get rateRadios() {
    return Array.from(this.freightTarget.querySelectorAll("input[type=radio][name=shipping_method_id]"))
  }

  restoreRate() {
    const radios = this.rateRadios
    const chosen = radios.find((radio) => radio.value === this.chosenMethodId) || radios[0]
    if (chosen) chosen.checked = true
    this.pickRate()
  }

  pickRate() {
    const radio = this.hasFreightTarget ? this.rateRadios.find((candidate) => candidate.checked) : null
    if (radio) this.chosenMethodId = radio.value

    const cost = radio ? radio.dataset.cost : "—"
    if (this.hasFreightValueTarget) this.freightValueTarget.textContent = cost
    if (this.hasTotalTarget) this.totalTarget.textContent = cost

    const ready = Boolean(radio) && this.pickedIds.length > 0
    if (this.hasSubmitTarget) this.submitTarget.disabled = !ready
    if (this.hasLineItemIdsTarget) this.lineItemIdsTarget.value = this.pickedIds.join(",")
    if (this.hasShippingMethodIdTarget) this.shippingMethodIdTarget.value = radio ? radio.value : ""
    if (this.hasZipcodeTarget) this.zipcodeTarget.value = this.cepDigits
  }

  // Item details -------------------------------------------------------------

  openItem(event) {
    // The checkbox (and its cell) picks; everything else on the row opens.
    if (event.target.closest("[data-sacolinha-pick-cell]")) return

    const link = event.currentTarget.querySelector("[data-sacolinha-item-link]")
    if (!link || !this.hasDialogTarget) return

    event.preventDefault()
    this.frameTarget.replaceChildren(this.loadingTarget.content.cloneNode(true))
    this.frameTarget.src = link.href
    // Same URL as last time: Turbo doesn't refetch a frame whose src didn't change.
    if (this.frameTarget.src === this.lastItemUrl) this.frameTarget.reload()
    this.lastItemUrl = this.frameTarget.src

    this.dialogTarget.showModal()
    document.documentElement.classList.add("overflow-hidden")
  }

  closeItem() {
    this.dialogTarget.close()
  }

  // A click on the backdrop lands on the <dialog> itself; one inside the box
  // lands on its content.
  closeOnBackdrop(event) {
    if (event.target === this.dialogTarget) this.closeItem()
  }

  itemClosed() {
    document.documentElement.classList.remove("overflow-hidden")
  }
}
