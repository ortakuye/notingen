/** Long-press on a note card → action sheet (mobile-standard, not a gimmick). */

const LONG_MS = 420
const MOVE_PX = 12

function haptic(ms = 12) {
  try {
    if (navigator.vibrate) navigator.vibrate(ms)
  } catch (_e) {
    /* ignore */
  }
}

const LongPress = {
  mounted() {
    this._armed = false
    this._suppressClick = false
    this._startX = 0
    this._startY = 0
    this._timer = null

    this._clear = () => {
      if (this._timer) {
        window.clearTimeout(this._timer)
        this._timer = null
      }
    }

    this._onPointerDown = (e) => {
      if (e.pointerType === "mouse" && e.button !== 0) return
      if (e.target.closest("button, a, input, textarea, select, [data-no-long-press]")) return

      this._armed = true
      this._suppressClick = false
      this._startX = e.clientX
      this._startY = e.clientY
      this._clear()

      const ms = Number(this.el.dataset.longPressMs || LONG_MS)
      this._timer = window.setTimeout(() => {
        if (!this._armed) return
        this._suppressClick = true
        this._armed = false
        haptic(14)
        this.el.classList.add("ntg-longpress-active")
        const event = this.el.dataset.longPressEvent || "open_note_actions"
        const id = this.el.dataset.id
        this.pushEvent(event, id ? {id} : {})
        window.setTimeout(() => this.el.classList.remove("ntg-longpress-active"), 160)
      }, ms)
    }

    this._onPointerMove = (e) => {
      if (!this._armed) return
      if (
        Math.abs(e.clientX - this._startX) > MOVE_PX ||
        Math.abs(e.clientY - this._startY) > MOVE_PX
      ) {
        this._armed = false
        this._clear()
      }
    }

    this._onPointerUp = () => {
      this._armed = false
      this._clear()
    }

    this._onClickCapture = (e) => {
      if (!this._suppressClick) return
      e.preventDefault()
      e.stopPropagation()
      this._suppressClick = false
    }

    this.el.addEventListener("pointerdown", this._onPointerDown)
    this.el.addEventListener("pointermove", this._onPointerMove)
    this.el.addEventListener("pointerup", this._onPointerUp)
    this.el.addEventListener("pointercancel", this._onPointerUp)
    this.el.addEventListener("click", this._onClickCapture, true)
  },

  destroyed() {
    this._clear()
    this.el.removeEventListener("pointerdown", this._onPointerDown)
    this.el.removeEventListener("pointermove", this._onPointerMove)
    this.el.removeEventListener("pointerup", this._onPointerUp)
    this.el.removeEventListener("pointercancel", this._onPointerUp)
    this.el.removeEventListener("click", this._onClickCapture, true)
  },
}

export default LongPress
