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

function makeNoise(ctx) {
  const len = Math.floor(ctx.sampleRate * 0.5)
  const buf = ctx.createBuffer(1, len, ctx.sampleRate)
  const data = buf.getChannelData(0)
  let seed = 22222
  for (let i = 0; i < len; i++) {
    seed = (seed * 16807) % 2147483647
    data[i] = (seed / 2147483647) * 2 - 1
  }
  return buf
}

function env(gain, t, peak, attack, decay) {
  gain.gain.setValueAtTime(0.0001, t)
  gain.gain.exponentialRampToValueAtTime(Math.max(peak, 0.0002), t + attack)
  gain.gain.exponentialRampToValueAtTime(0.0001, t + attack + decay)
}

function tone(engine, dest, t, freq, peak, attack, decay, type, endFreq) {
  const osc = engine.ctx.createOscillator()
  osc.type = type
  osc.frequency.setValueAtTime(freq, t)
  if (endFreq) osc.frequency.exponentialRampToValueAtTime(endFreq, t + attack + decay)
  const gain = engine.ctx.createGain()
  env(gain, t, peak, attack, decay)
  osc.connect(gain).connect(dest)
  osc.start(t)
  osc.stop(t + attack + decay + 0.03)
}

function noiseBurst(engine, dest, t, peak, freq, q, decay) {
  const src = engine.ctx.createBufferSource()
  src.buffer = engine.noise
  const filter = engine.ctx.createBiquadFilter()
  filter.type = "bandpass"
  filter.frequency.value = freq
  filter.Q.value = q
  const gain = engine.ctx.createGain()
  env(gain, t, peak, 0.0015, decay)
  src.connect(filter).connect(gain).connect(dest)
  src.start(t, Math.random() * 0.3)
  src.stop(t + decay + 0.02)
}

function playChar(engine, ch, tuning) {
  const spec = TUNINGS[tuning] || TUNINGS.tok
  const c = classify(ch)
  const dest = engine.master
  const t = engine.ctx.currentTime
  if (c.kind === "vowel") {
    const freq = D3 * Math.pow(2, ((VOWEL_SEMI[c.low] || 0) + spec.shift) / 12)
    tone(engine, dest, t, freq, 0.16 * spec.gain * spec.body, 0.004, spec.decay, "sine")
  } else if (c.kind === "stop") {
    tone(engine, dest, t, D3 * 0.5, 0.14 * spec.gain, 0.006, 0.32, "sine")
  } else if (c.kind !== "space") {
    noiseBurst(engine, dest, t, 0.08 * spec.gain, spec.bright, 1.1, spec.knock)
  }
}

export function buildMark(text, w, h) {
  const chars = Array.from(text || "")
  if (!chars.length) return ""
  const step = (w - 12) / Math.max(chars.length - 1, 1)
  let d = ""
  chars.forEach((ch, i) => {
    const c = classify(ch)
    const x = 6 + i * step
    let y = h / 2
    if (c.kind === "vowel") y = h / 2 + (8.5 - (VOWEL_SEMI[c.low] || 0)) * (h / 26)
    const cmd = i === 0 ? "M" : "L"
    d += `${cmd}${x.toFixed(1)} ${y.toFixed(1)} `
  })
  return d.trim()
}

export function attachTypingFeel(hook) {
  const quiet =
    window.matchMedia("(prefers-reduced-motion: reduce)").matches ||
    document.documentElement.dataset.appearance === "eink"
  const soundOn = localStorage.getItem("notingen-typing-sound") === "1"
  const tuning = localStorage.getItem("notingen-typing-tuning") || "tok"
  let engine = null
  let previous = hook.editor.getText()
  let composing = false

  const button = document.createElement("button")
  button.id = "typing-sound"
  button.type = "button"
  button.className = "toolbar-btn"
  button.textContent = soundOn ? "Yazma sesi açık" : "Yazma sesi"
  button.addEventListener("click", () => {
    const next = localStorage.getItem("notingen-typing-sound") === "1" ? "0" : "1"
    localStorage.setItem("notingen-typing-sound", next)
    button.textContent = next === "1" ? "Yazma sesi açık" : "Yazma sesi"
  })
  hook.wrap?.querySelector(".note-editor-chrome")?.appendChild(button)

  const trail = document.createElement("div")
  trail.id = "writing-trace"
  trail.className = "writing-trace"
  trail.innerHTML = `<svg viewBox="0 0 320 44" width="160" height="22" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="1.5" d="${buildMark(previous, 320, 44)}"></path></svg><span>Yazının izi</span>`
  hook.wrap?.appendChild(trail)

  hook.el.addEventListener("compositionstart", () => {
    composing = true
  })
  hook.el.addEventListener("compositionend", () => {
    composing = false
    onDoc(hook.editor.getText(), true)
  })

  hook.editor.on("update", ({transaction}) => {
    if (composing) return
    if (!transaction.docChanged) return
    if (transaction.getMeta("notingen-silent")) return
    onDoc(hook.editor.getText(), false)
  })

  function onDoc(next, chunk) {
    const started = performance.now()
    const inserted = next.startsWith(previous) ? next.slice(previous.length) : ""
    previous = next
    if (!inserted || inserted.length > 24) return
    if (!quiet) {
      hook.el.classList.add("ink-fresh")
      window.setTimeout(() => hook.el.classList.remove("ink-fresh"), 280)
    }
    if (localStorage.getItem("notingen-typing-sound") === "1") {
      engine = engine || startEngine()
      if (engine) {
        const piece = chunk ? inserted[inserted.length - 1] : inserted[inserted.length - 1]
        if (piece) playChar(engine, piece, tuning)
      }
    }
    const path = trail.querySelector("path")
    if (path) path.setAttribute("d", buildMark(next, 320, 44))
    if (performance.now() - started > 4) {
      hook.el.classList.remove("ink-fresh")
    }
  }
}

function startEngine() {
  const Ctx = window.AudioContext || window.webkitAudioContext
  if (!Ctx) return null
  const ctx = new Ctx()
  const master = ctx.createGain()
  master.gain.value = 0.7
  master.connect(ctx.destination)
  return {ctx, master, noise: makeNoise(ctx)}
}

export function playPublishMotif() {
  if (localStorage.getItem("notingen-typing-sound") !== "1") return
  const engine = startEngine()
  if (!engine) return
  ;["o", "i", "e"].forEach((ch, i) => {
    window.setTimeout(() => playChar(engine, ch, "tok"), i * 90)
  })
}
