/* Đặt vé: chọn ghế, chọn loại vé từng ghế, tạm tính; gợi ý ghế liền nhau (fn_GoiYGheLienTiep);
   đếm ngược thời gian giữ chỗ ở trang thanh toán. Số tiền thật do trigger trong CSDL tính. */
(() => {
  const formatVnd = (n) => `${Number(n || 0).toLocaleString("vi-VN")} đ`;
  const SEAT_LABEL = { THUONG: "Thường", VIP: "VIP", SWEETBOX: "Sweetbox" };

  const form = document.getElementById("booking-form");
  if (form) {
    const prices = JSON.parse(form.dataset.prices || "{}");
    const types = JSON.parse(form.dataset.types || "{}");
    const maxSeats = Number(form.dataset.max || "10");
    const hidden = document.getElementById("booking-seats");
    const lines = document.getElementById("booking-lines");
    const empty = document.getElementById("booking-empty");
    const totalEl = document.getElementById("booking-total");
    const submit = document.getElementById("booking-submit");
    const seatButtons = Array.from(form.querySelectorAll(".seat-pick"));
    const selected = new Map(); // mã ghế -> loại vé

    const priceOf = (seatType, ticketType) => (prices[seatType] || {})[ticketType];

    // Cập nhật tiền và nút gửi; không dựng lại danh sách nên ô đang focus giữ nguyên.
    const updateTotals = () => {
      let total = 0;
      for (const li of lines.children) {
        const code = li.dataset.seat;
        const seatType = li.dataset.seatType;
        const p = priceOf(seatType, selected.get(code));
        li.querySelector(".booking-line-price").textContent = p === undefined ? "Chưa có giá" : formatVnd(p);
        total += p || 0;
      }
      const count = selected.size;
      totalEl.textContent = formatVnd(total);
      submit.disabled = count === 0;
      submit.textContent = count ? `Giữ ${count} ghế và thanh toán` : "Giữ ghế và thanh toán";
    };

    // Dựng lại danh sách ghế đã chọn: chỉ gọi khi thêm/bớt ghế.
    const render = () => {
      const codes = Array.from(selected.keys()).sort();
      hidden.value = codes.join(",");
      lines.replaceChildren();
      for (const code of codes) {
        const btn = form.querySelector(`.seat-pick[data-seat="${code}"]`);
        const seatType = btn.dataset.type;
        const li = document.createElement("li");
        li.className = "booking-line";
        li.dataset.seat = code;
        li.dataset.seatType = seatType;

        const name = document.createElement("span");
        name.className = "booking-line-seat";
        const strong = document.createElement("strong");
        strong.textContent = code;
        const kind = document.createElement("span");
        kind.textContent = ` ${SEAT_LABEL[seatType] || seatType}`;
        name.append(strong, kind);

        const select = document.createElement("select");
        select.name = `loai_${code}`;
        select.className = "form-select booking-line-type";
        select.setAttribute("aria-label", `Loại vé ghế ${code}`);
        for (const [value, label] of Object.entries(types)) {
          if (priceOf(seatType, value) === undefined) continue;
          select.add(new Option(label, value, false, value === selected.get(code)));
        }
        if (!select.value && select.options.length) select.value = select.options[0].value;
        selected.set(code, select.value);
        select.addEventListener("change", () => { selected.set(code, select.value); updateTotals(); });

        const price = document.createElement("span");
        price.className = "booking-line-price";

        li.append(name, select, price);
        lines.append(li);
      }
      empty.hidden = codes.length > 0;
      for (const b of seatButtons) {
        const on = selected.has(b.dataset.seat);
        b.classList.toggle("is-suggested", on);
        b.setAttribute("aria-pressed", on ? "true" : "false");
      }
      updateTotals();
    };

    const toggle = (btn) => {
      const code = btn.dataset.seat;
      if (selected.has(code)) {
        selected.delete(code);
      } else {
        if (selected.size >= maxSeats) {
          showMsg(`Mỗi đơn đặt tối đa ${maxSeats} ghế.`);
          return;
        }
        selected.set(code, "NGUOI_LON");
      }
      render();
    };

    for (const btn of seatButtons) {
      btn.addEventListener("click", () => toggle(btn));
    }

    const msg = document.getElementById("suggest-msg");
    const showMsg = (text) => { if (msg) msg.textContent = text; };

    // Giữ lại ghế đã chọn khi server trả lỗi (nếu ghế vẫn còn trống)
    for (const code of (form.dataset.chosen || "").split(",").filter(Boolean)) {
      const btn = form.querySelector(`.seat-pick[data-seat="${code}"]`);
      if (btn && !btn.disabled) selected.set(code, "NGUOI_LON");
    }

    const suggestBtn = document.getElementById("suggest-btn");
    const suggestCount = document.getElementById("suggest-count");
    if (suggestBtn && suggestCount) {
      suggestBtn.addEventListener("click", async () => {
        const n = parseInt(suggestCount.value, 10);
        if (!(n >= 1 && n <= maxSeats)) { showMsg(`Nhập số ghế từ 1 đến ${maxSeats}.`); return; }
        suggestBtn.disabled = true;
        showMsg("Đang tìm...");
        try {
          const url = new URL(form.dataset.suggestUrl, window.location.origin);
          url.searchParams.set("so_ghe", String(n));
          const res = await fetch(url, { headers: { Accept: "application/json" } });
          const data = await res.json();
          if (data.seats && data.seats.length) {
            selected.clear();
            for (const code of data.seats) {
              const btn = form.querySelector(`.seat-pick[data-seat="${code}"]`);
              if (btn && !btn.disabled) selected.set(code, "NGUOI_LON");
            }
            render();
          }
          showMsg(data.message || "");
        } catch (err) {
          showMsg("Không gợi ý được lúc này, hãy chọn ghế trên sơ đồ.");
        } finally {
          suggestBtn.disabled = false;
        }
      });
    }

    form.addEventListener("submit", (event) => {
      if (!selected.size) event.preventDefault();
      else submit.disabled = true;
    });

    render();
  }

  // Đếm ngược giữ chỗ (số giây do server tính theo dbo.fn_ThoiHanGiuCho()).
  const countdown = document.getElementById("pay-countdown");
  if (countdown) {
    let left = Number(countdown.dataset.seconds || "0");
    const tick = () => {
      const m = String(Math.floor(left / 60)).padStart(2, "0");
      const s = String(left % 60).padStart(2, "0");
      countdown.textContent = `${m}:${s}`;
      countdown.classList.toggle("is-urgent", left <= 60);
      if (left <= 0) { window.location.reload(); return; }
      left -= 1;
      window.setTimeout(tick, 1000);
    };
    tick();
  }
})();
