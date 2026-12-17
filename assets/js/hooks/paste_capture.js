// Paste URL on notes home → capture as link block (no form).
const PasteCapture = {
  mounted() {
    this.onPaste = (e) => {
      const text = (e.clipboardData?.getData("text") || "").trim()
      if (!/^https?:\/\/\S+$/i.test(text)) return
      e.preventDefault()
      this.pushEvent("capture_paste", { text })
    }
    this.el.addEventListener("paste", this.onPaste)
  },
  destroyed() {
    this.el.removeEventListener("paste", this.onPaste)
  },
}

export default PasteCapture
