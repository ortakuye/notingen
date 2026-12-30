import {Editor} from "@tiptap/core"
import StarterKit from "@tiptap/starter-kit"
import Placeholder from "@tiptap/extension-placeholder"
import TaskList from "@tiptap/extension-task-list"
import TaskItem from "@tiptap/extension-task-item"
import Link from "@tiptap/extension-link"
import Image from "@tiptap/extension-image"
import {marked} from "marked"
import TurndownService from "turndown"

marked.setOptions({gfm: true, breaks: true})

const turndown = new TurndownService({headingStyle: "atx", codeBlockStyle: "fenced"})
turndown.addRule("taskItem", {
  filter: (node) => node.nodeName === "LI" && node.getAttribute("data-checked") != null,
  replacement: (content, node) => {
    const checked = node.getAttribute("data-checked") === "true"
    return `- [${checked ? "x" : " "}] ${content.trim()}\n`
  },
})

const SLASH_ITEMS = [
  {
    key: "photo",
    label: "Fotoğraf",
    run: () => document.getElementById("note-editor-file")?.click(),
  },
  {key: "h1", label: "Başlık 1", run: (ed) => ed.chain().focus().toggleHeading({level: 1}).run()},
  {key: "h2", label: "Başlık 2", run: (ed) => ed.chain().focus().toggleHeading({level: 2}).run()},
  {key: "todo", label: "Yapılacak", run: (ed) => ed.chain().focus().toggleTaskList().run()},
  {key: "bullet", label: "Madde listesi", run: (ed) => ed.chain().focus().toggleBulletList().run()},
  {key: "number", label: "Numaralı liste", run: (ed) => ed.chain().focus().toggleOrderedList().run()},
  {key: "quote", label: "Alıntı", run: (ed) => ed.chain().focus().toggleBlockquote().run()},
  {key: "code", label: "Kod", run: (ed) => ed.chain().focus().toggleCodeBlock().run()},
  {key: "hr", label: "Ayırıcı", run: (ed) => ed.chain().focus().setHorizontalRule().run()},
  {
    key: "draw",
    label: "Çizim",
    run: (ed) => ed.chain().focus().insertContent({type: "drawing", attrs: {strokes: "[]", label: ""}}).run(),
  },
  {
    key: "link",
    label: "Bağlantı",
    run: (ed) => {
      const url = window.prompt("Bağlantı (https://)")
      if (url) ed.chain().focus().extendMarkRange("link").setLink({href: url}).run()
    },
  },
  {
    key: "image",
    label: "Görsel URL",
    run: (ed) => {
      const url = window.prompt("Görsel adresi (https://)")
      if (url) ed.chain().focus().setImage({src: url}).run()
    },
  },
]

function markdownToHtml(md) {
  const source = (md || "").trim()
  if (!source) return "<p></p>"
  const prepared = window.__notingenMarks ? window.__notingenMarks.marksToHtml(source) : {text: source, notes: {}}
  window.__notingenKenar = prepared.notes
  const html = marked.parse(prepared.text)
  return html.replace(/src="notingen-media:([^"]+)"/g, 'src="/admin/notingen/medya/$1"')
}

function htmlToMarkdown(html) {
  const markedHtml = window.__notingenMarks
    ? window.__notingenMarks.htmlMarksToMarkdown(html || "", window.__notingenKenar || {})
    : html || ""
  return turndown
    .turndown(markedHtml)
    .replace(/\]\(\/admin\/notingen\/medya\/([^)]+)\)/g, "](notingen-media:$1)")
    .replace(/\\(==|\+\+|`|\[|\])/g, "$1")
    .trim()
}

turndown.addRule("noteDrawing", {
  filter: (node) => node.nodeName === "FIGURE" && node.getAttribute("data-drawing") != null,
  replacement: (_content, node) => {
    const strokes = node.getAttribute("data-strokes") || "[]"
    return "\n\n```notingen-cizim\n" + strokes + "\n```\n\n"
  },
})

turndown.addRule("noteMedia", {
  filter: "img",
  replacement: (_content, node) => {
    const src = node.getAttribute("src") || ""
    const alt = node.getAttribute("alt") || "foto"
    const token = src.match(/notingen-media:([^/?#]+)/) || src.match(/\/medya\/([^/?#]+)/)
    if (token) return `![${alt}](notingen-media:${token[1]})`
    return `![${alt}](${src})`
  },
})

function cleanPaste(html) {
  const doc = new DOMParser().parseFromString(html || "", "text/html")
  doc.querySelectorAll("script,style,meta,link").forEach((el) => el.remove())
  doc.querySelectorAll("*").forEach((el) => {
    el.removeAttribute("style")
    el.removeAttribute("class")
  })
  return doc.body.innerHTML
}

function noteHasMarks(md) {
  return /==|\+\+|\[\[kenar:|notingen-cizim|:::notingen-kenar/.test(md || "")
}

async function loadMarks() {
  if (window.__notingenMarks) return window.__notingenMarks
  const mod = await import("./note_marks")
  window.__notingenMarks = mod
  window.__notingenMarkExtensions = [mod.HighlightMark, mod.UnderlineMark, mod.KenarMark, mod.DrawingNode]
  return mod
}

const NoteEditor = {
  loadTypingFeel() {
    const start = () => {
      import("../typing_feel").then((mod) => {
        if (this.editor) mod.attachTypingFeel(this)
      })
    }
    this.el.addEventListener("pointerdown", start, {once: true})
    start()
  },

  async mounted() {
    await loadMarks()
    this.startEditor()
  },

  watchForMarks() {
    const load = () => {
      loadMarks().then((mod) => {
        if (!this.editor) return
        mod.bindMarks(this)
      })
    }
    this.el.addEventListener("pointerup", load, {once: true})
    if ("requestIdleCallback" in window) requestIdleCallback(() => import("./note_marks"))
  },

  startEditor() {
    this.saving = false
    this.slashOpen = false
    this.slashFilter = ""
    this.slashIndex = 0
    this.mode = "visual"
    this.draftKey = `notingen-draft:${this.el.id}`
    this.rev = parseInt(this.el.dataset.rev || "1", 10) || 1
    this.pending = false
    this.lastMarkdown = this.el.dataset.markdown || ""

    this.wrap = this.el.parentElement
    this.menu = this.wrap.querySelector("[data-slash-menu]")
    this.toolbar = this.wrap.querySelector("[data-editor-toolbar]")
    this.modes = this.wrap.querySelector("[data-editor-modes]")
    this.source = this.wrap.querySelector("[data-editor-source]")
    this.statusEl =
      document.querySelector("[data-editor-status]") ||
      this.wrap.querySelector("[data-editor-status]")

    let initial = this.el.dataset.markdown || ""
    let restoredDraft = false
    try {
      const draft = localStorage.getItem(this.draftKey)
      if (draft && draft.trim() && draft.trim() !== initial.trim()) {
        initial = draft
        restoredDraft = true
        this.setStatus("draft", this.statusEl?.dataset.draftLabel || "Unsaved draft")
      }
    } catch (_err) {
      /* private mode */
    }

    if (this.source) this.source.value = initial

    this.editor = new Editor({
      element: this.el,
      extensions: [
        StarterKit.configure({heading: {levels: [1, 2, 3]}}),
        Placeholder.configure({
          placeholder: this.el.dataset.placeholder || "Start writing. Type / for commands.",
        }),
        TaskList,
        TaskItem.configure({nested: true}),
        Link.configure({openOnClick: false, autolink: true}),
        Image,
        ...(window.__notingenMarkExtensions || []),
      ],
      content: markdownToHtml(initial),
      editorProps: {
        attributes: {
          class: "note-editor-prose",
          "data-testid": "note-editor-surface",
          role: "textbox",
          "aria-label": this.el.dataset.ariaLabel || "Note body",
          "aria-multiline": "true",
          enterkeyhint: "enter",
          spellcheck: "true",
        },
        handleKeyDown: (_view, event) => this.onKeyDown(event),
        transformPastedHTML: (html) => cleanPaste(html),
        handleDrop: (_view, event) => this.onDrop(event),
      },
      onUpdate: ({editor}) => {
        if (this.mode !== "visual") return
        this.scheduleSaveMarkdown(htmlToMarkdown(editor.getHTML()))
        this.maybeOpenSlash(editor)
      },
      onSelectionUpdate: () => {
        this.syncToolbar()
        this.syncQuietChrome()
      },
    })

    this.bindToolbar()
    this.bindModes()
    this.bindSource()
    this.bindPasteImage()
    this.bindSaveActions()
    this.bindWritingChrome()
    this.bindNetwork()
    this.syncToolbar()
    this.syncQuietChrome()
    window.setTimeout(() => this.syncQuietChrome(), 50)
    this.kenarNotes = window.__notingenKenar || {}
    if (window.__notingenMarks) window.__notingenMarks.bindMarks(this)
    else this.watchForMarks()
    this.applyModeUi()
    this.focusEditor()
    this.loadTypingFeel()

    this.handleEvent("note-editor:set", ({markdown, rev, force}) => {
      const next = markdown || ""
      if (typeof rev === "number") this.rev = rev
      const current = this.currentMarkdown()
      if (!force && this.pending && current.trim() !== next.trim()) return
      if (!force && current.trim() === next.trim()) return
      if (!force && this.slashOpen) return
      if (this.mode === "source" && this.source) {
        this.source.value = next
        return
      }
      if (!this.editor) return
      const {from, to} = this.editor.state.selection
      this.editor.commands.setContent(markdownToHtml(next), false)
      const size = this.editor.state.doc.content.size
      this.editor.commands.setTextSelection({
        from: Math.min(from, size),
        to: Math.min(to, size),
      })
      if (this.source) this.source.value = next
    })

    this.handleEvent("note-editor:saved", ({rev}) => {
      this.finishSave()
      this.pending = false
      if (typeof rev === "number") this.rev = rev
      this.lastMarkdown = this.currentMarkdown()
      try {
        localStorage.removeItem(this.draftKey)
      } catch (_err) {
        /* ignore */
      }
      this.setStatus("saved", this.statusEl?.dataset.savedLabel || "Saved")
      if (this.statusEl) {
        this.statusEl.classList.remove("is-saved-pop")
        void this.statusEl.offsetWidth
        this.statusEl.classList.add("is-saved-pop")
      }
    })

    this.handleEvent("note-editor:save-failed", () => {
      this.finishSave()
      this.pending = true
      this.setStatus("error", this.statusEl?.dataset.failedLabel || "Save failed")
    })

    this.handleEvent("note-editor:conflict", ({rev}) => {
      this.saving = false
      this.queuedMarkdown = null
      this.pending = true
      if (typeof rev === "number") this.serverRev = rev
      this.setStatus("conflict", this.statusEl?.dataset.conflictLabel || "Save conflict")
    })

    if (restoredDraft) this.scheduleSaveMarkdown(initial)

    // Don't close slash on every host click — only when tapping outside menu.
    this._outside = (e) => {
      if (!this.slashOpen) return
      if (this.menu && this.menu.contains(e.target)) return
      if (this.el.contains(e.target)) return
      this.hideSlash()
    }
    document.addEventListener("pointerdown", this._outside)
  },

  disconnected() {
    this.pending = true
    this.setStatus("pending", this.statusEl?.dataset.pendingLabel || "Save pending")
  },

  reconnected() {
    if (this.pending) this.saveMarkdown(this.currentMarkdown())
  },

  destroyed() {
    if (this.timer) clearTimeout(this.timer)
    document.removeEventListener("pointerdown", this._outside)
    document.removeEventListener("click", this._saveActions)
    window.removeEventListener("offline", this._offline)
    window.removeEventListener("online", this._online)
    document.removeEventListener("click", this._chrome)
    document.removeEventListener("change", this._file)
    this.editor?.destroy()
  },

  bindSaveActions() {
    this._saveActions = (e) => {
      const retry = e.target.closest("#note-save-retry")
      const keepLocal = e.target.closest("#note-conflict-keep-local")
      if (!retry && !keepLocal) return
      e.preventDefault()
      if (retry) this.saveMarkdown(this.currentMarkdown())
      if (keepLocal) {
        this.pushEvent("resolve_note_conflict", {
          choice: "local",
          body: this.currentMarkdown(),
          title: this.currentTitle(),
        })
      }
    }
    document.addEventListener("click", this._saveActions)
  },

  setStatus(state, label) {
    if (!this.statusEl) return
    this.statusEl.dataset.state = state
    const text = this.statusEl.querySelector(".ntg-status-text")
    if (text && label) text.textContent = label
    const dot = this.statusEl.querySelector(".ntg-save-dot")
    if (dot) dot.dataset.state = state
  },

  bindModes() {
    if (!this.modes) return
    this.modes.querySelectorAll("[data-mode]").forEach((btn) => {
      btn.addEventListener("click", (e) => {
        e.preventDefault()
        this.setMode(btn.dataset.mode)
      })
    })
  },

  bindSource() {
    if (!this.source) return
    this.source.addEventListener("input", () => {
      if (this.mode !== "source") return
      this.scheduleSaveMarkdown(this.source.value || "")
    })
  },

  setMode(mode) {
    if (mode !== "visual" && mode !== "source" && mode !== "preview") return
    if (mode === this.mode) return

    const md = this.currentMarkdown()

    if (mode === "source") {
      if (this.source) {
        this.source.value = md
        this.source.focus()
      }
      this.hideSlash()
      this.mode = "source"
      this.applyModeUi()
      return
    }

    if (mode === "preview") {
      this.preview = this.preview || this.wrap?.querySelector("[data-editor-preview]")
      if (this.preview) this.preview.innerHTML = markdownToHtml(md)
      this.hideSlash()
      this.mode = "preview"
      this.applyModeUi()
      return
    }

    if (this.editor) {
      this.editor.commands.setContent(markdownToHtml(md), false)
      this.editor.commands.focus("end")
    }
    this.mode = "visual"
    this.applyModeUi()
    this.scheduleSaveMarkdown(md)
  },

  applyModeUi() {
    if (this.wrap) this.wrap.dataset.mode = this.mode
    this.preview = this.preview || this.wrap?.querySelector("[data-editor-preview]")
    if (this.modes) {
      this.modes.querySelectorAll("[data-mode]").forEach((btn) => {
        const on = btn.dataset.mode === this.mode
        btn.classList.toggle("is-active", on)
        btn.setAttribute("aria-selected", on ? "true" : "false")
      })
    }
    if (this.toolbar && this.mode !== "visual") this.toolbar.hidden = true
    if (this.mode === "visual") this.syncQuietChrome()
    if (this.el) this.el.hidden = this.mode !== "visual"
    if (this.source) this.source.hidden = this.mode !== "source"
    if (this.preview) this.preview.hidden = this.mode !== "preview"
  },

  bindToolbar() {
    if (!this.toolbar) return
    this.toolbar.querySelectorAll("[data-cmd]").forEach((btn) => {
      btn.addEventListener("click", (e) => {
        e.preventDefault()
        if (!this.editor) return
        const cmd = btn.dataset.cmd
        const ed = this.editor.chain().focus()
        switch (cmd) {
          case "h1":
            ed.toggleHeading({level: 1}).run()
            break
          case "h2":
            ed.toggleHeading({level: 2}).run()
            break
          case "bold":
            ed.toggleBold().run()
            break
          case "italic":
            ed.toggleItalic().run()
            break
          case "bullet":
            ed.toggleBulletList().run()
            break
          case "todo":
            ed.toggleTaskList().run()
            break
          case "link": {
            const url = window.prompt("Bağlantı (https://)")
            if (url) ed.extendMarkRange("link").setLink({href: url}).run()
            break
          }
          case "slash":
            this.editor.commands.insertContent("/")
            this.maybeOpenSlash(this.editor)
            break
          default:
            break
        }
        this.syncToolbar()
      })
    })
  },

  syncToolbar() {
    if (!this.toolbar || !this.editor) return
    const ed = this.editor
    this.toolbar.querySelectorAll("[data-cmd]").forEach((btn) => {
      const cmd = btn.dataset.cmd
      let on = false
      if (cmd === "h1") on = ed.isActive("heading", {level: 1})
      if (cmd === "h2") on = ed.isActive("heading", {level: 2})
      if (cmd === "bold") on = ed.isActive("bold")
      if (cmd === "italic") on = ed.isActive("italic")
      if (cmd === "bullet") on = ed.isActive("bulletList")
      if (cmd === "todo") on = ed.isActive("taskList")
      if (cmd === "link") on = ed.isActive("link")
      btn.classList.toggle("is-active", on)
    })
  },


  currentMarkdown() {
    if (this.mode === "source" && this.source) return this.source.value || ""
    if (this.editor) return htmlToMarkdown(this.editor.getHTML())
    return this.el.dataset.markdown || ""
  },

  scheduleSaveMarkdown(markdown) {
    this.pending = true
    this.setStatus("saving", this.statusEl?.dataset.savingLabel || "Saving…")
    try {
      localStorage.setItem(this.draftKey, markdown)
    } catch (_err) {
      /* quota / private */
    }
    if (this.timer) clearTimeout(this.timer)
    this.timer = setTimeout(() => this.saveMarkdown(markdown), 280)
  },

  currentTitle() {
    const input = document.getElementById("note-title-input")
    if (input && typeof input.value === "string") return input.value
    return this.el.dataset.title || ""
  },

  focusEditor() {
    if (!this.editor) return
    window.requestAnimationFrame(() => {
      if (this.mode === "visual" && this.editor) this.editor.commands.focus("end")
    })
  },

  saveMarkdown(markdown) {
    if (this.saving) {
      this.queuedMarkdown = markdown
      return
    }
    if (typeof navigator !== "undefined" && navigator.onLine === false) {
      this.pending = true
      this.setStatus("pending", this.statusEl?.dataset.pendingLabel || "Save pending")
      return
    }
    this.saving = true
    const title = this.currentTitle()
    try {
      localStorage.setItem(this.draftKey, markdown)
    } catch (_err) {
      /* ignore */
    }
    const hidden = document.getElementById("md-note-body-hidden")
    if (hidden) hidden.value = markdown
    this.pending = true
    this.pushEvent("autosave_note", {body: markdown, title, expected_rev: this.rev})
  },

  finishSave() {
    this.saving = false
    if (typeof this.queuedMarkdown === "string") {
      const next = this.queuedMarkdown
      this.queuedMarkdown = null
      this.saveMarkdown(next)
    }
  },

  bindPasteImage() {
    this.el.addEventListener("click", (e) => {
      this.imageTapped = e.target?.tagName === "IMG"
      this.syncQuietChrome()
    })
    this.el.addEventListener("paste", (e) => {
      const items = e.clipboardData?.items
      if (!items || !this.editor) return
      const files = []
      for (const item of items) {
        if (item.type.startsWith("image/")) {
          const file = item.getAsFile()
          if (file) files.push(file)
        }
      }
      if (!files.length) return
      e.preventDefault()
      this.uploadFiles(files)
    })
  },

  onDrop(event) {
    const files = [...(event.dataTransfer?.files || [])].filter((file) => file.type.startsWith("image/"))
    if (!files.length) return false
    event.preventDefault()
    this.uploadFiles(files)
    return true
  },

  bindWritingChrome() {
    this._chrome = (e) => {
      const attach = e.target.closest("[data-editor-attach]")
      if (attach) {
        e.preventDefault()
        document.getElementById("note-editor-file")?.click()
      }
      const plus = e.target.closest("[data-editor-plus]")
      const preview = e.target.closest('[data-mode="preview"]')
      if (plus) {
        e.preventDefault()
        this.openSlashMenu()
      }
      if (preview) {
        e.preventDefault()
        this.setMode(this.mode === "preview" ? "visual" : "preview")
      }
    }
    this._file = (e) => {
      if (e.target?.id !== "note-editor-file") return
      this.uploadFiles([...e.target.files])
      e.target.value = ""
    }
    document.addEventListener("click", this._chrome)
    document.addEventListener("change", this._file)
    this.wrap?.querySelectorAll("[data-move]").forEach((btn) => {
      btn.addEventListener("click", (e) => {
        e.preventDefault()
        this.moveSelected(btn.dataset.move)
      })
    })
    document.addEventListener("click", async (e) => {
      const share = e.target.closest("#publish-share")
      const copy = e.target.closest("#publish-copy")
      const url = share?.dataset.share || copy?.dataset.copy
      if (!url) return
      e.preventDefault()
      try {
        if (share && navigator.share) await navigator.share({url})
        else await navigator.clipboard.writeText(url)
      } catch (_err) {
        /* cancelled */
      }
    })
    if (window.visualViewport) {
      const dock = () => this.dockToolbar()
      window.visualViewport.addEventListener("resize", dock)
      window.visualViewport.addEventListener("scroll", dock)
    }
  },

  bindNetwork() {
    this._offline = () => this.setStatus("pending", this.statusEl?.dataset.pendingLabel || "Save pending")
    this._online = () => {
      if (this.pending) this.saveMarkdown(this.currentMarkdown())
    }
    window.addEventListener("offline", this._offline)
    window.addEventListener("online", this._online)
  },

  syncQuietChrome() {
    this.toolbar = this.wrap?.querySelector("[data-editor-toolbar]") || this.toolbar
    if (!this.toolbar || !this.editor || this.mode !== "visual") return
    const selected = !this.editor.state.selection.empty && !this.editor.isActive("image") && !this.editor.isActive("drawing")
    this.toolbar.hidden = !selected
    this.toolbar.classList.toggle("is-quiet", !selected)
    const image = this.imageTapped && this.editor.isActive("image")
    this.wrap?.querySelectorAll("[data-move]").forEach((btn) => {
      btn.hidden = !image
    })
    this.dockToolbar()
  },

  dockToolbar() {
    if (!this.toolbar || this.toolbar.hidden || !window.visualViewport) return
    if (window.innerWidth > 800) {
      this.toolbar.style.position = ""
      this.toolbar.style.bottom = ""
      return
    }
    const vv = window.visualViewport
    const keyboard = Math.max(0, window.innerHeight - vv.height - vv.offsetTop)
    if (keyboard < 80) {
      this.toolbar.style.position = ""
      this.toolbar.style.bottom = ""
      return
    }
    this.toolbar.style.position = "fixed"
    this.toolbar.style.left = "0.5rem"
    this.toolbar.style.right = "0.5rem"
    this.toolbar.style.bottom = `${keyboard + 8}px`
    this.toolbar.style.zIndex = "30"
  },

  async uploadFiles(files) {
    const noteId = this.el.dataset.noteId
    const status = this.wrap?.querySelector("#note-editor-upload")
    if (!noteId || !files.length) return
    if (status) {
      status.hidden = false
      status.textContent = "Yükleniyor…"
    }
    const uploaded = []
    for (const file of files) {
      const body = new FormData()
      body.append("file", file)
      const csrf = document.querySelector("meta[name='csrf-token']")?.content
      try {
        const res = await fetch(`/admin/notingen/n/${noteId}/medya`, {
          method: "POST",
          headers: csrf ? {"x-csrf-token": csrf} : {},
          body,
        })
        if (!res.ok) throw new Error("upload")
        const data = await res.json()
        const safeAlt = String(file.name || "foto").replace(/"/g, "")
        uploaded.push(`<p><img src="${data.url}" alt="${safeAlt}"></p>`)
      } catch (_err) {
        if (status) status.textContent = "Yüklenemedi. Yeniden dene."
        return
      }
    }
    if (uploaded.length) {
      this.editor?.commands.focus("end")
      this.editor?.chain().focus().insertContent(uploaded.join("")).run()
    }
    if (status) status.textContent = "Eklendi"
    this.scheduleSaveMarkdown(this.currentMarkdown())
  },

  moveSelected(dir) {
    if (!this.editor) return
    const {state} = this.editor
    const {from} = state.selection
    const node = state.doc.nodeAt(from)
    if (!node) return
    const resolved = state.doc.resolve(from)
    const index = resolved.index()
    const parent = resolved.parent
    const swapWith = dir === "up" ? index - 1 : index + 1
    if (swapWith < 0 || swapWith >= parent.childCount) return
    const currentPos = resolved.posAtIndex(index)
    const otherPos = resolved.posAtIndex(swapWith)
    const other = parent.child(swapWith)
    const tr = state.tr
    if (dir === "up") {
      tr.delete(currentPos, currentPos + node.nodeSize)
      tr.insert(otherPos, node)
    } else {
      tr.delete(currentPos, currentPos + node.nodeSize)
      tr.insert(otherPos + other.nodeSize - node.nodeSize, node)
    }
    this.editor.view.dispatch(tr)
    this.scheduleSaveMarkdown(this.currentMarkdown())
  },

  maybeOpenSlash(editor) {
    const {state} = editor
    const {from} = state.selection
    const textBefore = state.doc.textBetween(Math.max(0, from - 40), from, "\n", "\n")
    const match = textBefore.match(/\/([^\s]*)$/)
    if (!match) {
      this.hideSlash()
      return
    }
    this.slashFilter = match[1].toLowerCase()
    this.slashIndex = 0
    this.showSlash()
  },

  filteredSlash() {
    return SLASH_ITEMS.filter(
      (item) =>
        item.label.toLowerCase().includes(this.slashFilter) || item.key.includes(this.slashFilter),
    )
  },

  showSlash() {
    if (!this.menu) return
    const items = this.filteredSlash()
    if (!items.length) {
      this.hideSlash()
      return
    }
    this.slashOpen = true
    this.menu.hidden = false
    this.menu.setAttribute("role", "listbox")
    this.menu.innerHTML = items
      .map(
        (item, idx) =>
          `<button type="button" role="option" class="slash-item ${idx === this.slashIndex ? "is-active" : ""}" data-slash="${item.key}">${item.label}</button>`,
      )
      .join("")
    this.menu.querySelectorAll("[data-slash]").forEach((btn) => {
      btn.addEventListener("click", (e) => {
        e.preventDefault()
        e.stopPropagation()
        this.runSlash(btn.dataset.slash)
      })
    })
    // Keep selected item visible on mobile sheet.
    const active = this.menu.querySelector(".slash-item.is-active")
    if (active) active.scrollIntoView({block: "nearest"})
  },

  openSlashMenu() {
    this.slashFromButton = true
    this.slashFilter = ""
    this.slashIndex = 0
    this.showSlash()
  },

  hideSlash() {
    this.slashFromButton = false
    this.slashOpen = false
    if (this.menu) this.menu.hidden = true
  },

  runSlash(key) {
    const item = SLASH_ITEMS.find((x) => x.key === key)
    if (!item || !this.editor) return
    const {state} = this.editor
    const {from} = state.selection
    const textBefore = state.doc.textBetween(Math.max(0, from - 40), from, "\n", "\n")
    const match = textBefore.match(/(\/[^\s]*)$/)
    if (match && !this.slashFromButton) {
      const deleteFrom = from - match[1].length
      this.editor.chain().focus().deleteRange({from: deleteFrom, to: from}).run()
    }
    this.slashFromButton = false
    item.run(this.editor)
    this.hideSlash()
    this.syncToolbar()
  },

  onKeyDown(event) {
    if (!this.slashOpen) return false
    const items = this.filteredSlash()
    if (event.key === "Escape") {
      this.hideSlash()
      return true
    }
    if (event.key === "ArrowDown") {
      event.preventDefault()
      this.slashIndex = (this.slashIndex + 1) % items.length
      this.showSlash()
      return true
    }
    if (event.key === "ArrowUp") {
      event.preventDefault()
      this.slashIndex = (this.slashIndex - 1 + items.length) % items.length
      this.showSlash()
      return true
    }
    if (event.key === "Enter") {
      event.preventDefault()
      const item = items[this.slashIndex]
      if (item) this.runSlash(item.key)
      return true
    }
    return false
  },
}

export default NoteEditor
