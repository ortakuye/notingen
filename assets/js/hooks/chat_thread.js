const ChatThread = {
  mounted() {
    this.input = this.el.querySelector("#chat-input")
    this.clientField = this.el.querySelector("#chat-client-id")
    this.list = this.el.querySelector("#chat-messages")
    this.latencies = []
    this.stickToBottom = true
    this.typingStopTimer = null

    this.handleEvent("msg:clear_composer", () => {
      if (this.input) this.input.value = ""
      if (this.clientField) this.clientField.value = ""
      this.stickToBottom = true
      this.scrollBottom()
      this.pushEvent("typing_stop", {})
    })

    this.handleEvent("msg:latency", ({ms}) => {
      if (typeof ms === "number") {
        this.latencies.push(ms)
        this.el.dataset.lastLatencyMs = String(ms)
        const avg = Math.round(this.latencies.reduce((a, b) => a + b, 0) / this.latencies.length)
        this.el.dataset.avgLatencyMs = String(avg)
      }
      this.stickToBottom = true
      this.scrollBottom()
    })

    this.el.addEventListener("submit", () => {
      if (!this.clientField) return
      this.clientField.value = `c-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`
      this.el.dataset.sendStartedMs = String(performance.now())
    })

    if (this.input) {
      this.input.addEventListener("blur", () => this.pushEvent("typing_stop", {}))
      this.input.addEventListener("input", () => {
        clearTimeout(this.typingStopTimer)
        this.typingStopTimer = setTimeout(() => this.pushEvent("typing_stop", {}), 1400)
      })
    }

    if (this.list) {
      this.observer = new MutationObserver(() => {
        if (this.stickToBottom) this.scrollBottom()
      })
      this.observer.observe(this.list, {childList: true, subtree: true})
      this.list.addEventListener("scroll", () => {
        const nearBottom =
          this.list.scrollHeight - this.list.scrollTop - this.list.clientHeight < 80
        this.stickToBottom = nearBottom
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
    if (this.stickToBottom) this.scrollBottom()
  },

  destroyed() {
    this.observer?.disconnect()
    clearTimeout(this.typingStopTimer)
  },

  scrollBottom() {
    if (!this.list) return
    requestAnimationFrame(() => {
      this.list.scrollTop = this.list.scrollHeight
    })
  },
}

export default ChatThread
