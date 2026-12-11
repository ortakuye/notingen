/**
 * Device-only vault: AES-GCM ciphertext in IndexedDB. Server never sees plaintext.
 * Key is derived from a local passphrase with PBKDF2; the passphrase never leaves the device.
 */
const DB_NAME = "notingen-device-vault"
const DB_VERSION = 1
const STORE = "items"
const META = "meta"

function openDb() {
  return new Promise((resolve, reject) => {
    const req = indexedDB.open(DB_NAME, DB_VERSION)
    req.onupgradeneeded = () => {
      const db = req.result
      if (!db.objectStoreNames.contains(STORE)) {
        const store = db.createObjectStore(STORE, {keyPath: "id"})
        store.createIndex("kind", "kind", {unique: false})
        store.createIndex("updated_at", "updated_at", {unique: false})
      }
      if (!db.objectStoreNames.contains(META)) {
        db.createObjectStore(META, {keyPath: "key"})
      }
    }
    req.onsuccess = () => resolve(req.result)
    req.onerror = () => reject(req.error)
  })
}

async function idbGet(storeName, key) {
  const db = await openDb()
  return new Promise((resolve, reject) => {
    const tx = db.transaction(storeName, "readonly")
    const req = tx.objectStore(storeName).get(key)
    req.onsuccess = () => resolve(req.result || null)
    req.onerror = () => reject(req.error)
  })
}

async function idbPut(storeName, value) {
  const db = await openDb()
  return new Promise((resolve, reject) => {
    const tx = db.transaction(storeName, "readwrite")
    tx.objectStore(storeName).put(value)
    tx.oncomplete = () => resolve(value)
    tx.onerror = () => reject(tx.error)
  })
}

async function idbDelete(storeName, key) {
  const db = await openDb()
  return new Promise((resolve, reject) => {
    const tx = db.transaction(storeName, "readwrite")
    tx.objectStore(storeName).delete(key)
    tx.oncomplete = () => resolve()
    tx.onerror = () => reject(tx.error)
  })
}

async function idbAll(storeName, kind) {
  const db = await openDb()
  return new Promise((resolve, reject) => {
    const tx = db.transaction(storeName, "readonly")
    const store = tx.objectStore(storeName)
    const req = kind ? store.index("kind").getAll(kind) : store.getAll()
    req.onsuccess = () => resolve(req.result || [])
    req.onerror = () => reject(req.error)
  })
}

function bytesToB64(buf) {
  const bytes = new Uint8Array(buf)
  let s = ""
  bytes.forEach((b) => (s += String.fromCharCode(b)))
  return btoa(s)
}

function b64ToBytes(b64) {
  const s = atob(b64)
  const out = new Uint8Array(s.length)
  for (let i = 0; i < s.length; i++) out[i] = s.charCodeAt(i)
  return out
}

async function getOrCreateSalt() {
  const existing = await idbGet(META, "salt")
  if (existing?.value) return b64ToBytes(existing.value)
  const salt = crypto.getRandomValues(new Uint8Array(16))
  await idbPut(META, {key: "salt", value: bytesToB64(salt)})
  return salt
}

async function deriveKey(passphrase) {
  const enc = new TextEncoder()
  const baseKey = await crypto.subtle.importKey("raw", enc.encode(passphrase), "PBKDF2", false, [
    "deriveKey",
  ])
  const salt = await getOrCreateSalt()
  return crypto.subtle.deriveKey(
    {name: "PBKDF2", salt, iterations: 250000, hash: "SHA-256"},
    baseKey,
    {name: "AES-GCM", length: 256},
    false,
    ["encrypt", "decrypt"],
  )
}

async function encryptJson(key, data) {
  const iv = crypto.getRandomValues(new Uint8Array(12))
  const plain = new TextEncoder().encode(JSON.stringify(data))
  const cipher = await crypto.subtle.encrypt({name: "AES-GCM", iv}, key, plain)
  return {iv: bytesToB64(iv), ciphertext: bytesToB64(cipher)}
}

async function decryptJson(key, record) {
  const iv = b64ToBytes(record.iv)
  const cipher = b64ToBytes(record.ciphertext)
  const plain = await crypto.subtle.decrypt({name: "AES-GCM", iv}, key, cipher)
  return JSON.parse(new TextDecoder().decode(plain))
}

function uid() {
  return crypto.randomUUID ? crypto.randomUUID() : `local-${Date.now()}-${Math.random()}`
}

const DeviceVault = {
  mounted() {
    this.key = null
    this.kind = this.el.dataset.kind || "note"
    this.handleEvent("device-vault:lock", () => this.lock())
    this.el.addEventListener("click", (e) => this.onClick(e))
    const form = this.el.querySelector("[data-vault-unlock]")
    if (form) {
      form.addEventListener("submit", (e) => {
        e.preventDefault()
        const pass = form.querySelector("input[name=passphrase]")?.value || ""
        this.unlock(pass)
      })
    }
    this.refreshList([])
  },

  async unlock(passphrase) {
    try {
      this.key = await deriveKey(passphrase)
      // Prove the key works against a marker, or create one.
      const marker = await idbGet(META, "marker")
      if (marker) {
        await decryptJson(this.key, marker)
      } else {
        const sealed = await encryptJson(this.key, {ok: true})
        await idbPut(META, {key: "marker", ...sealed})
      }
      this.el.dataset.unlocked = "true"
      this.el.querySelector("[data-vault-locked]")?.setAttribute("hidden", "hidden")
      this.el.querySelector("[data-vault-open]")?.removeAttribute("hidden")
      await this.reload()
      this.pushEvent("device_vault_status", {unlocked: true, kind: this.kind})
    } catch (err) {
      this.key = null
      this.pushEvent("device_vault_status", {unlocked: false, error: "passphrase"})
    }
  },

  lock() {
    this.key = null
    this.el.dataset.unlocked = "false"
    this.el.querySelector("[data-vault-locked]")?.removeAttribute("hidden")
    this.el.querySelector("[data-vault-open]")?.setAttribute("hidden", "hidden")
    this.refreshList([])
  },

  async reload() {
    if (!this.key) return
    const rows = await idbAll(STORE, this.kind)
    const items = []
    for (const row of rows) {
      try {
        const data = await decryptJson(this.key, row)
        items.push({
          id: row.id,
          title: data.title || "Cihaz notu",
          preview: (data.body || "").slice(0, 120),
          updated_at: row.updated_at,
        })
      } catch (_) {
        // skip undecryptable
      }
    }
    items.sort((a, b) => (b.updated_at || "").localeCompare(a.updated_at || ""))
    this.refreshList(items)
    // Never send plaintext bodies to the server — only counts/ids for UI badges.
    this.pushEvent("device_vault_index", {
      kind: this.kind,
      count: items.length,
      ids: items.map((i) => i.id),
    })
  },

  refreshList(items) {
    const list = this.el.querySelector("[data-vault-list]")
    if (!list) return
    if (!items.length) {
      list.innerHTML = `<p class="text-sm opacity-60" id="device-vault-empty">Bu cihazda kayıt yok.</p>`
      return
    }
    list.innerHTML = items
      .map(
        (item) => `<article class="rounded-xl border border-base-300 bg-base-100 p-4" data-local-id="${item.id}">
          <div class="flex items-start justify-between gap-2">
            <button type="button" class="text-left min-w-0 flex-1" data-open-local="${item.id}">
              <p class="font-semibold"><span aria-hidden="true">🔒</span> ${escapeHtml(item.title)}</p>
              <p class="mt-1 text-xs opacity-60">Sadece bu cihazda</p>
              <p class="mt-1 line-clamp-2 text-sm opacity-70">${escapeHtml(item.preview)}</p>
            </button>
            <button type="button" class="btn btn-ghost btn-xs text-error" data-delete-local="${item.id}">Sil</button>
          </div>
        </article>`,
      )
      .join("")
  },

  async onClick(e) {
    const add = e.target.closest("[data-vault-add]")
    if (add) {
      e.preventDefault()
      await this.saveNew()
      return
    }
    const open = e.target.closest("[data-open-local]")
    if (open) {
      e.preventDefault()
      await this.openLocal(open.dataset.openLocal)
      return
    }
    const del = e.target.closest("[data-delete-local]")
    if (del) {
      e.preventDefault()
      await idbDelete(STORE, del.dataset.deleteLocal)
      await this.reload()
      return
    }
    const exp = e.target.closest("[data-vault-export]")
    if (exp) {
      e.preventDefault()
      await this.exportBackup()
    }
  },

  async saveNew() {
    if (!this.key) return
    const titleInput = this.el.querySelector("[name=local_title]")
    const bodyInput = this.el.querySelector("[name=local_body]")
    const title = titleInput?.value?.trim() || "Cihaz notu"
    const body = bodyInput?.value || ""
    // Critical: do not pushEvent plaintext. Only store locally.
    const sealed = await encryptJson(this.key, {title, body})
    const id = uid()
    await idbPut(STORE, {
      id,
      kind: this.kind,
      updated_at: new Date().toISOString(),
      iv: sealed.iv,
      ciphertext: sealed.ciphertext,
    })
    if (titleInput) titleInput.value = ""
    if (bodyInput) bodyInput.value = ""
    await this.reload()
  },

  async openLocal(id) {
    if (!this.key) return
    const row = await idbGet(STORE, id)
    if (!row) return
    const data = await decryptJson(this.key, row)
    const titleEl = this.el.querySelector("[data-local-title]")
    const bodyEl = this.el.querySelector("[data-local-body]")
    if (titleEl) titleEl.textContent = data.title || ""
    if (bodyEl) bodyEl.textContent = data.body || ""
    this.el.querySelector("[data-local-reader]")?.removeAttribute("hidden")
  },

  async exportBackup() {
    if (!this.key) return
    const rows = await idbAll(STORE, this.kind)
    const salt = await idbGet(META, "salt")
    const payload = {
      format: "notingen-device-vault-v1",
      kind: this.kind,
      salt: salt?.value,
      exported_at: new Date().toISOString(),
      warning: "Bu dosya yalnızca sizin cihaz parolanızla açılır. Sunucuda kopyası yoktur.",
      items: rows.map((r) => ({
        id: r.id,
        kind: r.kind,
        updated_at: r.updated_at,
        iv: r.iv,
        ciphertext: r.ciphertext,
      })),
    }
    // Export stays client-side; download via browser only.
    const blob = new Blob([JSON.stringify(payload, null, 2)], {type: "application/json"})
    const url = URL.createObjectURL(blob)
    const a = document.createElement("a")
    a.href = url
    a.download = `notingen-device-only-${this.kind}.json`
    a.click()
    URL.revokeObjectURL(url)
  },
}

function escapeHtml(text) {
  return String(text || "")
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
}

export default DeviceVault
