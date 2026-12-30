/**
 * Optional laptop Markdown copies for hub notes.
 * The user picks a folder once; later saves write the same DOX tree there.
 */
const DB_NAME = "notingen-md-mirror"
const STORE = "handles"

function openDb() {
  return new Promise((resolve, reject) => {
    const req = indexedDB.open(DB_NAME, 1)
    req.onupgradeneeded = () => req.result.createObjectStore(STORE)
    req.onsuccess = () => resolve(req.result)
    req.onerror = () => reject(req.error)
  })
}

async function saveHandle(handle) {
  const db = await openDb()
  await new Promise((resolve, reject) => {
    const tx = db.transaction(STORE, "readwrite")
    tx.objectStore(STORE).put(handle, "laptop")
    tx.oncomplete = () => resolve()
    tx.onerror = () => reject(tx.error)
  })
}

async function loadHandle() {
  const db = await openDb()
  return new Promise((resolve, reject) => {
    const tx = db.transaction(STORE, "readonly")
    const req = tx.objectStore(STORE).get("laptop")
    req.onsuccess = () => resolve(req.result || null)
    req.onerror = () => reject(req.error)
  })
}

async function ensureDir(root, parts) {
  let dir = root
  for (const part of parts) {
    dir = await dir.getDirectoryHandle(part, {create: true})
  }
  return dir
}

async function writeTree(root, files) {
  for (const file of files || []) {
    const parts = String(file.path || "").split("/").filter(Boolean)
    const name = parts.pop()
    if (!name) continue
    const dir = await ensureDir(root, parts)
    const handle = await dir.getFileHandle(name, {create: true})
    const writable = await handle.createWritable()
    await writable.write(file.body || "")
    await writable.close()
  }
}

const MdMirror = {
  mounted() {
    this.handleEvent("md-mirror:write", async (payload) => {
      if (!payload || payload.enabled === false) return
      try {
        const root = await loadHandle()
        if (!root) {
          this.pushEvent("md_mirror_laptop", {ok: false, reason: "folder"})
          return
        }
        if (root.queryPermission) {
          const perm = await root.queryPermission({mode: "readwrite"})
          if (perm !== "granted") {
            const next = await root.requestPermission({mode: "readwrite"})
            if (next !== "granted") {
              this.pushEvent("md_mirror_laptop", {ok: false, reason: "permission"})
              return
            }
          }
        }
        await writeTree(root, payload.files)
        this.pushEvent("md_mirror_laptop", {ok: true})
      } catch (err) {
        this.pushEvent("md_mirror_laptop", {ok: false, reason: String(err)})
      }
    })

    this._onPick = async (e) => {
      const btn = e.target.closest("[data-md-pick-folder]")
      if (!btn) return
      e.preventDefault()
      if (!("showDirectoryPicker" in window)) {
        this.pushEvent("md_mirror_laptop", {ok: false, reason: "unsupported"})
        return
      }
      try {
        const handle = await window.showDirectoryPicker({mode: "readwrite"})
        await saveHandle(handle)
        this.pushEvent("md_mirror_laptop", {ok: true, picked: true})
      } catch (err) {
        if (err?.name !== "AbortError") {
          this.pushEvent("md_mirror_laptop", {ok: false, reason: String(err)})
        }
      }
    }

    document.addEventListener("click", this._onPick)
  },

  destroyed() {
    document.removeEventListener("click", this._onPick)
  },
}

export default MdMirror
