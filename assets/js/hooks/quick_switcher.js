function escapeHtml(value) {
  return String(value)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
}

const QuickSwitcher = {
  mounted() {
    this.panel = this.el
    this.input = this.el.querySelector("[data-switcher-input]")
    this.results = this.el.querySelector("[data-switcher-results]")
    this.open = false

    this.onKey = (e) => {
      const meta = e.metaKey || e.ctrlKey
      if (meta && e.key.toLowerCase() === "k") {
        e.preventDefault()
        this.toggle(true)
      } else if (e.key === "Escape" && this.open) {
        e.preventDefault()
        this.toggle(false)
      }
    }

    this.onOpen = () => this.toggle(true)

    this.onDocClick = (event) => {
      const closer = event.target.closest("[data-more-close]")
      if (!closer) return
      const details = closer.closest("details")
      if (details) details.open = false
    }

    window.addEventListener("keydown", this.onKey)
    this.el.addEventListener("quick-switcher:open", this.onOpen)
    document.addEventListener("click", this.onDocClick)

    this.input?.addEventListener("input", () => {
      this.pushEvent("quick_switch", {q: this.input.value})
    })

    this.handleEvent("quick_switch:results", ({items}) => {
      if (!this.results) return
      this.results.innerHTML = (items || [])
        .map(
          (item) =>
            `<a class="switcher-item" href="${escapeHtml(item.href)}" data-switcher-link>${escapeHtml(item.label)}</a>`,
        )
        .join("")
      this.results.querySelectorAll("[data-switcher-link]").forEach((a) => {
        a.addEventListener("click", () => this.toggle(false))
      })
    })
  },

  destroyed() {
    window.removeEventListener("keydown", this.onKey)
    this.el.removeEventListener("quick-switcher:open", this.onOpen)
    document.removeEventListener("click", this.onDocClick)
  },

  toggle(force) {
    this.open = typeof force === "boolean" ? force : !this.open
    this.panel.hidden = !this.open
    this.panel.classList.toggle("is-open", this.open)
    if (this.open) {
      this.input.value = ""
      this.input.focus()
      this.pushEvent("quick_switch", {q: ""})
    }
  },
}

export default QuickSwitcher
