let installPrompt = null;
const standalone = () => window.matchMedia("(display-mode: standalone)").matches || navigator.standalone === true;
function updateInstallUI() {
  const panel = document.getElementById("pwa-install");
  const button = document.getElementById("pwa-install-button");
  if (panel) panel.hidden = standalone();
  if (button) button.hidden = !installPrompt || standalone();
}
window.addEventListener("beforeinstallprompt", event => {
  event.preventDefault();
  installPrompt = event;
  updateInstallUI();
});
window.addEventListener("appinstalled", () => {
  installPrompt = null;
  const panel = document.getElementById("pwa-install");
  if (panel) panel.hidden = true;
});
document.addEventListener("click", async event => {
  if (!event.target.closest("#pwa-install-button") || !installPrompt) return;
  const prompt = installPrompt;
  installPrompt = null;
  updateInstallUI();
  await prompt.prompt();
  await prompt.userChoice;
});
window.addEventListener("phx:page-loading-stop", updateInstallUI);
window.addEventListener("load", () => {
  updateInstallUI();
  if ("serviceWorker" in navigator) {
    navigator.serviceWorker.register("/sw.js", {scope:"/", updateViaCache:"none"})
      .catch(() => { /* Browser menu installation remains available where supported. */ });
  }
});
