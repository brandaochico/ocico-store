import { Controller } from "@hotwired/stimulus"

// Steps through a set of photos shown one at a time (the Sacolinha's item
// details, sacolinhas/item): arrows go round and round, a dot per photo
// jumps to it, the keyboard's arrows work while focus is inside.
export default class extends Controller {
  static targets = ["photo", "dot"]

  connect() {
    this.index = 0
    this.keydown = (event) => {
      if (!this.element.contains(document.activeElement)) return
      if (event.key === "ArrowRight") this.next()
      if (event.key === "ArrowLeft") this.previous()
    }
    document.addEventListener("keydown", this.keydown)
  }

  disconnect() {
    document.removeEventListener("keydown", this.keydown)
  }

  next() {
    this.go(this.index + 1)
  }

  previous() {
    this.go(this.index - 1)
  }

  show({ params: { index } }) {
    this.go(index)
  }

  go(index) {
    const count = this.photoTargets.length
    if (count === 0) return

    this.index = (index + count) % count
    this.photoTargets.forEach((photo, i) => photo.classList.toggle("hidden", i !== this.index))
    this.dotTargets.forEach((dot, i) => {
      dot.classList.toggle("bg-primary", i === this.index)
      dot.classList.toggle("bg-gray-mid", i !== this.index)
      dot.setAttribute("aria-current", i === this.index)
    })
  }
}
