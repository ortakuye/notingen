(() => {
  document.querySelectorAll("[data-embed-src]").forEach((button) => {
    button.addEventListener("click", () => {
      const src = button.getAttribute("data-embed-src");
      if (!src || !/^https:\/\/(www\.youtube-nocookie\.com|player\.vimeo\.com)\//.test(src)) return;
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
