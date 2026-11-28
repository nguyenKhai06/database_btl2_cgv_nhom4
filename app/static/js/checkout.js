(() => {
  const promotion = document.getElementById('promotion-form');
  if (promotion) {
    promotion.querySelector('[data-promotion-submit]').hidden = true;
    promotion.querySelector('[data-auto-promotion-note]').hidden = false;
    let updating = false;
    promotion.addEventListener('change', event => {
      if (event.target.name === 'khuyen_mai' && !updating) promotion.requestSubmit();
    });
    promotion.addEventListener('submit', event => {
      if (updating) { event.preventDefault(); return; }
      updating = true;
      promotion.setAttribute('aria-busy', 'true');
      // inert chặn bấm lặp nhưng vẫn gửi radio đã chọn và CSRF trong POST.
      promotion.inert = true;
      promotion.querySelector('[data-promotion-status]').hidden = false;
      const pay = document.querySelector('#pay-form button[type="submit"]');
      if (pay) pay.disabled = true;
    });
    window.addEventListener('pageshow', event => {
      if (event.persisted && updating) window.location.reload();
    });
  }
  const form = document.getElementById('combo-form');
  if (!form) return;
  const inputs = [...form.querySelectorAll('input[data-price]')];
  const money = n => new Intl.NumberFormat('vi-VN').format(n) + ' đ';
  const update = () => {
    const combo = inputs.reduce((sum, input) => sum + (Number(input.value) || 0) * Number(input.dataset.price), 0);
    const before = Number(form.dataset.ticketTotal) + combo;
    const value = Number(form.dataset.discountValue);
    const discount = form.dataset.discountType === 'PHAN_TRAM' ? Math.floor(before * value / 100) : form.dataset.discountType === 'TIEN_CO_DINH' ? Math.min(value, before) : 0;
    for (const [key, n] of Object.entries({combo, before, discount, payment: before - discount})) {
      form.querySelector(`[data-total-${key}]`).textContent = (key === 'discount' ? '−' : '') + money(n);
    }
    for (const box of form.querySelectorAll('[data-quantity-control]')) {
      const input = box.querySelector('input');
      box.querySelector('[data-delta="-1"]').disabled = Number(input.value) <= 0;
      box.querySelector('[data-delta="1"]').disabled = Number(input.value) >= Number(input.max);
    }
  };
  form.addEventListener('click', event => {
    const button = event.target.closest('[data-delta]');
    if (!button) return;
    const input = button.parentElement.querySelector('input');
    const n = Number(input.value) || 0;
    input.value = Math.max(0, Math.min(Number(input.max), n + Number(button.dataset.delta)));
    update();
  });
  form.addEventListener('input', update);
  document.getElementById('skip-combos').addEventListener('click', () => { inputs.forEach(input => { input.value = '0'; }); update(); });
  update();
})();
