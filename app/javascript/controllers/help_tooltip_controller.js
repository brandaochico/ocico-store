import { Controller } from "@hotwired/stimulus"

// A "?" that explains something (shared/sacolinha/_help). Same two ways in as
// the header's dropdowns (nav_dropdown_controller.js):
//
//   hover  — a mouse over it opens it, leaving closes it
//   click  — a click or tap pins it open until a click lands outside, or Esc
//
// Touch screens have no hover, so for them the tap is the only way in.
export default class extends Controller {
  static targets = ["panel", "button"]

  connect() {
    this.pinned = false
  }

  hover() {
    this.open()
  }

  unhover() {
    if (!this.pinned) this.close()
  }

  toggle(event) {
    // It may sit inside a <label> (the delivery step's radio) or next to a
    // form button: the click is the tooltip's alone.
    event.preventDefault()
    event.stopPropagation()

    this.pinned = !this.pinned
    this.pinned ? this.open() : this.close()
  }

  closeOnOutsideClick(event) {
    if (this.element.contains(event.target)) return

    this.unpinAndClose()
  }

  unpinAndClose() {
    this.pinned = false
    this.close()
  }

  open() {
    this.panelTarget.classList.remove("hidden")
    this.buttonTarget.setAttribute("aria-expanded", "true")
  }

  close() {
    this.panelTarget.classList.add("hidden")
    this.buttonTarget.setAttribute("aria-expanded", "false")
  }
}
