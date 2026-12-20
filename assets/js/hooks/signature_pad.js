const SignaturePad = {
  mounted() {
    this.canvas = this.el
    this.ctx = this.canvas.getContext("2d")
    this.drawing = false
    this.points = []
    this.ctx.strokeStyle = "#111"
    this.ctx.lineWidth = 2
    this.ctx.lineCap = "round"

    const pos = (event) => {
      const rect = this.canvas.getBoundingClientRect()
      const src = event.touches ? event.touches[0] : event
      return {
        x: ((src.clientX - rect.left) / rect.width) * this.canvas.width,
        y: ((src.clientY - rect.top) / rect.height) * this.canvas.height,
      }
    }

    const start = (event) => {
      event.preventDefault()
      this.drawing = true
      const p = pos(event)
      this.points.push(p)
      this.ctx.beginPath()
      this.ctx.moveTo(p.x, p.y)
    }

    const move = (event) => {
      if (!this.drawing) return
      event.preventDefault()
      const p = pos(event)
      this.points.push(p)
      this.ctx.lineTo(p.x, p.y)
      this.ctx.stroke()
    }

    const end = () => {
      this.drawing = false
      this.sync()
    }

    this.canvas.addEventListener("mousedown", start)
    this.canvas.addEventListener("mousemove", move)
    window.addEventListener("mouseup", end)
    this.canvas.addEventListener("touchstart", start, {passive: false})
    this.canvas.addEventListener("touchmove", move, {passive: false})
    this.canvas.addEventListener("touchend", end)

    const form = document.getElementById("guest-wet-form")
    if (form) {
      form.addEventListener("submit", () => this.sync())
    }
  },

  sync() {
    const svg = document.getElementById("guest-signature-svg")
    const png = document.getElementById("guest-signature-png")
    const name = document.getElementById("guest-wet-name")
    const pinName = document.querySelector("#guest-pin-form input[name='guest[signer_name]']")
    if (name && pinName) name.value = pinName.value || "Misafir"
    if (svg) {
      const d = this.points.map((p, i) => `${i === 0 ? "M" : "L"}${p.x.toFixed(1)},${p.y.toFixed(1)}`).join(" ")
      svg.value = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${this.canvas.width} ${this.canvas.height}"><path d="${d}" fill="none" stroke="#111" stroke-width="2"/></svg>`
    }
    if (png) png.value = this.canvas.toDataURL("image/png")
  },
}

export default SignaturePad
