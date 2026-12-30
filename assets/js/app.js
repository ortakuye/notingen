import "./pwa"
// If you want to use Phoenix channels, run `mix help phx.gen.channel`
// to get started and then uncomment the line below.
// import "./user_socket.js"

// You can include dependencies in two ways.
//
// The simplest option is to put them in assets/vendor and
// import them using relative paths:
//
//     import "../vendor/some-package.js"
//
// Alternatively, you can `npm install some-package --prefix assets` and import
// them using a path starting with the package name:
//
//     import "some-package"
//
// If you have dependencies that try to import CSS, esbuild will generate a separate `app.css` file.
// To load it, simply add a second `<link>` to your `root.html.heex` file.

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html"
// Establish Phoenix Socket and LiveView configuration.
import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"
import {hooks as colocatedHooks} from "phoenix-colocated/e_any_panel"
import topbar from "../vendor/topbar"
import NoteMeta from "./hooks/note_meta"
import LocalMarkdown from "./hooks/local_markdown"
import MdMirror from "./hooks/md_mirror"
import DeviceVault from "./hooks/device_vault"
import ChatThread from "./hooks/chat_thread"
import QuickSwitcher from "./hooks/quick_switcher"
import PasteCapture from "./hooks/paste_capture"
import LongPress from "./hooks/long_press"
import SignaturePad from "./hooks/signature_pad"
import YtThumb from "./hooks/yt_thumb"

function lazyHook(loader) {
  return {
    mounted() {
      this._hookReady = loader().then((mod) => {
        const real = mod.default
        for (const key of Object.keys(real)) {
          if (key !== "mounted") this[key] = real[key]
        }
        real.mounted.call(this)
      })
    },
  }
}

const NoteEditor = lazyHook(() => import("./hooks/note_editor"))

function prefetchEditor() {
  import("./hooks/note_editor")
}

if (document.getElementById("notes-home")) {
  if ("requestIdleCallback" in window) requestIdleCallback(() => prefetchEditor())
  else prefetchEditor()
  document.addEventListener(
    "pointerdown",
    (event) => {
      if (event.target.closest("[id^=open-note-], #mobile-fab, #desktop-new-note")) prefetchEditor()
    },
    {capture: true}
  )
}

const csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")

// Clipboard: copy hook — phx-hook="CopyButton" + data-copy attr
const CopyButton = {
  mounted() {
    this.el.addEventListener("click", async (e) => {
      e.preventDefault()
      const text = this.el.dataset.copy || ""
      try {
        await navigator.clipboard.writeText(text)
        const prev = this.el.getAttribute("aria-label")
        const prevText = this.el.textContent
        const copied = this.el.dataset.copiedLabel || "Kopyalandı"
        this.el.setAttribute("aria-label", copied)
        this.el.textContent = copied
        this.el.classList.add("text-success")
        window.clearTimeout(this._copiedTimer)
        this._copiedTimer = window.setTimeout(() => {
          if (prev) this.el.setAttribute("aria-label", prev)
          else this.el.removeAttribute("aria-label")
          this.el.textContent = prevText
          this.el.classList.remove("text-success")
        }, 1200)
      } catch (_err) {
        /* clipboard may be unavailable without secure context */
      }
    })
  },
  destroyed() {
    window.clearTimeout(this._copiedTimer)
  },
}

const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: {_csrf_token: csrfToken},
  hooks: {
    ...colocatedHooks,
    CopyButton,
    NoteEditor,
    NoteMeta,
    LocalMarkdown,
    MdMirror,
    DeviceVault,
    ChatThread,
    QuickSwitcher,
    PasteCapture,
    LongPress,
    SignaturePad,
    YtThumb,
  },
})

// Show progress bar on live navigation and form submits
topbar.config({barColors: {0: "#29d"}, shadowColor: "rgba(0, 0, 0, .3)"})
window.addEventListener("phx:page-loading-start", _info => topbar.show(300))
window.addEventListener("phx:page-loading-stop", _info => topbar.hide())

window.addEventListener("phx:akis-clear", (e) => {
  const id = e.detail?.id
  const el = id && document.getElementById(id)
  if (el) el.value = ""
})

window.addEventListener("phx:akis-scroll", (e) => {
  const id = e.detail?.id
  const el = id && document.getElementById(id)
  if (el) el.scrollIntoView({block: "center", behavior: "smooth"})
})

// Server-pushed clipboard copy (e.g. passwords without rendering the secret)
window.addEventListener("phx:clipboard_copy", async (e) => {
  const text = e.detail?.text
  if (typeof text !== "string") return
  try {
    await navigator.clipboard.writeText(text)
  } catch (_err) {
    /* clipboard may be unavailable without secure context */
  }
})

// connect if there are any LiveViews on the page
liveSocket.connect()

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket

// The lines below enable quality of life phoenix_live_reload
// development features:
//
//     1. stream server logs to the browser console
//     2. click on elements to jump to their definitions in your code editor
//
if (process.env.NODE_ENV === "development") {
  window.addEventListener("phx:live_reload:attached", ({detail: reloader}) => {
    // Enable server log streaming to client.
    // Disable with reloader.disableServerLogs()
    reloader.enableServerLogs()

    // Open configured PLUG_EDITOR at file:line of the clicked element's HEEx component
    //
    //   * click with "c" key pressed to open at caller location
    //   * click with "d" key pressed to open at function component definition location
    let keyDown
    window.addEventListener("keydown", e => keyDown = e.key)
    window.addEventListener("keyup", e => keyDown = null)
    window.addEventListener("click", e => {
      if(keyDown === "c"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtCaller(e.target)
      } else if(keyDown === "d"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtDef(e.target)
      }
    }, true)

    window.liveReloader = reloader
  })
}


window.addEventListener("phx:hub-download", ({detail}) => {
  const url = URL.createObjectURL(new Blob([detail.body], {type: detail.type || "text/markdown;charset=utf-8"}));
  const anchor = document.createElement("a");
  anchor.href = url;
  anchor.download = detail.name;
  anchor.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
});
