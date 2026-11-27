/* Điều khiển Màn 3.2: lọc nhanh, lưới giờ, thanh chi tiết suất, thêm suất từ chỗ trống, sắp xếp bảng, xóa suất */
(() => {
  const filterForm = document.getElementById("schedule-filter-form");
  const phimSelect = document.getElementById("filter-phim");
  const branchSelect = document.getElementById("filter-chi-nhanh");
  const formatHidden = document.getElementById("filter-dinh-dang");
  const fromIso = document.getElementById("tu_ngay");
  const toIso = document.getElementById("den_ngay");
  const fromDisp = document.getElementById("tu_ngay_display");
  const toDisp = document.getElementById("den_ngay_display");

  const syncSafeDatesBeforeQuickSubmit = () => {
    if (!window.CGVDate || !fromIso || !toIso) return;
    if (!window.CGVDate.parseISO(fromIso.value) || !window.CGVDate.parseISO(toIso.value) || fromIso.value > toIso.value) {
      const fallback = filterForm?.dataset.safeDay || "";
      if (fallback) {
        fromIso.value = fallback;
        toIso.value = fallback;
        const p = window.CGVDate.parseISO(fallback);
        if (p && fromDisp && toDisp) {
          fromDisp.value = p.dmy;
          toDisp.value = p.dmy;
        }
      }
    }
  };

  if (filterForm) {
    for (const sel of [phimSelect, branchSelect]) {
      if (!sel) continue;
      sel.addEventListener("change", () => {
        syncSafeDatesBeforeQuickSubmit();
        filterForm.submit();
      });
    }

    for (const fmtBtn of filterForm.querySelectorAll("[data-format-filter]")) {
      fmtBtn.addEventListener("click", () => {
        if (!formatHidden) return;
        formatHidden.value = fmtBtn.dataset.formatFilter || "";
        syncSafeDatesBeforeQuickSubmit();
        filterForm.submit();
      });
    }
  }

  // Vạch giờ hiện tại trên Lưới giờ (chỉ hiện khi đang xem hôm nay)
  const nowWrap = document.getElementById("timeline-now-wrap");
  const nowLine = document.getElementById("timeline-now-line");
  const nowBadge = document.getElementById("timeline-now-badge");
  if (nowWrap && nowLine && nowBadge) {
    const updateNowLine = () => {
      const now = new Date();
      const minutes = now.getHours() * 60 + now.getMinutes();
      if (minutes < 540 || minutes > 1440) {
        nowWrap.hidden = true;
        return;
      }
      const pct = ((minutes - 540) / 900) * 100;
      const leftVal = `${pct.toFixed(3)}%`;
      nowLine.style.left = leftVal;
      nowBadge.style.left = leftVal;
      const hh = String(now.getHours()).padStart(2, "0");
      const mm = String(now.getMinutes()).padStart(2, "0");
      nowBadge.textContent = `${hh}:${mm}`;
      nowWrap.hidden = false;
    };
    updateNowLine();
    window.setInterval(updateNowLine, 60000);
  }

  // Bấm một suất trên Lưới giờ -> hiện thanh chi tiết nền #18202F
  const detailBar = document.getElementById("showtime-detail-bar");
  const showtimeBlocks = Array.from(document.querySelectorAll(".showtime-block[data-ma]"));
  if (detailBar && showtimeBlocks.length) {
    const elCode = document.getElementById("detail-code");
    const elFilm = document.getElementById("detail-film");
    const elMeta = document.getElementById("detail-meta");
    const elSold = document.getElementById("detail-sold");
    const elHoldingWrap = document.getElementById("detail-holding-wrap");
    const elHolding = document.getElementById("detail-holding");
    const btnEdit = document.getElementById("detail-edit-link");
    const btnDelete = document.getElementById("detail-delete-btn");
    const btnSeat = document.getElementById("detail-seat-link");

    const selectBlock = (btn) => {
      for (const b of showtimeBlocks) {
        const active = b === btn;
        b.classList.toggle("is-selected", active);
        b.setAttribute("aria-pressed", active ? "true" : "false");
      }
      elCode.textContent = `Suất ${btn.dataset.ma}`;
      elFilm.textContent = btn.dataset.film || "";
      elMeta.textContent = `${btn.dataset.rap}, Phòng ${btn.dataset.phong} ${btn.dataset.dinhDang}. ${btn.dataset.gio}, ${btn.dataset.ngonNgu}`;
      elSold.textContent = `${btn.dataset.sold || "0"} vé`;

      const holding = Number(btn.dataset.holding || "0");
      if (elHoldingWrap && elHolding) {
        if (holding > 0) {
          elHolding.textContent = `${holding} vé`;
          elHoldingWrap.hidden = false;
        } else {
          elHoldingWrap.hidden = true;
        }
      }

      const canManage = btn.dataset.canManage === "1";
      btnEdit.hidden = !canManage;
      btnDelete.hidden = !canManage;
      if (btnSeat) btnSeat.href = btn.dataset.seatUrl || "#";
      btnEdit.href = btn.dataset.editUrl || "#";
      btnDelete.dataset.ma = btn.dataset.ma || "";
      btnDelete.dataset.action = btn.dataset.deleteUrl || "#";
      btnDelete.dataset.summary = btn.dataset.summary || "";
      detailBar.hidden = false;
    };

    for (const btn of showtimeBlocks) {
      btn.addEventListener("click", (event) => {
        event.stopPropagation();
        selectBlock(btn);
      });
    }
  }

  // Bấm vào chỗ trống trên hàng của một phòng -> mở /suat-chieu/them điền sẵn rạp, phòng, ngày, giờ (làm tròn 15 phút)
  for (const track of document.querySelectorAll(".timeline-track[data-add-base]")) {
    track.addEventListener("click", (event) => {
      if (event.target.closest(".showtime-block")) return;
      const rect = track.getBoundingClientRect();
      if (!rect.width) return;
      const ratio = Math.max(0, Math.min(1, (event.clientX - rect.left) / rect.width));
      const rawMinutes = ratio * 900;
      const snappedOffset = Math.min(885, Math.max(0, Math.round(rawMinutes / 15) * 15));
      const totalMinutes = 540 + snappedOffset;
      const hh = String(Math.floor(totalMinutes / 60)).padStart(2, "0");
      const mm = String(totalMinutes % 60).padStart(2, "0");

      const url = new URL(track.dataset.addBase, window.location.origin);
      url.searchParams.set("chi_nhanh", track.dataset.branch || "");
      url.searchParams.set("phong", track.dataset.room || "");
      url.searchParams.set("ngay", track.dataset.day || "");
      url.searchParams.set("gio", `${hh}:${mm}`);
      window.location.href = url.toString();
    });
  }

  // Sắp xếp theo cột ở kiểu Bảng
  const table = document.getElementById("schedule-table");
  if (table) {
    const tbody = table.querySelector("tbody");
    const headers = Array.from(table.querySelectorAll("thead th[data-sort-col]"));
    let activeCol = null;
    let activeDir = "asc";

    for (const th of headers) {
      const btn = th.querySelector(".sort-btn");
      if (!btn) continue;
      btn.addEventListener("click", () => {
        const colIdx = Number(th.dataset.sortCol);
        const sortType = th.dataset.sortType || "text";
        if (activeCol === colIdx) {
          activeDir = activeDir === "asc" ? "desc" : "asc";
        } else {
          activeCol = colIdx;
          activeDir = "asc";
        }

        const rows = Array.from(tbody.querySelectorAll("tr"));
        rows.sort((rowA, rowB) => {
          const valA = rowA.children[colIdx]?.dataset.sortValue ?? "";
          const valB = rowB.children[colIdx]?.dataset.sortValue ?? "";
          const cmp =
            sortType === "number"
              ? Number(valA) - Number(valB)
              : valA.localeCompare(valB, "vi", { numeric: true, sensitivity: "base" });
          return activeDir === "asc" ? cmp : -cmp;
        });

        for (const row of rows) tbody.appendChild(row);
        for (const other of headers) {
          const icon = other.querySelector(".sort-icon");
          if (other === th) {
            other.setAttribute("aria-sort", activeDir === "asc" ? "ascending" : "descending");
            if (icon) icon.textContent = activeDir === "asc" ? "↑" : "↓";
          } else {
            other.setAttribute("aria-sort", "none");
            if (icon) icon.textContent = "";
          }
        }
      });
    }
  }

  // Modal xác nhận xóa + tự mở lại khi SQL trả lỗi (52011 / 52999)
  const modalEl = document.getElementById("confirm-delete");
  if (modalEl) {
    const deleteForm = document.getElementById("delete-showtime-form");
    const codeEl = document.getElementById("delete-showtime-code");
    const summaryEl = document.getElementById("delete-showtime-summary");
    const summaryInput = document.getElementById("delete-summary-input");
    const errorBox = document.getElementById("delete-modal-error");

    const openModal = () => {
      if (window.bootstrap && window.bootstrap.Modal) {
        window.bootstrap.Modal.getOrCreateInstance(modalEl).show();
      }
    };

    document.addEventListener("click", (event) => {
      const btn = event.target.closest(".js-delete-showtime");
      if (!btn) return;
      deleteForm.action = btn.dataset.action || "#";
      codeEl.textContent = btn.dataset.ma || "";
      const summary = btn.dataset.summary || "";
      summaryEl.textContent = summary;
      summaryEl.hidden = !summary;
      summaryInput.value = summary;
      errorBox.textContent = "";
      errorBox.hidden = true;
      openModal();
    });

    if (modalEl.dataset.autoOpen === "true") {
      openModal();
    }
  }
})();
