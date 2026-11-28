/* Bộ chọn ngày dd/mm/yyyy tự viết (không CDN), đồng bộ sang input hidden yyyy-mm-dd */
(() => {
  const MONTH_NAMES = [
    "Tháng 1", "Tháng 2", "Tháng 3", "Tháng 4", "Tháng 5", "Tháng 6",
    "Tháng 7", "Tháng 8", "Tháng 9", "Tháng 10", "Tháng 11", "Tháng 12",
  ];
  const WEEKDAYS = ["T2", "T3", "T4", "T5", "T6", "T7", "CN"];
  const MIN_YEAR = 1900;
  const MAX_YEAR = 2100;

  const pad2 = (n) => String(n).padStart(2, "0");

  const toISO = (year, month, day) => `${year}-${pad2(month)}-${pad2(day)}`;
  const toDMY = (year, month, day) => `${pad2(day)}/${pad2(month)}/${year}`;

  const parseDMY = (raw) => {
    const text = (raw || "").trim();
    const m = /^(\d{1,2})\/(\d{1,2})\/(\d{4})$/.exec(text);
    if (!m) return null;
    const day = Number(m[1]);
    const month = Number(m[2]);
    const year = Number(m[3]);
    if (month < 1 || month > 12 || year < MIN_YEAR || year > MAX_YEAR) return null;
    const maxDay = new Date(year, month, 0).getDate();
    if (day < 1 || day > maxDay) return null;
    return { year, month, day, iso: toISO(year, month, day), dmy: toDMY(year, month, day) };
  };

  const parseISO = (raw) => {
    const text = (raw || "").trim();
    const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(text);
    if (!m) return null;
    const year = Number(m[1]);
    const month = Number(m[2]);
    const day = Number(m[3]);
    const maxDay = new Date(year, month, 0).getDate();
    if (year < MIN_YEAR || year > MAX_YEAR || month < 1 || month > 12 || day < 1 || day > maxDay) return null;
    return { year, month, day, iso: text, dmy: toDMY(year, month, day) };
  };

  window.CGVDate = { parseDMY, parseISO, toISO, toDMY };

  // Đóng thông báo flash
  for (const closeBtn of document.querySelectorAll("[data-dismiss-banner]")) {
    closeBtn.addEventListener("click", () => {
      const banner = closeBtn.closest(".flash-banner");
      if (banner) banner.remove();
    });
  }

  const widgets = Array.from(document.querySelectorAll("[data-date-field]"));
  let openPopover = null;
  let openToggle = null;

  const closeActivePopover = () => {
    if (openPopover) openPopover.hidden = true;
    if (openToggle) openToggle.setAttribute("aria-expanded", "false");
    openPopover = null;
    openToggle = null;
  };

  for (const field of widgets) {
    const isoInput = field.querySelector("[data-date-iso]");
    const displayInput = field.querySelector("[data-date-display]");
    const toggleBtn = field.querySelector("[data-date-toggle]");
    const popover = field.querySelector("[data-date-popover]");
    const inlineErr = field.querySelector("[data-date-client-error]");
    if (!isoInput || !displayInput) continue;

    // Khởi tạo hiển thị từ giá trị ISO hiện có nếu ô hiển thị đang trống
    if (!displayInput.value.trim() && isoInput.value.trim()) {
      const initParsed = parseISO(isoInput.value);
      if (initParsed) displayInput.value = initParsed.dmy;
    }

    const setFieldInvalid = (message) => {
      displayInput.classList.add("is-invalid");
      displayInput.setAttribute("aria-invalid", "true");
      if (inlineErr) {
        inlineErr.textContent = message || "Ngày không hợp lệ (dd/mm/yyyy).";
        inlineErr.hidden = false;
      }
    };

    const clearFieldInvalid = () => {
      displayInput.classList.remove("is-invalid");
      displayInput.removeAttribute("aria-invalid");
      if (inlineErr) inlineErr.hidden = true;
    };

    const syncFromDisplay = (normalizeFormat) => {
      const raw = displayInput.value.trim();
      if (!raw) {
        isoInput.value = "";
        return false;
      }
      const parsed = parseDMY(raw);
      if (!parsed) {
        isoInput.value = raw;
        return false;
      }
      isoInput.value = parsed.iso;
      if (normalizeFormat) displayInput.value = parsed.dmy;
      clearFieldInvalid();
      return true;
    };

    displayInput.addEventListener("input", () => {
      const ok = syncFromDisplay(false);
      if (ok) {
        isoInput.dispatchEvent(new Event("input", { bubbles: true }));
        isoInput.dispatchEvent(new Event("change", { bubbles: true }));
      }
    });

    displayInput.addEventListener("blur", () => {
      const raw = displayInput.value.trim();
      if (!raw) {
        isoInput.value = "";
        return;
      }
      if (!syncFromDisplay(true)) {
        setFieldInvalid("Ngày phải hợp lệ theo định dạng dd/mm/yyyy.");
      } else {
        isoInput.dispatchEvent(new Event("change", { bubbles: true }));
      }
    });

    if (!toggleBtn || !popover) continue;

    const todayObj = new Date();
    let viewYear = todayObj.getFullYear();
    let viewMonth = todayObj.getMonth() + 1;
    let viewMode = "days";

    const renderCalendar = (focusSelector) => {
      const selected = parseISO(isoInput.value) || parseDMY(displayInput.value);
      const todayISO = toISO(todayObj.getFullYear(), todayObj.getMonth() + 1, todayObj.getDate());

      popover.innerHTML = "";
      const header = document.createElement("div");
      header.className = "cal-header";

      const prevBtn = document.createElement("button");
      prevBtn.type = "button";
      prevBtn.className = "cal-nav-btn";
      prevBtn.setAttribute("aria-label", viewMode === "months" ? "Năm trước" : "Tháng trước");
      prevBtn.dataset.calPrev = "";
      prevBtn.disabled = viewYear === MIN_YEAR && (viewMode === "months" || viewMonth === 1);
      prevBtn.textContent = "‹";
      prevBtn.addEventListener("click", () => {
        if (viewMode === "months") {
          viewYear -= 1;
        } else {
          viewMonth -= 1;
          if (viewMonth < 1) {
            viewMonth = 12;
            viewYear -= 1;
          }
        }
        renderCalendar("[data-cal-prev]");
      });

      let title;
      if (viewMode === "months") {
        title = document.createElement("label");
        title.className = "cal-year-label";
        title.textContent = "Năm";
        const yearSelect = document.createElement("select");
        yearSelect.className = "cal-year-select";
        yearSelect.setAttribute("aria-label", "Chọn năm");
        for (let year = MIN_YEAR; year <= MAX_YEAR; year += 1) {
          const option = document.createElement("option");
          option.value = String(year);
          option.textContent = String(year);
          option.selected = year === viewYear;
          yearSelect.appendChild(option);
        }
        yearSelect.addEventListener("change", () => {
          viewYear = Number(yearSelect.value);
          renderCalendar(".cal-year-select");
        });
        title.appendChild(yearSelect);
      } else {
        title = document.createElement("button");
        title.type = "button";
        title.className = "cal-title";
        title.textContent = `${MONTH_NAMES[viewMonth - 1]}, ${viewYear}`;
        title.setAttribute("aria-label", "Chọn tháng và năm");
        title.title = "Chọn tháng và năm";
        title.addEventListener("click", () => {
          viewMode = "months";
          renderCalendar(".cal-year-select");
        });
      }

      const nextBtn = document.createElement("button");
      nextBtn.type = "button";
      nextBtn.className = "cal-nav-btn";
      nextBtn.setAttribute("aria-label", viewMode === "months" ? "Năm sau" : "Tháng sau");
      nextBtn.dataset.calNext = "";
      nextBtn.disabled = viewYear === MAX_YEAR && (viewMode === "months" || viewMonth === 12);
      nextBtn.textContent = "›";
      nextBtn.addEventListener("click", () => {
        if (viewMode === "months") {
          viewYear += 1;
        } else {
          viewMonth += 1;
          if (viewMonth > 12) {
            viewMonth = 1;
            viewYear += 1;
          }
        }
        renderCalendar("[data-cal-next]");
      });

      header.append(prevBtn, title, nextBtn);
      if (viewMode === "months") {
        const monthsGrid = document.createElement("div");
        monthsGrid.className = "cal-months";
        MONTH_NAMES.forEach((name, index) => {
          const monthBtn = document.createElement("button");
          monthBtn.type = "button";
          monthBtn.className = "cal-month";
          monthBtn.dataset.calMonth = String(index + 1);
          monthBtn.textContent = name;
          const isSelected = selected?.year === viewYear && selected.month === index + 1;
          monthBtn.classList.toggle("is-selected", isSelected);
          monthBtn.setAttribute("aria-pressed", String(isSelected));
          monthBtn.addEventListener("click", () => {
            viewMonth = index + 1;
            viewMode = "days";
            renderCalendar(".cal-title");
          });
          monthsGrid.appendChild(monthBtn);
        });
        popover.append(header, monthsGrid);
        if (focusSelector) popover.querySelector(focusSelector)?.focus({ preventScroll: true });
        return;
      }

      const wkRow = document.createElement("div");
      wkRow.className = "cal-weekdays";
      for (const wd of WEEKDAYS) {
        const sp = document.createElement("span");
        sp.textContent = wd;
        wkRow.appendChild(sp);
      }

      const daysGrid = document.createElement("div");
      daysGrid.className = "cal-days";

      // Thứ Hai là cột đầu tiên: getDay() trả 0 cho Chủ Nhật -> đổi thành 6, Thứ Hai -> 0
      const firstJsDay = new Date(viewYear, viewMonth - 1, 1).getDay();
      const leading = (firstJsDay + 6) % 7;
      const daysInMonth = new Date(viewYear, viewMonth, 0).getDate();
      const prevMonthDays = new Date(viewYear, viewMonth - 1, 0).getDate();

      const pickDate = (y, m, d) => {
        displayInput.value = toDMY(y, m, d);
        isoInput.value = toISO(y, m, d);
        clearFieldInvalid();
        closeActivePopover();
        displayInput.dispatchEvent(new Event("input", { bubbles: true }));
        isoInput.dispatchEvent(new Event("input", { bubbles: true }));
        isoInput.dispatchEvent(new Event("change", { bubbles: true }));
        displayInput.focus();
      };

      for (let i = leading - 1; i >= 0; i -= 1) {
        const d = prevMonthDays - i;
        const pm = viewMonth === 1 ? 12 : viewMonth - 1;
        const py = viewMonth === 1 ? viewYear - 1 : viewYear;
        const btn = document.createElement("button");
        btn.type = "button";
        btn.className = "cal-day is-outside";
        btn.disabled = py < MIN_YEAR;
        btn.textContent = String(d);
        btn.addEventListener("click", () => pickDate(py, pm, d));
        daysGrid.appendChild(btn);
      }

      for (let d = 1; d <= daysInMonth; d += 1) {
        const cellISO = toISO(viewYear, viewMonth, d);
        const btn = document.createElement("button");
        btn.type = "button";
        btn.className = "cal-day";
        if (cellISO === todayISO) btn.classList.add("is-today");
        if (selected && selected.iso === cellISO) btn.classList.add("is-selected");
        btn.textContent = String(d);
        btn.setAttribute("aria-label", toDMY(viewYear, viewMonth, d));
        btn.addEventListener("click", () => pickDate(viewYear, viewMonth, d));
        daysGrid.appendChild(btn);
      }

      const footer = document.createElement("div");
      footer.className = "cal-footer";
      const todayBtn = document.createElement("button");
      todayBtn.type = "button";
      todayBtn.className = "cal-today-btn";
      todayBtn.textContent = "Hôm nay";
      todayBtn.addEventListener("click", () =>
        pickDate(todayObj.getFullYear(), todayObj.getMonth() + 1, todayObj.getDate())
      );
      footer.appendChild(todayBtn);

      popover.append(header, wkRow, daysGrid, footer);
      if (focusSelector) popover.querySelector(focusSelector)?.focus({ preventScroll: true });
    };

    toggleBtn.addEventListener("click", () => {
      if (toggleBtn.disabled || displayInput.readOnly || displayInput.disabled) return;
      const isOpening = popover.hidden;
      closeActivePopover();
      if (isOpening) {
        viewMode = "days";
        const cur = parseISO(isoInput.value) || parseDMY(displayInput.value);
        if (cur) {
          viewYear = cur.year;
          viewMonth = cur.month;
        }
        renderCalendar();
        popover.hidden = false;
        toggleBtn.setAttribute("aria-expanded", "true");
        openPopover = popover;
        openToggle = toggleBtn;
      }
    });
  }

  document.addEventListener("click", (event) => {
    if (!openPopover) return;
    const host = openPopover.closest("[data-date-field]");
    // Dùng đường đi ban đầu: nút vừa bấm có thể đã bị gỡ khi dựng lại lịch.
    if (host && !event.composedPath().includes(host)) {
      closeActivePopover();
    }
  });

  document.addEventListener("keydown", (event) => {
    if (event.key === "Escape" && openPopover) {
      const btn = openToggle;
      closeActivePopover();
      if (btn) btn.focus();
    }
  });

  // Kiểm tra ngày hợp lệ + Từ ngày <= Đến ngày cho mọi form có [data-date-field]
  for (const form of document.querySelectorAll("form")) {
    form.addEventListener("submit", (event) => {
      const fieldsInForm = Array.from(form.querySelectorAll("[data-date-field]"));
      if (!fieldsInForm.length) return;

      let hasInvalidDate = false;
      for (const df of fieldsInForm) {
        const disp = df.querySelector("[data-date-display]");
        const iso = df.querySelector("[data-date-iso]");
        const err = df.querySelector("[data-date-client-error]");
        if (!disp || !iso || disp.disabled || disp.readOnly) continue;
        const parsed = parseDMY(disp.value);
        if (!parsed) {
          hasInvalidDate = true;
          disp.classList.add("is-invalid");
          disp.setAttribute("aria-invalid", "true");
          if (err) {
            err.textContent = "Ngày phải hợp lệ theo định dạng dd/mm/yyyy.";
            err.hidden = false;
          }
        } else {
          iso.value = parsed.iso;
          disp.value = parsed.dmy;
          disp.classList.remove("is-invalid");
          disp.removeAttribute("aria-invalid");
          if (err) err.hidden = true;
        }
      }

      const rangeErrEl = form.querySelector("[data-range-error]");
      const fromIsoEl = form.querySelector('input[name="tu_ngay"][data-date-iso]');
      const toIsoEl = form.querySelector('input[name="den_ngay"][data-date-iso]');
      const fromDispEl = fromIsoEl?.closest("[data-date-field]")?.querySelector("[data-date-display]");
      const toDispEl = toIsoEl?.closest("[data-date-field]")?.querySelector("[data-date-display]");

      if (hasInvalidDate) {
        event.preventDefault();
        if (rangeErrEl) {
          rangeErrEl.textContent = "Định dạng ngày không hợp lệ (dd/mm/yyyy).";
          rangeErrEl.hidden = false;
        }
        return;
      }

      if (fromIsoEl && toIsoEl && fromIsoEl.value > toIsoEl.value) {
        event.preventDefault();
        if (fromDispEl) {
          fromDispEl.classList.add("is-invalid");
          fromDispEl.setAttribute("aria-invalid", "true");
        }
        if (toDispEl) {
          toDispEl.classList.add("is-invalid");
          toDispEl.setAttribute("aria-invalid", "true");
        }
        if (rangeErrEl) {
          rangeErrEl.textContent = "Từ ngày phải ≤ Đến ngày";
          rangeErrEl.hidden = false;
        }
        const prevNotice = document.getElementById("previous-results-notice");
        if (prevNotice) prevNotice.hidden = false;
        for (const card of document.querySelectorAll("[data-date-card]")) {
          card.classList.remove("is-active");
        }
      } else if (rangeErrEl) {
        rangeErrEl.hidden = true;
      }
    });
  }
})();
