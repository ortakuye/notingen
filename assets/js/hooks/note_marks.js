import {Mark, Node} from "@tiptap/core"

export const HighlightMark = Mark.create({
  name: "highlight",
  addAttributes() {
    return {color: {default: "sari"}}
  },
  parseHTML() {
    return [{tag: "mark"}]
  },
  renderHTML({HTMLAttributes}) {
    return ["mark", {"data-color": HTMLAttributes.color || "sari"}, 0]
  },
})

export const UnderlineMark = Mark.create({
  name: "inkUnderline",
  addAttributes() {
    return {style: {default: "straight"}}
  },
  parseHTML() {
    return [{tag: "u"}]
  },
  renderHTML({HTMLAttributes}) {
    return ["u", {"data-style": HTMLAttributes.style || "straight"}, 0]
  },
})

export const KenarMark = Mark.create({
  name: "kenar",
  addAttributes() {
    return {id: {default: null}}
  },
  parseHTML() {
    return [{tag: "span[data-kenar]"}]
  },
  renderHTML({HTMLAttributes}) {
    return ["span", {"data-kenar": HTMLAttributes.id, class: "kenar-mark"}, 0]
  },
})

export const DrawingNode = Node.create({
  name: "drawing",
  group: "block",
  atom: true,
  addAttributes() {
    return {
      strokes: {
        default: "[]",
        parseHTML: (el) => el.getAttribute("data-strokes") || "[]",
        renderHTML: (attrs) => ({"data-strokes": attrs.strokes || "[]"}),
      },
      label: {
        default: "",
        parseHTML: (el) => el.getAttribute("data-label") || "",
        renderHTML: (attrs) => ({"data-label": attrs.label || ""}),
      },
    }
  },
  parseHTML() {
    return [{tag: "figure[data-drawing]"}]
  },
  renderHTML({HTMLAttributes}) {
    return [
      "figure",
      {"data-drawing": "1", "data-strokes": HTMLAttributes.strokes || HTMLAttributes["data-strokes"] || "[]", "data-label": HTMLAttributes.label || HTMLAttributes["data-label"] || ""},
      ["figcaption", {}, HTMLAttributes.label || ""],
    ]
  },
})

const COLORS = ["sari", "yesil", "mavi", "pembe"]

export function marksToHtml(md) {
  let text = md || ""
  const notes = {}
  text = text.replace(/\\(==|\+\+|`|\[|\])/g, "$1")
  text = text.replace(/\n?:::notingen-kenar\n([\s\S]*?)\n:::/, (_all, body) => {
    body.split("\n").forEach((line) => {
      const idx = line.indexOf("\t")
      if (idx > 0) notes[line.slice(0, idx)] = line.slice(idx + 1)
    })
    return ""
  })
  text = text.replace(/```notingen-cizim\s*([\s\S]*?)```/g, (_all, json) => {
    const safe = json.trim().replace(/"/g, "&quot;")
    return `<figure data-drawing="1" data-strokes="${safe}"></figure>`
  })
  text = text.replace(/`notingen-cizim\s*([^`]*)`/g, (_all, json) => {
    const safe = json.trim().replace(/"/g, "&quot;")
    return `<figure data-drawing="1" data-strokes="${safe}"></figure>`
  })
  text = text.replace(/\[\[kenar:([^\]]+)\]\]([\s\S]*?)\[\[\/kenar\]\]/g, '<span data-kenar="$1">$2</span>')
  text = text.replace(/==(.+?)==\{(sari|yesil|mavi|pembe)\}/g, '<mark data-color="$2">$1</mark>')
  text = text.replace(/==(.+?)==/g, '<mark data-color="sari">$1</mark>')
  text = text.replace(/\+\+~(.+?)~\+\+/g, '<u data-style="hand">$1</u>')
  text = text.replace(/\+\+(.+?)\+\+/g, '<u data-style="straight">$1</u>')
  return {text, notes}
}

export function htmlMarksToMarkdown(html, notes) {
  const box = document.createElement("div")
  box.innerHTML = html || ""
  box.querySelectorAll("mark").forEach((el) => {
    const color = el.getAttribute("data-color") || "sari"
    el.replaceWith(document.createTextNode(`==${el.textContent}=={${color}}`))
  })
  box.querySelectorAll("u").forEach((el) => {
    const inner = el.getAttribute("data-style") === "hand" ? `~${el.textContent}~` : el.textContent
    el.replaceWith(document.createTextNode(`++${inner}++`))
  })
  box.querySelectorAll("span[data-kenar]").forEach((el) => {
    const id = el.getAttribute("data-kenar")
    el.replaceWith(document.createTextNode(`[[kenar:${id}]]${el.textContent}[[/kenar]]`))
  })
  box.querySelectorAll("figure[data-drawing]").forEach((el) => {
    const strokes = el.getAttribute("data-strokes") || "[]"
    el.replaceWith(document.createTextNode(`\n\`\`\`notingen-cizim\n${strokes}\n\`\`\`\n`))
  })
  let md = box.innerHTML
  const lines = Object.entries(notes || {})
    .filter(([, value]) => value)
    .map(([id, value]) => `${id}\t${value}`)
  if (lines.length) md += `\n\n:::notingen-kenar\n${lines.join("\n")}\n:::`
  return md
}

export function bindMarks(hook) {
  hook.kenarNotes = hook.kenarNotes || {}
  hook.markColor = localStorage.getItem("notingen-mark-color") || "sari"
  hook.penMode = localStorage.getItem("notingen-pen-mode") || "yaz"
  ensureChrome(hook)
  hook.editor.on("selectionUpdate", () => syncPenCase(hook))
  const fig = hook.el.querySelector("figure[data-drawing]")
  if (fig) {
    try { paintDrawing(hook, JSON.parse(fig.getAttribute("data-strokes") || "[]")) } catch (_err) {}
  }
  hook.el.addEventListener("pointerdown", (event) => onPointerDown(hook, event))
  hook.el.addEventListener("pointermove", (event) => onPointerMove(hook, event), {passive: false})
  hook.el.addEventListener("pointerup", (event) => onPointerUp(hook, event))
  window.addEventListener("pagehide", () => persistDraft(hook))
}


function ensureVisibleTools(hook) {
  const chrome = hook.wrap?.querySelector(".note-editor-chrome")
  if (!chrome || document.getElementById("note-mark-tools")) return
  const box = document.createElement("div")
  box.id = "note-mark-tools"
  box.className = "note-mark-tools"
  box.innerHTML = `
    <button type="button" data-mark="draw" class="toolbar-btn">Çizim</button>
    <button type="button" data-mark="highlight" class="toolbar-btn">Vurgula</button>
    <button type="button" data-mark="underline" class="toolbar-btn" hidden>Altını çiz</button>
    <button type="button" data-mark="kenar" class="toolbar-btn" hidden>Kenar notu</button>
    <button type="button" id="pen-switch-visible" class="toolbar-btn" hidden>Kalem: Yaz</button>
  `
  chrome.appendChild(box)
  const preview = document.getElementById("note-editor-preview")
  if (preview && !document.getElementById("note-more-tools")) {
    const more = document.createElement("button")
    more.type = "button"
    more.id = "note-more-tools"
    more.className = "toolbar-btn"
    more.textContent = "⋯"
    more.setAttribute("aria-label", "Diğer")
    chrome.appendChild(more)
    preview.hidden = true
    more.addEventListener("click", () => {
      preview.hidden = !preview.hidden
    })
  }
  hook.editor.on("selectionUpdate", () => syncExtraTools(hook))
  box.addEventListener("pointerdown", (event) => event.preventDefault())
  box.addEventListener("click", (event) => {
    const btn = event.target.closest("button")
    if (!btn) return
    event.preventDefault()
    if (btn.id === "pen-switch-visible") {
      togglePen(hook)
      syncPenLabels(hook)
      return
    }
    if (btn.dataset.mark === "draw") {
      startDrawingMode(hook)
      return
    }
    applyOrPick(hook, btn.dataset.mark)
    if (btn.dataset.mark === "highlight") hook.marker = hook.marker || "highlight"
    syncToolState(hook)
  })
}

function syncPenLabels(hook) {
  const label = hook.penMode === "ciz" ? "Kalem: Çiz" : "Kalem: Yaz"
  const a = document.getElementById("pen-switch")
  const b = document.getElementById("pen-switch-visible")
  if (a) a.textContent = label
  if (b) b.textContent = label
}

function syncExtraTools(hook) {
  const {from, to} = hook.editor.state.selection
  const drawing = hook.editor.isActive("drawing") || !!hook.el.querySelector("figure[data-drawing].ProseMirror-selectednode")
  const extra = !drawing && (from !== to || !!hook.marker)
  const box = document.getElementById("note-mark-tools")
  if (!box) return
  box.querySelectorAll('[data-mark="underline"], [data-mark="kenar"]').forEach((btn) => { btn.hidden = !extra })
  const pen = document.getElementById("pen-switch-visible")
  if (pen) pen.hidden = !hook.drawMode
}

function syncToolState(hook) {
  syncExtraTools(hook)
  const box = document.getElementById("note-mark-tools")
  if (!box) return
  box.querySelectorAll("[data-mark]").forEach((btn) => {
    const on = hook.marker === btn.dataset.mark || (btn.dataset.mark === "draw" && hook.drawMode)
    btn.setAttribute("aria-pressed", on ? "true" : "false")
    btn.classList.toggle("is-on", !!on)
  })
}

function startDrawingMode(hook) {
  hook.drawMode = !hook.drawMode
  hook.marker = null
  if (hook.drawMode && !hook.el.querySelector("figure[data-drawing]")) {
    const end = hook.editor.state.doc.content.size
    hook.editor.chain().focus().insertContentAt(end, {type: "drawing", attrs: {strokes: "[]", label: ""}}).run()
  }
  hook.el.classList.toggle("is-drawing", !!hook.drawMode)
  syncToolState(hook)
  const fig = hook.el.querySelector("figure[data-drawing]")
  if (fig && hook.drawMode) fig.scrollIntoView({block: "nearest"})
}

function ensureChrome(hook) {
  ensureVisibleTools(hook)
  if (document.getElementById("pen-case")) return
  const bar = document.createElement("div")
  bar.id = "pen-case"
  bar.hidden = true
  bar.innerHTML = `
    <button type="button" data-mark="highlight" class="toolbar-btn">Vurgula</button>
    <button type="button" data-mark="underline" class="toolbar-btn">Altını çiz</button>
    <button type="button" data-mark="kenar" class="toolbar-btn">Kenar notu</button>
    <button type="button" data-mark="more" class="toolbar-btn" aria-label="Diğer biçimler">···</button>
    <button type="button" data-mark="colors" class="toolbar-btn" aria-label="Renkler">▾</button>
    <button type="button" id="marker-done" class="toolbar-btn" hidden>Bitti</button>
    <button type="button" id="pen-switch" class="toolbar-btn" hidden>Kalem: Yaz</button>
  `
  document.body.appendChild(bar)
  bar.addEventListener("click", (event) => {
    const btn = event.target.closest("button")
    if (!btn) return
    event.preventDefault()
    if (btn.id === "marker-done") return putMarkerDown(hook)
    if (btn.id === "pen-switch") return togglePen(hook)
    if (btn.dataset.mark === "colors") return cycleColor(hook)
    if (btn.dataset.mark === "more") {
      const toolbar = document.getElementById("note-editor-toolbar")
      if (toolbar) toolbar.hidden = !toolbar.hidden
      return
    }
    applyOrPick(hook, btn.dataset.mark)
  })
}

function syncPenCase(hook) {
  const bar = document.getElementById("pen-case")
  if (!bar || !hook.editor) return
  const {from, to} = hook.editor.state.selection
  const show = from !== to || hook.marker || hook.penSeen
  bar.hidden = !show
  const done = document.getElementById("marker-done")
  if (done) done.hidden = !hook.marker
  dock(bar)
}

function dock(bar) {
  const vv = window.visualViewport
  if (!vv) return
  const keyboard = Math.max(0, window.innerHeight - vv.height - vv.offsetTop)
  bar.style.bottom = `${keyboard + 72}px`
}

function applyOrPick(hook, kind) {
  const {from, to} = hook.editor.state.selection
  if (from === to) {
    hook.marker = kind
    syncPenCase(hook)
    return
  }
  applyMark(hook, kind)
}

function applyMark(hook, kind) {
  const chain = hook.editor.chain().focus()
  if (kind === "highlight") {
    if (hook.editor.isActive("highlight")) chain.unsetMark("highlight").run()
    else chain.setMark("highlight", {color: hook.markColor}).run()
  } else if (kind === "underline") {
    if (hook.editor.isActive("inkUnderline")) chain.unsetMark("inkUnderline").run()
    else chain.setMark("inkUnderline", {style: "straight"}).run()
  } else if (kind === "kenar") {
    const id = "k" + Date.now().toString(36)
    const text = hook.editor.state.doc.textBetween(hook.editor.state.selection.from, hook.editor.state.selection.to, " ")
    const note = window.prompt("Kenar notu")
    if (!note) return
    hook.kenarNotes[id] = note
    chain.setMark("kenar", {id}).run()
    hook.scheduleSaveMarkdown(hook.currentMarkdown())
    showKenar(hook, id, text)
  }
}

function cycleColor(hook) {
  const idx = COLORS.indexOf(hook.markColor)
  hook.markColor = COLORS[(idx + 1) % COLORS.length]
  localStorage.setItem("notingen-mark-color", hook.markColor)
}

function putMarkerDown(hook) {
  hook.marker = null
  syncPenCase(hook)
}

function togglePen(hook) {
  hook.penMode = hook.penMode === "ciz" ? "yaz" : "ciz"
  localStorage.setItem("notingen-pen-mode", hook.penMode)
  const btn = document.getElementById("pen-switch")
  if (btn) btn.textContent = hook.penMode === "ciz" ? "Kalem: Çiz" : "Kalem: Yaz"
}

function onPointerDown(hook, event) {
  if (event.pointerType === "pen") {
    hook.penSeen = true
    const sw = document.getElementById("pen-switch")
    if (sw) sw.hidden = false
    syncPenCase(hook)
  }
  if (hook.marker) {
    hook.swipe = {x: event.clientX, y: event.clientY, marking: false, touch: event.pointerType === "touch"}
  }
  if (hook.drawMode && event.target.closest?.("figure[data-drawing]")) {
    event.preventDefault()
    startStroke(hook, event)
    return
  }
  if (shouldDraw(hook, event)) {
    event.preventDefault()
    startStroke(hook, event)
  }
}

function onPointerMove(hook, event) {
  if (hook.drawing) {
    event.preventDefault()
    const points = event.getCoalescedEvents ? event.getCoalescedEvents() : [event]
    points.forEach((point) => addPoint(hook, point))
    return
  }
  if (!hook.marker || !hook.swipe) return
  const dx = Math.abs(event.clientX - hook.swipe.x)
  const dy = Math.abs(event.clientY - hook.swipe.y)
  if (!hook.swipe.marking && dy > dx && dy > 12) {
    hook.swipe = null
    return
  }
  if (hook.swipe.marking && hook.swipe.touch) event.preventDefault()
  if (dx > 8) {
    hook.swipe.marking = true
    markWordAt(hook, event.clientX, event.clientY)
  }
}

function onPointerUp(hook, event) {
  if (hook.drawing) finishStroke(hook)
  if (hook.marker && hook.swipe?.marking) {
    hook.editor.commands.focus()
  }
  hook.swipe = null
  if (event.pointerType === "pen" && hook.penMode === "yaz") return
}

function shouldDraw(hook, event) {
  if (event.pointerType === "pen" && hook.penMode === "ciz") return true
  if (event.pointerType !== "pen" && event.target.closest?.("[data-drawing]")) return true
  return false
}

function startStroke(hook, event) {
  hook.drawing = {points: [], color: "#1d4d3a", size: 2 + (event.pressure || 0.5) * 3}
  addPoint(hook, event)
}

function addPoint(hook, event) {
  if (!hook.drawing) return
  const fig = hook.el.querySelector("figure[data-drawing]")
  const box = fig ? fig.getBoundingClientRect() : {left: 0, top: 0, width: 640, height: 240}
  const x = ((event.clientX - box.left) / Math.max(box.width, 1)) * 640
  const y = ((event.clientY - box.top) / Math.max(box.height, 1)) * 240
  hook.drawing.points.push([Math.round(x), Math.round(y), Number((event.pressure || 0.5).toFixed(2))])
  persistDraft(hook)
}

function finishStroke(hook) {
  const stroke = hook.drawing
  hook.drawing = null
  if (!stroke || stroke.points.length < 2) return
  const strokes = currentStrokes(hook)
  strokes.push(compactStroke(stroke))
  const json = JSON.stringify(strokes)
  const existing = hook.editor.getAttributes("drawing")
  if (hook.editor.isActive("drawing") || hook.el.querySelector("figure[data-drawing]")) {
    hook.editor.commands.updateAttributes("drawing", {strokes: json})
  } else {
    hook.editor.chain().focus().insertContent({type: "drawing", attrs: {strokes: json, label: ""}}).run()
  }
  paintDrawing(hook, strokes)
  try {
    localStorage.removeItem(draftKey(hook))
  } catch (_err) {}
  hook.scheduleSaveMarkdown(hook.currentMarkdown())
}

function compactStroke(stroke) {
  let px = 0
  let py = 0
  const points = stroke.points.map(([x, y, p], idx) => {
    const next = idx === 0 ? [x, y, p] : [x - px, y - py, p]
    px = x
    py = y
    return next
  })
  return {c: stroke.color, s: stroke.size, p: points}
}

function drawingInk(stroke) {
  const dark = document.documentElement.dataset.theme === "dark" || document.documentElement.dataset.appearance === "dark" || (!document.documentElement.dataset.theme && window.matchMedia("(prefers-color-scheme: dark)").matches)
  const eink = document.documentElement.dataset.appearance === "eink"
  if (eink) return "#000"
  if (dark) return "#f3e6c4"
  return stroke.c || stroke.color || "#1d4d3a"
}

function paintDrawing(hook, strokes) {
  const figure = hook.el.querySelector("figure[data-drawing]")
  if (!figure) return
  let canvas = figure.querySelector("canvas")
  if (!canvas) {
    canvas = document.createElement("canvas")
    canvas.width = 640
    canvas.height = 240
    figure.prepend(canvas)
  }
  const ctx = canvas.getContext("2d")
  ctx.clearRect(0, 0, canvas.width, canvas.height)
  strokes.forEach((stroke) => {
    const pts = stroke.p || stroke.points || []
    if (!pts.length) return
    ctx.beginPath()
    let x = 0
    let y = 0
    pts.forEach((pt, idx) => {
      if (stroke.p) {
        x += pt[0]
        y += pt[1]
      } else {
        x = pt[0]
        y = pt[1]
      }
      if (idx === 0) ctx.moveTo(x, y)
      else ctx.lineTo(x, y)
    })
    ctx.strokeStyle = drawingInk(stroke)
    ctx.lineWidth = stroke.s || 2
    ctx.stroke()
  })
}

function currentStrokes(hook) {
  const node = hook.el.querySelector("figure[data-drawing]")
  if (!node) return []
  try {
    return JSON.parse(node.getAttribute("data-strokes") || "[]")
  } catch (_err) {
    return []
  }
}

function persistDraft(hook) {
  if (!hook.drawing) return
  try {
    localStorage.setItem(draftKey(hook), JSON.stringify(hook.drawing))
  } catch (_err) {}
}

function draftKey(hook) {
  return `notingen-stroke:${hook.el.id}`
}

function markWordAt(hook, x, y) {
  const pos = hook.editor.view.posAtCoords({left: x, top: y})
  if (!pos) return
  const resolved = hook.editor.state.doc.resolve(pos.pos)
  const start = resolved.start()
  const text = resolved.parent.textContent || ""
  const offset = resolved.parentOffset
  let a = offset
  let b = offset
  while (a > 0 && /\S/.test(text[a - 1])) a--
  while (b < text.length && /\S/.test(text[b])) b++
  hook.editor.commands.setTextSelection({from: start + a, to: start + b})
  applyMark(hook, hook.marker)
}

function showKenar(hook, id, quote) {
  let card = document.getElementById("kenar-card")
  if (!card) {
    card = document.createElement("aside")
    card.id = "kenar-card"
    card.className = "kenar-card"
    document.body.appendChild(card)
  }
  card.hidden = false
  card.innerHTML = `<p>${quote || ""}</p><p>${hook.kenarNotes[id] || ""}</p><button type="button" class="toolbar-btn">Kapat</button>`
  card.querySelector("button").onclick = () => {
    card.hidden = true
  }
}
