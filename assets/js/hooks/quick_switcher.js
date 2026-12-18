function escapeHtml(value) {
  return String(value ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
}

function kindBadge(kind) {
  const map = {
    tag: "#",
    mention: "@",
    tcode: "⌘",
    action: "+",
    nav: "→",
    hint: "?",
  }
  return map[kind] || "→"
}

const QuickSwitcher = {
  mounted() {
    this.panel = this.el
    this.input = this.el.querySelector("[data-switcher-input]")
    this.results = this.el.querySelector("[data-switcher-results]")
    this.open = false
    this.items = []
    this.active = 0

    this.onKey = (e) => {
      const meta = e.metaKey || e.ctrlKey
      if (meta && e.key.toLowerCase() === "k") {
        e.preventDefault()
        this.toggle(true)
        return
      }
      if (!this.open) return

      if (e.key === "Escape") {
        e.preventDefault()
        this.toggle(false)
      } else if (e.key === "ArrowDown") {
        e.preventDefault()
        this.move(1)
      } else if (e.key === "ArrowUp") {
        e.preventDefault()
        this.move(-1)
      } else if (e.key === "Enter") {
        e.preventDefault()
        this.activate(this.active)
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
      this.items = items || []
      this.active = 0
      this.render()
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

  move(delta) {
    if (!this.items.length) return
    this.active = (this.active + delta + this.items.length) % this.items.length
    this.render()
  },

  activate(index) {
    const item = this.items[index]
    if (!item) return

    if (item.run) {
      this.pushEvent("quick_switch_run", {run: item.run, payload: item.payload || {}})
      this.toggle(false)
      return
    }

    if (item.href) {
      this.toggle(false)
      window.location.assign(item.href)
    }
  },

  render() {
    if (!this.results) return
    this.results.innerHTML = this.items
      .map((item, i) => {
        const active = i === this.active ? " is-active" : ""
        const hint = item.hint
          ? `<span class="switcher-hint">${escapeHtml(item.hint)}</span>`
          : ""
        return `<button type="button" class="switcher-item${active}" data-switcher-index="${i}" data-kind="${escapeHtml(item.kind || "")}">
          <span class="switcher-badge" aria-hidden="true">${kindBadge(item.kind)}</span>
          <span class="switcher-label">${escapeHtml(item.label)}</span>
          ${hint}
        </button>`
      })
      .join("")

    this.results.querySelectorAll("[data-switcher-index]").forEach((el) => {
      el.addEventListener("click", () => this.activate(Number(el.dataset.switcherIndex)))
    })
  },
}

export default QuickSwitcher
