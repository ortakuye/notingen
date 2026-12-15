/**
 * Desktop File System Access API bridge for NOTINGEN Markdown files.
 * Falls back to <input type=file> when the API is unavailable.
 */
const LocalMarkdown = {
  mounted() {
    this.handles = new Map()
    this.staged = new Map()

    this.el.querySelectorAll("[data-local-open]").forEach((btn) => {
      btn.addEventListener("click", (e) => {
        e.preventDefault()
        this.openFile()
      })
    })

    this.el.querySelectorAll("[data-local-save-as]").forEach((btn) => {
      btn.addEventListener("click", (e) => {
        e.preventDefault()
        this.saveAs()
      })
    })

    this.handleEvent("md-local:stage", ({note_uid, body, targets}) => {
      this.staged.set(note_uid, {body, targets})
    })

    this.handleEvent("md-local:write", async (payload) => {
      const {note_uid, body, filename, targets, path_hint} = payload
      if (!(targets || []).includes("desktop")) return

      try {
        let handle = this.handles.get(note_uid)
        if (!handle && "showSaveFilePicker" in window) {
          handle = await window.showSaveFilePicker({
            suggestedName: filename || path_hint || "note.md",
            types: [{description: "Markdown", accept: {"text/markdown": [".md"]}}],
          })
          this.handles.set(note_uid, handle)
        }
        if (handle) {
          const writable = await handle.createWritable()
          await writable.write(body || "")
          await writable.close()
          this.pushEvent("desktop_ack", {note_uid, ok: true, path: handle.name})
          return
        }
        // Fallback download
        const blob = new Blob([body || ""], {type: "text/markdown;charset=utf-8"})
        const url = URL.createObjectURL(blob)
        const a = document.createElement("a")
        a.href = url
        a.download = filename || "note.md"
        a.click()
        URL.revokeObjectURL(url)
        this.pushEvent("desktop_ack", {note_uid, ok: true, path: filename})
      } catch (err) {
        if (err?.name === "AbortError") return
        this.pushEvent("desktop_ack", {note_uid, ok: false, error: String(err)})
      }
    })
  },

  async openFile() {
    try {
      if ("showOpenFilePicker" in window) {
        const [handle] = await window.showOpenFilePicker({
          types: [{description: "Markdown", accept: {"text/markdown": [".md", ".markdown"]}}],
          multiple: false,
        })
        const file = await handle.getFile()
        const body = await file.text()
        const noteUid = crypto.randomUUID()
        this.handles.set(noteUid, handle)
        this.pushEvent("local_opened", {
          name: file.name,
          body,
          path: file.name,
          note_uid: noteUid,
        })
        return
      }

      const input = document.createElement("input")
      input.type = "file"
      input.accept = ".md,text/markdown"
      input.onchange = async () => {
        const file = input.files?.[0]
        if (!file) return
        const body = await file.text()
        this.pushEvent("local_opened", {name: file.name, body, path: file.name})
      }
      input.click()
    } catch (err) {
      if (err?.name !== "AbortError") console.warn("local open failed", err)
    }
  },

  async saveAs() {
    const hidden = document.getElementById("md-note-body-hidden")
    const body = hidden?.value || ""
    this.pushEvent("md-local:write", {
      note_uid: "save-as",
      body,
      filename: "note.md",
      targets: ["desktop"],
    })
    // Direct picker for save-as
    try {
      if (!("showSaveFilePicker" in window)) return
      const handle = await window.showSaveFilePicker({
        suggestedName: "note.md",
        types: [{description: "Markdown", accept: {"text/markdown": [".md"]}}],
      })
      const writable = await handle.createWritable()
      await writable.write(body)
      await writable.close()
    } catch (_err) {
      /* abort */
    }
  },
}

export default LocalMarkdown
