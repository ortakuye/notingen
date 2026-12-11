const ChatThread = {
  mounted() {
    this.input = this.el.querySelector("#chat-input")
    this.clientField = this.el.querySelector("#chat-client-id")
    this.list = this.el.querySelector("#chat-messages")
    this.latencies = []

    this.handleEvent("msg:clear_composer", () => {
      if (this.input) this.input.value = ""
      if (this.clientField) this.clientField.value = ""
      this.scrollBottom()
    })

    this.handleEvent("msg:latency", ({ms}) => {
      if (typeof ms === "number") {
        this.latencies.push(ms)
        this.el.dataset.lastLatencyMs = String(ms)
        const avg = Math.round(this.latencies.reduce((a, b) => a + b, 0) / this.latencies.length)
        this.el.dataset.avgLatencyMs = String(avg)
      }
      this.scrollBottom()
    })

    this.el.addEventListener("submit", (e) => {
      if (!this.clientField) return
      this.clientField.value = `c-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`
      this.el.dataset.sendStartedMs = String(performance.now())
    })

    if (this.list) {
      this.observer = new MutationObserver(() => this.scrollBottom())
      this.observer.observe(this.list, {childList: true, subtree: true})
      this.list.addEventListener("scroll", () => {
        if (this.list.scrollTop < 40) {
          const first = this.list.querySelector("[id^='messages-']")
          if (first && first.id.startsWith("messages-")) {
            const raw = first.id.replace("messages-", "")
            const id = Number(raw)
            if (id) this.pushEvent("load_older", {before_id: String(id)})
          }
        }
      })
    }

    this.scrollBottom()
    queueMicrotask(() => this.input?.focus())
  },

  updated() {
    this.scrollBottom()
  },

  destroyed() {
    this.observer?.disconnect()
  },

  scrollBottom() {
    if (!this.list) return
    requestAnimationFrame(() => {
      this.list.scrollTop = this.list.scrollHeight
    })
  },
}

export default ChatThread
