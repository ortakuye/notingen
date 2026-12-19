(() => {
  if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;

  const brand = document.querySelector(".hero-brand") || document.querySelector(".brand");
  if (!brand) return;

  let ticking = false;
  window.addEventListener("pointermove", (event) => {
    if (ticking) return;
    ticking = true;
    requestAnimationFrame(() => {
      const x = (event.clientX / window.innerWidth - 0.5) * 8;
      const y = (event.clientY / window.innerHeight - 0.5) * 6;
      brand.style.transform = `translate3d(${x}px, ${y}px, 0)`;
      ticking = false;
    });
  });
})();
