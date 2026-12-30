import {Plugin, PluginKey} from "@tiptap/pm/state"
import {Decoration, DecorationSet} from "@tiptap/pm/view"
// Typing feel matched to the approved trial page.
// Sound stays off until the person turns it on. Visual ink is on by default.

const BACK = "aıou"
const FRONT = "eiöü"
const HARD = "pçtkq"
const NASAL = "mn"
const LIQUID = "lr"
const SOFT = "bcçdfgğhjşsvyzwx"
const VOWEL_SEMI = {a: 0, ı: 3, o: 5, u: 7, e: 10, i: 12, ö: 15, ü: 17}
const D3 = 146.83

const TUNINGS = {
  sakin: {gain: 0.78, bright: 900, body: 0.55, decay: 0.16, knock: 0.05, shift: -2},
  tok: {gain: 1, bright: 1400, body: 0.85, decay: 0.11, knock: 0.042, shift: 0},
  parlak: {gain: 0.92, bright: 2300, body: 0.6, decay: 0.13, knock: 0.034, shift: 3},
}

function lower(ch) {
  return ch.toLocaleLowerCase("tr-TR")
}

export function classify(ch) {
  if (ch === "\n") return {kind: "enter", low: ch}
  if (ch === " " || ch === "\t") return {kind: "space", low: ch}
  const low = lower(ch)
  if (BACK.includes(low) || FRONT.includes(low)) return {kind: "vowel", low}
  if (HARD.includes(low)) return {kind: "hard", low}
  if (NASAL.includes(low)) return {kind: "nasal", low}
  if (LIQUID.includes(low)) return {kind: "liquid", low}
  if (SOFT.includes(low)) return {kind: "soft", low}
  if (".!?…".includes(ch)) return {kind: "stop", low}
  if (",;:\"'()-–—".includes(ch)) return {kind: "punct", low}
  return {kind: "other", low}
}

function isFront(low) {
  return FRONT.includes(low)
}

function makeNoise(ctx) {
  const len = Math.floor(ctx.sampleRate * 0.5)
  const buf = ctx.createBuffer(1, len, ctx.sampleRate)
  const d = buf.getChannelData(0)
  let seed = 22222
  for (let i = 0; i < len; i++) {
    seed = (seed * 16807) % 2147483647
    d[i] = (seed / 2147483647) * 2 - 1
  }
  return buf
}

function env(g, t, peak, attack, decay) {
  g.gain.setValueAtTime(0.0001, t)
  g.gain.exponentialRampToValueAtTime(Math.max(peak, 0.0002), t + attack)
  g.gain.exponentialRampToValueAtTime(0.0001, t + attack + decay)
}

function noiseBurst(e, dest, t, peak, freq, q, decay, type) {
  const src = e.ctx.createBufferSource()
  src.buffer = e.noise
  const f = e.ctx.createBiquadFilter()
  f.type = type
  f.frequency.value = freq
  f.Q.value = q
  const g = e.ctx.createGain()
  env(g, t, peak, 0.0015, decay)
  src.connect(f).connect(g).connect(dest)
  src.start(t, Math.random() * 0.3)
  src.stop(t + decay + 0.02)
}

function tone(e, dest, t, freq, peak, attack, decay, type, endFreq) {
  const o = e.ctx.createOscillator()
  o.type = type
  o.frequency.setValueAtTime(freq, t)
  if (endFreq) o.frequency.exponentialRampToValueAtTime(endFreq, t + attack + decay)
  const g = e.ctx.createGain()
  env(g, t, peak, attack, decay)
  o.connect(g).connect(dest)
  o.start(t)
  o.stop(t + attack + decay + 0.03)
}

function speedFactor(e, now) {
  const dt = now - e.lastAt
  e.lastAt = now
  const inst = dt < 0.045 ? 0.55 : dt < 0.08 ? 0.72 : dt < 0.14 ? 0.88 : 1
  e.speed = e.speed * 0.6 + inst * 0.4
  return e.speed
}

function voice(e, t) {
  e.active = e.active.filter((v) => v.end > e.ctx.currentTime - 0.01)
  if (e.active.length >= 5) {
    const oldest = e.active.shift()
    if (oldest) {
      try {
        oldest.gain.gain.cancelScheduledValues(t)
        oldest.gain.gain.setTargetAtTime(0.0001, t, 0.012)
      } catch (_err) {}
    }
  }
  const g = e.ctx.createGain()
  g.gain.value = 1
  g.connect(e.master)
  e.active.push({end: t + 0.4, gain: g})
  return g
}

function playChar(e, ch, tuning, level, when, vary) {
  const spec = TUNINGS[tuning] || TUNINGS.tok
  const c = classify(ch)
  const dest = voice(e, when)
  if (!dest) return
  const v = vary ? 0.94 + Math.random() * 0.12 : 1
  const lvl = level * spec.gain * v
  const semis = spec.shift
  if (c.kind === "vowel") {
    const f = D3 * Math.pow(2, ((VOWEL_SEMI[c.low] ?? 0) + semis) / 12)
    tone(e, dest, when, f, 0.16 * lvl * spec.body, 0.004, spec.decay, "sine")
    tone(e, dest, when, f * 2, 0.035 * lvl, 0.003, spec.decay * 0.45, "sine")
    tone(e, dest, when, f * 3.01, 0.012 * lvl, 0.002, 0.03, "sine")
    noiseBurst(e, dest, when, 0.05 * lvl, 520, 1.2, 0.018, "bandpass")
    tone(e, dest, when, 120, 0.05 * lvl, 0.002, 0.035, "sine", 70)
  } else if (c.kind === "hard" || c.kind === "soft" || c.kind === "nasal" || c.kind === "liquid" || c.kind === "other") {
    const k = spec.knock
    if (c.kind === "hard") {
      noiseBurst(e, dest, when, 0.11 * lvl, spec.bright * 1.25, 1.4, k * 0.55, "bandpass")
      tone(e, dest, when, 150, 0.13 * lvl, 0.0015, k, "sine", 85)
    } else if (c.kind === "nasal") {
      noiseBurst(e, dest, when, 0.05 * lvl, spec.bright * 0.55, 2.2, k * 0.8, "bandpass")
      tone(e, dest, when, 105, 0.15 * lvl, 0.003, k * 1.3, "sine", 80)
    } else if (c.kind === "liquid") {
      noiseBurst(e, dest, when, 0.06 * lvl, spec.bright * 0.8, 0.9, k * 1.1, "bandpass")
      tone(e, dest, when, 135, 0.1 * lvl, 0.003, k, "sine", 95)
    } else {
      noiseBurst(e, dest, when, 0.08 * lvl, spec.bright * 0.85, 1.1, k * 0.7, "bandpass")
      tone(e, dest, when, 125, 0.12 * lvl, 0.002, k, "sine", 80)
    }
  } else if (c.kind === "space") {
    const src = e.ctx.createBufferSource()
    src.buffer = e.noise
    const f = e.ctx.createBiquadFilter()
    f.type = "bandpass"
    f.frequency.setValueAtTime(700, when)
    f.frequency.exponentialRampToValueAtTime(1500, when + 0.09)
    f.Q.value = 0.8
    const g = e.ctx.createGain()
    g.gain.setValueAtTime(0.0001, when)
    g.gain.exponentialRampToValueAtTime(0.11 * lvl, when + 0.03)
    g.gain.exponentialRampToValueAtTime(0.0001, when + 0.13)
    src.connect(f).connect(g).connect(dest)
    src.start(when, Math.random() * 0.3)
    src.stop(when + 0.16)
  } else if (c.kind === "stop") {
    const f = D3 * Math.pow(2, semis / 12) * 0.5
    tone(e, dest, when, f, 0.14 * lvl, 0.006, 0.32, "sine")
    tone(e, dest, when, f * 1.5, 0.05 * lvl, 0.006, 0.26, "sine")
    noiseBurst(e, dest, when, 0.05 * lvl, 600, 1, 0.02, "bandpass")
  } else if (c.kind === "enter") {
    tone(e, dest, when, 95, 0.2 * lvl, 0.003, 0.16, "sine", 52)
    noiseBurst(e, dest, when, 0.07 * lvl, 380, 0.9, 0.05, "lowpass")
  } else if (c.kind === "punct") {
    noiseBurst(e, dest, when, 0.05 * lvl, 1800, 1.5, 0.02, "bandpass")
    tone(e, dest, when, 170, 0.05 * lvl, 0.002, 0.03, "sine", 110)
  }
}

function playDelete(e, tuning, level, when) {
  const spec = TUNINGS[tuning] || TUNINGS.tok
  const dest = voice(e, when)
  if (!dest) return
  const lvl = level * spec.gain
  const src = e.ctx.createBufferSource()
  src.buffer = e.noise
  const f = e.ctx.createBiquadFilter()
  f.type = "bandpass"
  f.frequency.setValueAtTime(500, when)
  f.frequency.exponentialRampToValueAtTime(1600, when + 0.07)
  f.Q.value = 1.2
  const g = e.ctx.createGain()
  g.gain.setValueAtTime(0.0001, when)
  g.gain.exponentialRampToValueAtTime(0.05 * lvl, when + 0.045)
  g.gain.exponentialRampToValueAtTime(0.0001, when + 0.08)
  src.connect(f).connect(g).connect(dest)
  src.start(when, Math.random() * 0.3)
  src.stop(when + 0.1)
  tone(e, dest, when, 140, 0.05 * lvl, 0.02, 0.05, "sine", 210)
}

function playLanding(e, tuning, level, when) {
  const spec = TUNINGS[tuning] || TUNINGS.tok
  const dest = voice(e, when)
  if (!dest) return
  const lvl = level * spec.gain
  tone(e, dest, when, 80, 0.18 * lvl, 0.004, 0.2, "sine", 48)
  noiseBurst(e, dest, when, 0.05 * lvl, 420, 0.8, 0.06, "lowpass")
}

function isLowSurrogate(code) {
  return code >= 0xdc00 && code <= 0xdfff
}

function diffText(a, b) {
  let p = 0
  const min = Math.min(a.length, b.length)
  while (p < min && a.charCodeAt(p) === b.charCodeAt(p)) p++
  if (p > 0 && p < a.length && isLowSurrogate(a.charCodeAt(p))) p--
  let s = 0
  while (s < a.length - p && s < b.length - p && a.charCodeAt(a.length - 1 - s) === b.charCodeAt(b.length - 1 - s)) s++
  if (s > 0 && isLowSurrogate(a.charCodeAt(a.length - s))) s--
  return {start: p, removed: a.slice(p, a.length - s), inserted: b.slice(p, b.length - s)}
}

function cpLen(s) {
  let n = 0
  for (const _ of s) n++
  return n
}

function buildMark(text, w, h) {
  const chars = Array.from(text || "")
  const segs = []
  const dots = []
  if (!chars.length) return {segs, dots}
  const sentences = text.split(/[.!?…\n]+/).map((s) => s.trim()).filter(Boolean)
  const avg = sentences.length ? sentences.reduce((a, s) => a + s.length, 0) / sentences.length : 20
  const swing = Math.max(0.55, Math.min(1, 28 / Math.max(avg, 8)))
  const pad = 6
  const n = chars.length
  const step = (w - pad * 2) / Math.max(n - 1, 1)
  const mid = h / 2
  let px = pad
  let py = mid
  let started = false
  let run = ""
  chars.forEach((ch, i) => {
    const c = classify(ch)
    const x = pad + i * step
    let y = mid
    if (c.kind === "vowel") {
      const semi = VOWEL_SEMI[c.low] ?? 0
      y = mid + (8.5 - semi) * (h / 26) * swing * 1.15
    } else if (c.kind === "space") y = mid
    else if (c.kind === "stop" || c.kind === "enter") y = mid + h * 0.3
    else if (c.kind === "hard") y = mid - h * 0.12
    else if (c.kind === "nasal") y = mid + h * 0.1
    else if (c.kind === "liquid") y = mid - h * 0.04
    else y = mid + h * 0.05
    if (!started) {
      run = "M" + x.toFixed(1) + " " + y.toFixed(1)
      started = true
    } else {
      const cx = (px + x) / 2
      run += " C" + cx.toFixed(1) + " " + py.toFixed(1) + " " + cx.toFixed(1) + " " + y.toFixed(1) + " " + x.toFixed(1) + " " + y.toFixed(1)
    }
    if (c.kind === "vowel") dots.push({x, y, kind: isFront(c.low) ? "front" : "back"})
    if (c.kind === "stop") dots.push({x, y, kind: "stop"})
    px = x
    py = y
  })
  if (run) segs.push({d: run, kind: "cons"})
  return {segs, dots}
}

function motifOf(text) {
  return Array.from(text).filter((ch) => classify(ch).kind !== "other")
}

function soundOn() {
  return localStorage.getItem("notingen-typing-sound") === "1"
}

function tuningNow() {
  const t = localStorage.getItem("notingen-typing-tuning") || "tok"
  return TUNINGS[t] ? t : "tok"
}

let engine = null
let audioBlocked = false

function ensureAudio() {
  if (audioBlocked) return null
  try {
    if (!engine) {
      const AC = window.AudioContext || window.webkitAudioContext
      if (!AC) {
        audioBlocked = true
        return null
      }
      const ctx = new AC()
      const master = ctx.createGain()
      master.gain.value = 0.7
      const comp = ctx.createDynamicsCompressor()
      comp.threshold.value = -10
      comp.knee.value = 6
      comp.ratio.value = 8
      comp.attack.value = 0.002
      comp.release.value = 0.12
      master.connect(comp).connect(ctx.destination)
      engine = {ctx, master, noise: makeNoise(ctx), active: [], lastAt: -10, speed: 1}
    }
    if (engine.ctx.state === "suspended") engine.ctx.resume().catch(() => undefined)
    return engine
  } catch (_err) {
    audioBlocked = true
    return null
  }
}

function soundFor(kind, inserted) {
  if (!soundOn()) return
  const e = ensureAudio()
  if (!e) return
  const tuning = tuningNow()
  try {
    const now = e.ctx.currentTime + 0.005
    if (kind === "delete") {
      playDelete(e, tuning, speedFactor(e, e.ctx.currentTime), now)
      return
    }
    if (kind === "long") {
      playLanding(e, tuning, 1, now)
      return
    }
    if (kind === "chunk") {
      const motif = motifOf(inserted).slice(0, 14)
      const gap = Math.min(0.07, 0.6 / Math.max(motif.length, 1))
      motif.forEach((ch, i) => playChar(e, ch, tuning, 0.7, now + i * gap, false))
      return
    }
    const lvl = speedFactor(e, e.ctx.currentTime)
    playChar(e, inserted, tuning, lvl, now, true)
  } catch (_err) {}
}

function replay(text) {
  if (!soundOn()) return
  const e = ensureAudio()
  if (!e) return
  try {
    const motif = motifOf(text)
    if (!motif.length) return
    const total = Math.min(4.5, Math.max(0.8, motif.length * 0.11))
    const seq = motif.length > 48 ? motif.filter((ch) => {
      const k = classify(ch).kind
      return k !== "hard" && k !== "soft" && k !== "nasal" && k !== "liquid"
    }) : motif
    const g2 = Math.min(0.16, total / Math.max(seq.length, 1))
    const now = e.ctx.currentTime + 0.02
    seq.forEach((ch, i) => playChar(e, ch, tuningNow(), 0.55, now + i * g2, false))
  } catch (_err) {}
}

function paintTrace(trail, text) {
  const mark = buildMark(text, 320, 44)
  const dark = document.documentElement.dataset.theme === "dark" || document.documentElement.classList.contains("dark")
  const ink = "currentColor"
  const back = dark ? "#E0A458" : "#A8641E"
  const front = dark ? "#8FB8E8" : "#2F5F9E"
  const paths = mark.segs.map((s) => `<path d="${s.d}" fill="none" stroke="${ink}" stroke-opacity="0.75" stroke-width="1.4" stroke-linecap="round" vector-effect="non-scaling-stroke"></path>`).join("")
  const dots = mark.dots.map((d) => {
    const fill = d.kind === "front" ? front : d.kind === "back" ? back : ink
    const op = d.kind === "stop" ? "0.6" : "0.95"
    const r = d.kind === "stop" ? "2.2" : "2.6"
    return `<circle cx="${d.x.toFixed(1)}" cy="${d.y.toFixed(1)}" r="${r}" fill="${fill}" fill-opacity="${op}"></circle>`
  }).join("")
  const svg = trail.querySelector("svg")
  if (svg) svg.innerHTML = paths + dots
  trail.hidden = !String(text || "").trim()
}

function quietMotion() {
  return window.matchMedia("(prefers-reduced-motion: reduce)").matches || document.documentElement.dataset.appearance === "eink"
}

function posFromTextOffset(doc, offset) {
  let seen = 0
  let found = null
  doc.descendants((node, pos) => {
    if (found != null) return false
    if (!node.isText) return true
    const len = node.text.length
    if (offset <= seen + len) {
      found = pos + (offset - seen)
      return false
    }
    seen += len
    return true
  })
  return found
}

const inkKey = {key: null}

function ensureInkPlugin(hook) {
  if (hook.__inkPlugin) return hook.__inkPlugin
  const {Plugin, PluginKey} = requirePm()
  const key = new PluginKey("notingenInk")
  const plugin = new Plugin({
    key,
    state: {
      init: () => DecorationSet.empty,
      apply(tr, set) {
        set = set.map(tr.mapping, tr.doc)
        const add = tr.getMeta(key)
        if (add && add.remove) {
          const keep = set.find().filter((d) => d.spec.id !== add.remove)
          return DecorationSet.create(tr.doc, keep)
        }
        if (add && add.decorations) set = set.add(tr.doc, add.decorations)
        return set
      },
    },
    props: {
      decorations(state) {
        return key.getState(state)
      },
    },
  })
  hook.editor.registerPlugin(plugin)
  hook.__inkPlugin = key
  return key
}

let pmMods = {Plugin, PluginKey, Decoration, DecorationSet}
function requirePm() {
  return pmMods
}

function markInk(hook, start, inserted, mode) {
  if (quietMotion() || !inserted || !hook.editor) return
  const key = hook.__inkPlugin
  if (!key || !pmMods) return
  const chars = Array.from(inserted)
  const decorations = []
  let offset = start
  const ids = []
  chars.forEach((ch) => {
    const from = posFromTextOffset(hook.editor.state.doc, offset)
    const to = posFromTextOffset(hook.editor.state.doc, offset + ch.length)
    offset += ch.length
    if (from == null || to == null || from >= to) return
    const c = classify(ch)
    let cls = mode === "chunk" ? "ng-chunk" : "ng-ink"
    if (c.kind === "vowel") cls += isFront(c.low) ? (mode === "chunk" ? " ng-vfront" : " ng-front") : (mode === "chunk" ? " ng-vback" : " ng-back")
    const id = "ink-" + Math.random().toString(36).slice(2)
    ids.push(id)
    decorations.push(pmMods.Decoration.inline(from, to, {class: cls, nodeName: "span"}, {id}))
  })
  if (!decorations.length) return
  hook.editor.view.dispatch(hook.editor.state.tr.setMeta(key, {decorations}).setMeta("notingen-silent", true).setMeta("addToHistory", false))
  const life = mode === "chunk" ? 560 : 980
  window.setTimeout(() => {
    if (!hook.editor || hook.editor.isDestroyed) return
    ids.forEach((id) => {
      hook.editor.view.dispatch(hook.editor.state.tr.setMeta(key, {remove: id}).setMeta("notingen-silent", true).setMeta("addToHistory", false))
    })
  }, life)
}

export function attachTypingFeel(hook) {

  if (hook.__typingFeel) return
  hook.__typingFeel = true
  ensureInkPlugin(hook)
  const chrome = hook.wrap?.querySelector(".note-editor-chrome")
  if (chrome && getComputedStyle(chrome).position === "static") chrome.style.position = "relative"

  const group = document.createElement("div")
  group.id = "typing-feel-controls"
  group.className = "typing-feel-controls"
  const soundBtn = document.createElement("button")
  soundBtn.id = "typing-sound"
  soundBtn.type = "button"
  soundBtn.className = "toolbar-btn"
  const syncSound = () => {
    const on = soundOn()
    soundBtn.textContent = on ? "Ses açık" : "Ses kapalı"
    soundBtn.setAttribute("aria-pressed", on ? "true" : "false")
  }
  syncSound()
  soundBtn.addEventListener("click", () => {
    const next = soundOn() ? "0" : "1"
    localStorage.setItem("notingen-typing-sound", next)
    syncSound()
    group.querySelectorAll(".typing-tuning").forEach((el) => { el.hidden = next !== "1" })
    if (next === "1") ensureAudio()
  })
  group.appendChild(soundBtn)
  ;["sakin", "tok", "parlak"].forEach((name) => {
    const btn = document.createElement("button")
    btn.type = "button"
    btn.className = "toolbar-btn typing-tuning"
    btn.hidden = !soundOn()
    btn.dataset.tuning = name
    btn.textContent = name === "sakin" ? "Sakin" : name === "tok" ? "Tok" : "Parlak"
    btn.setAttribute("aria-pressed", tuningNow() === name ? "true" : "false")
    btn.addEventListener("click", () => {
      localStorage.setItem("notingen-typing-tuning", name)
      group.querySelectorAll(".typing-tuning").forEach((el) => {
        el.setAttribute("aria-pressed", el.dataset.tuning === name ? "true" : "false")
      })
      if (soundOn()) ensureAudio()
    })
    group.appendChild(btn)
  })
  chrome?.appendChild(group)

  const trail = document.createElement("button")
  trail.type = "button"
  trail.id = "writing-trace"
  trail.className = "writing-trace"
  trail.setAttribute("aria-label", "Yazının izini dinle")
  trail.innerHTML = `<span class="writing-trace-label">Yazının izi · dinlemek için dokun</span><svg viewBox="0 0 320 44" width="100%" height="44" preserveAspectRatio="none" aria-hidden="true"></svg>`
  const traceHost = chrome || hook.wrap
  traceHost?.appendChild(trail)
  trail.addEventListener("click", () => replay(hook.editor.getText()))

  let previous = hook.editor.getText()
  let composing = false
  let sounded = previous
  paintTrace(trail, previous)

  const unlock = () => {
    if (soundOn()) ensureAudio()
  }
  hook.el.addEventListener("pointerdown", unlock)
  soundBtn.addEventListener("pointerdown", () => ensureAudio())

  function applyChange(next, opts) {
    if (next === previous && !opts.force) return
    const d = diffText(previous, next)
    const insertedLen = cpLen(d.inserted)
    const removedLen = cpLen(d.removed)
    const before = previous
    previous = next
    paintTrace(trail, next)

    if (opts.silent) {
      sounded = next
      return
    }

    if (opts.composing) {
      // Android keeps the word in composition. Sound each newly added letter once.
      const grown = diffText(sounded, next)
      const added = Array.from(grown.inserted)
      const gone = cpLen(grown.removed)
      if (added.length && gone === 0) {
        added.forEach((ch) => {
          soundFor("char", ch)
          markInk(hook, grown.start, ch, "ink")
        })
        sounded = next
      } else if (added.length && gone > 0 && added.length === gone) {
        // Same-length replacement, such as s becoming ş. Do not sound again.
        sounded = next
      } else if (gone > 0 && added.length === 0) {
        soundFor("delete", "")
        sounded = next
      } else {
        sounded = next
      }
      return
    }

    if (opts.fromComposition) {
      const grown = diffText(sounded, next)
      const added = Array.from(grown.inserted)
      if (added.length && cpLen(grown.removed) === 0) {
        added.forEach((ch) => soundFor("char", ch))
        markInk(hook, grown.start, grown.inserted, added.length > 1 ? "chunk" : "ink")
      }
      sounded = next
      return
    }

    sounded = next
    if (insertedLen > 0) {
      const chunk = insertedLen > 1
      markInk(hook, d.start, d.inserted, chunk ? "chunk" : "ink")
      if (chunk) soundFor(insertedLen > 24 ? "long" : "chunk", d.inserted)
      else soundFor("char", d.inserted)
    } else if (removedLen > 0) {
      soundFor("delete", "")
    }
    void before
  }

  hook.el.addEventListener("compositionstart", () => {
    composing = true
    sounded = previous
  })
  hook.el.addEventListener("compositionupdate", () => {
    composing = true
    window.setTimeout(() => {
      if (!hook.editor) return
      applyChange(hook.editor.getText(), {composing: true})
    }, 0)
  })
  hook.el.addEventListener("compositionend", () => {
    window.setTimeout(() => {
      composing = false
      if (!hook.editor) return
      applyChange(hook.editor.getText(), {fromComposition: true})
    }, 0)
  })

  hook.editor.on("update", ({transaction}) => {
    if (!transaction.docChanged) return
    const next = hook.editor.getText()
    if (transaction.getMeta("notingen-silent") || transaction.getMeta("preventUpdate")) {
      applyChange(next, {silent: true})
      return
    }
    if (composing) {
      applyChange(next, {composing: true})
      return
    }
    applyChange(next, {})
  })
}

export function playPublishMotif() {
  if (!soundOn()) return
  const e = ensureAudio()
  if (!e) return
  const now = e.ctx.currentTime + 0.02
  ;["o", "i", "e"].forEach((ch, i) => playChar(e, ch, tuningNow(), 0.9, now + i * 0.19, false))
  playChar(e, ".", tuningNow(), 0.7, now + 0.62, false)
}
