const YtThumb = {
  mounted() {
    this.bind()
  },
  updated() {
    this.bind()
  },
  bind() {
    const fallback = this.el.dataset.fallback
    if (!fallback) return

    this.el.addEventListener(
      "error",
      () => {
        if (this.el.getAttribute("src") !== fallback) {
          this.el.src = fallback
        }
      },
      {once: true}
    )
  },
}

export default YtThumb
