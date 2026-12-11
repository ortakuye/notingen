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

    window.addEventListener("keydown", this.onKey)

    this.input?.addEventListener("input", () => {
      this.pushEvent("quick_switch", {q: this.input.value})
    })

    this.handleEvent("quick_switch:results", ({items}) => {
      if (!this.results) return
      this.results.innerHTML = (items || [])
        .map(
          (item) =>
            `<a class="switcher-item" href="${item.href}" data-switcher-link>${item.label}</a>`,
        )
        .join("")
      this.results.querySelectorAll("[data-switcher-link]").forEach((a) => {
        a.addEventListener("click", () => this.toggle(false))
      })
    })
  },

  destroyed() {
    window.removeEventListener("keydown", this.onKey)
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
