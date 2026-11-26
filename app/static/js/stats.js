/* Màn 3.3 – Trang Tìm ghế: nút tăng/giảm số ghế (1–10) và đổi suất chiếu xem sơ đồ */
(() => {
  const countInput = document.getElementById("seat-count");
  const stepperWrap = document.getElementById("seat-stepper-wrap");
  if (countInput && stepperWrap) {
    const minusBtn = stepperWrap.querySelector('[data-step="-1"]');
    const plusBtn = stepperWrap.querySelector('[data-step="1"]');

    const clampStep = (delta) => {
      const cur = parseInt(countInput.value, 10);
      const base = Number.isNaN(cur) ? 2 : cur;
      const next = Math.max(1, Math.min(10, base + delta));
      countInput.value = String(next);
      countInput.dispatchEvent(new Event("input", { bubbles: true }));
    };

    if (minusBtn) minusBtn.addEventListener("click", () => clampStep(-1));
    if (plusBtn) plusBtn.addEventListener("click", () => clampStep(1));
  }

  const suatSelect = document.getElementById("seat-suat");
  if (suatSelect && suatSelect.dataset.reloadBase) {
    suatSelect.addEventListener("change", () => {
      if (!suatSelect.value) return;
      const url = new URL(suatSelect.dataset.reloadBase, window.location.origin);
      url.searchParams.set("trang", "tim-ghe");
      url.searchParams.set("suat", suatSelect.value);
      if (countInput && countInput.value.trim()) {
        url.searchParams.set("so_ghe", countInput.value.trim());
      }
      window.location.href = url.toString();
    });
  }
})();
