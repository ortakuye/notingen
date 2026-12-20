const NoteMeta = {
  mounted() {
    this.title = this.el.querySelector("[data-note-title]")
    this.tags = this.el.querySelector("[data-note-tags]")
    this.timer = null
    this.bind(this.title)
    this.bind(this.tags)
  },

  updated() {
    // Keep caret stable: LiveView patches must not rewrite focused fields.
    this.syncIfIdle(this.title)
    this.syncIfIdle(this.tags)
  },

  destroyed() {
    if (this.timer) clearTimeout(this.timer)
  },

  bind(input) {
    if (!input) return
    input.addEventListener("input", () => this.scheduleSave())
    input.addEventListener("blur", () => this.saveNow())
  },

  syncIfIdle(input) {
    if (!input || document.activeElement === input) return
    const next = input.getAttribute("value")
    if (typeof next === "string" && input.value !== next) input.value = next
  },

  scheduleSave() {
    if (this.timer) clearTimeout(this.timer)
    this.timer = setTimeout(() => this.saveNow(), 280)
  },

  saveNow() {
    if (this.timer) {
      clearTimeout(this.timer)
      this.timer = null
    }
    this.pushEvent("update_meta", {
      note: {
        title: this.title ? this.title.value : "",
        tags: this.tags ? this.tags.value : "",
      },
    })
  },
}

export default NoteMeta
