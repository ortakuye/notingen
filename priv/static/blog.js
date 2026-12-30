(() => {
  const key = "notingen-blog-appearance";
  const root = document.documentElement;

  function apply(mode) {
    if (mode === "light" || mode === "dark" || mode === "eink") {
      root.setAttribute("data-appearance", mode);
    } else {
      root.removeAttribute("data-appearance");
    }
  }

  try {
    apply(localStorage.getItem(key));
  } catch (_err) {
    apply(null);
  }

  document.querySelectorAll("#blog-appearance [data-appearance]").forEach((button) => {
    button.addEventListener("click", () => {
      const mode = button.getAttribute("data-appearance");
      apply(mode);
      try {
        localStorage.setItem(key, mode);
      } catch (_err) {
        /* private mode */
      }
    });
  });

  const eink =
    root.getAttribute("data-appearance") === "eink" ||
    window.matchMedia("(update: slow), (update: none)").matches;

  const prev = document.getElementById("blog-page-prev");
  const next = document.getElementById("blog-page-next");
  if (eink && prev && next) {
    prev.hidden = false;
    next.hidden = false;
    prev.addEventListener("click", () => window.scrollBy(0, -window.innerHeight * 0.9));
    next.addEventListener("click", () => window.scrollBy(0, window.innerHeight * 0.9));
  }

  document.querySelectorAll("[data-embed-src]").forEach((button) => {
    button.addEventListener("click", () => {
      const src = button.getAttribute("data-embed-src");
      if (!src || !/^https:\/\/(www\.youtube-nocookie\.com|player\.vimeo\.com|www\.instagram\.com|www\.facebook\.com|www\.tiktok\.com|platform\.twitter\.com|www\.linkedin\.com|www\.threads\.com)\//.test(src)) return;
      const iframe = document.createElement("iframe");
      iframe.src = src;
      iframe.loading = "lazy";
      iframe.allowFullscreen = true;
      iframe.referrerPolicy = "strict-origin-when-cross-origin";
      iframe.title = "Video";
      button.replaceWith(iframe);
    });
  });
})();
