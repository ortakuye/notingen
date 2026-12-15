const QUEUE_KEY = "notingen-msg-offline-queue"

const ChatThread = {
  mounted() {
    this.input = this.el.querySelector("#chat-input")
    this.clientField = this.el.querySelector("#chat-client-id")
    this.list = this.el.querySelector("#chat-messages")
    this.latencies = []
    this.stickToBottom = true
    this.typingStopTimer = null
    this.notifyAsked = false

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
        const sorted = [...this.latencies].sort((a, b) => a - b)
        const p95 = sorted[Math.min(sorted.length - 1, Math.floor(sorted.length * 0.95))]
        this.el.dataset.p95LatencyMs = String(p95)
      }
      this.stickToBottom = true
      this.scrollBottom()
    })

    this.handleEvent("msg:notify", ({title, body}) => {
      this.maybeNotify(title || "Mesaj", body || "")
    })

    this.handleEvent("msg:jump_unread", () => {
      const unread = this.list?.querySelector("[data-receipt='none']")
      unread?.scrollIntoView({behavior: "smooth", block: "center"})
    })

    this.handleEvent("msg:failed", ({client_id, body}) => {
      this.enqueueOffline({client_id, body, conversation_id: this.el.dataset.conversationId})
    })

    this.el.addEventListener("submit", () => {
      if (!this.clientField) return
      this.clientField.value = `c-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`
      this.el.dataset.sendStartedMs = String(performance.now())
      if (!navigator.onLine && this.input) {
        this.enqueueOffline({
          client_id: this.clientField.value,
          body: this.input.value,
          conversation_id: this.el.dataset.conversationId,
        })
      }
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
        this.annotateDaySeparators()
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

    window.addEventListener("online", this._online = () => this.flushOffline())
    this.scrollBottom()
    this.annotateDaySeparators()
    this.flushQueue()
    queueMicrotask(() => this.input?.focus())
  },

  updated() {
    if (this.stickToBottom) this.scrollBottom()
    this.annotateDaySeparators()
  },

  destroyed() {
    this.observer?.disconnect()
    clearTimeout(this.typingStopTimer)
    window.removeEventListener("online", this._online)
  },

  scrollBottom() {
    if (!this.list) return
    requestAnimationFrame(() => {
      this.list.scrollTop = this.list.scrollHeight
    })
  },

  annotateDaySeparators() {
    if (!this.list) return
    let last = null
    this.list.querySelectorAll(".chat-bubble-row").forEach((row) => {
      const day = row.dataset.day
      row.classList.toggle("is-new-day", Boolean(day && day !== last))
      if (day && day !== last) {
        row.dataset.dayLabel = day
        last = day
      }
    })
  },

  enqueueOffline(item) {
    try {
      const q = JSON.parse(localStorage.getItem(QUEUE_KEY) || "[]")
      q.push({...item, at: Date.now()})
      localStorage.setItem(QUEUE_KEY, JSON.stringify(q.slice(-50)))
    } catch (_err) {
      /* private mode */
    }
  },

  flushQueue() {
    if (!navigator.onLine) return
    let q = []
    try {
      q = JSON.parse(localStorage.getItem(QUEUE_KEY) || "[]")
    } catch (_err) {
      return
    }
    if (!q.length) return
    const remaining = []
    q.forEach((item) => {
      if (String(item.conversation_id) !== String(this.el.dataset.conversationId)) {
        remaining.push(item)
        return
      }
      this.pushEvent("retry_send", {client_id: item.client_id, body: item.body})
    })
    try {
      localStorage.setItem(QUEUE_KEY, JSON.stringify(remaining))
    } catch (_err) {
      /* ignore */
    }
  },

  maybeNotify(title, body) {
    if (typeof Notification === "undefined") return
    if (Notification.permission === "granted") {
      try {
        new Notification(title, {body, silent: false})
      } catch (_err) {
        /* ignored */
      }
      return
    }
    if (Notification.permission !== "denied" && !this.notifyAsked) {
      this.notifyAsked = true
      Notification.requestPermission()
    }
  },
}

export default ChatThread
