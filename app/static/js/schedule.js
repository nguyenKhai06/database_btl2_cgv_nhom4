(() => {
  const normalizeText = (value) =>
    (value || "")
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .replace(/đ/gi, "d")
      .toLowerCase()
      .trim();

  // 1. Searchable catalog combobox for Phim (chỉ lọc danh mục để chọn MaPhim)
  const combobox = document.querySelector("[data-film-combobox]");
  if (combobox) {
    const hiddenInput = combobox.querySelector("#filter-phim");
    const searchInput = combobox.querySelector("#film-search");
    const clearBtn = combobox.querySelector(".film-combo-clear");
    const listbox = combobox.querySelector("#film-listbox");
    const options = Array.from(listbox.querySelectorAll(".film-option"));
    const emptyHint = listbox.querySelector(".film-option-empty");

    const openList = () => {
      listbox.hidden = false;
      searchInput.setAttribute("aria-expanded", "true");
    };
    const closeList = () => {
      listbox.hidden = true;
      searchInput.setAttribute("aria-expanded", "false");
    };
    const filterOptions = (keyword) => {
      const needle = normalizeText(keyword);
      let visibleCount = 0;
      for (const option of options) {
        const isAll = option.dataset.value === "";
        const match = !needle || isAll || normalizeText(option.dataset.search).includes(needle);
        option.hidden = !match;
        if (match && !isAll) visibleCount += 1;
      }
      if (emptyHint) emptyHint.hidden = !(needle && visibleCount === 0);
    };
    const selectOption = (option) => {
      hiddenInput.value = option.dataset.value || "";
      searchInput.value = option.dataset.label || "";
      clearBtn.hidden = !hiddenInput.value;
      for (const item of options) {
        item.classList.toggle("is-selected", item === option);
      }
      closeList();
    };

    searchInput.addEventListener("focus", () => {
      filterOptions(searchInput.value);
      openList();
    });
    searchInput.addEventListener("input", () => {
      filterOptions(searchInput.value);
      openList();
      if (!searchInput.value.trim()) {
        hiddenInput.value = "";
        clearBtn.hidden = true;
      }
    });
    searchInput.addEventListener("keydown", (event) => {
      if (event.key === "Escape") {
        closeList();
      } else if (event.key === "Enter" && !listbox.hidden) {
        const firstMatch = options.find((item) => !item.hidden && item.dataset.value !== "");
        if (firstMatch && searchInput.value.trim()) {
          event.preventDefault();
          selectOption(firstMatch);
        }
      }
    });

    for (const option of options) {
      option.addEventListener("mousedown", (event) => {
        event.preventDefault();
      });
      option.addEventListener("click", () => {
        selectOption(option);
      });
    }

    clearBtn.addEventListener("click", () => {
      selectOption(options[0]);
      searchInput.focus();
    });

    const syncClosedState = () => {
      closeList();
      if (!hiddenInput.value) {
        searchInput.value = "";
      } else {
        const current = options.find((item) => item.dataset.value === hiddenInput.value);
        if (current) searchInput.value = current.dataset.label || "";
      }
    };

    combobox.addEventListener("focusout", (event) => {
      if (!combobox.contains(event.relatedTarget)) {
        syncClosedState();
      }
    });

    combobox.addEventListener("keydown", (event) => {
      if (event.key === "Escape") {
        syncClosedState();
        searchInput.focus();
      }
    });

    document.addEventListener("click", (event) => {
      if (!combobox.contains(event.target)) {
        syncClosedState();
      }
    });
  }

  // 2. Filter form date validation & 7-day quick selector cards
  const filterForm = document.getElementById("schedule-filter-form");
  const fromInput = document.getElementById("tu_ngay");
  const toInput = document.getElementById("den_ngay");
  const dateErrorEl = document.getElementById("date-range-error");
  const prevNotice = document.getElementById("previous-results-notice");
  const dayCards = Array.from(document.querySelectorAll("[data-date-card]"));

  const setDateError = (hasError) => {
    if (!fromInput || !toInput || !dateErrorEl) return;
    fromInput.classList.toggle("is-invalid", hasError);
    toInput.classList.toggle("is-invalid", hasError);
    if (hasError) {
      fromInput.setAttribute("aria-invalid", "true");
      toInput.setAttribute("aria-invalid", "true");
      dateErrorEl.textContent = "Từ ngày phải ≤ Đến ngày";
      dateErrorEl.hidden = false;
      if (prevNotice) prevNotice.hidden = false;
      for (const card of dayCards) card.classList.remove("is-active");
    } else {
      fromInput.removeAttribute("aria-invalid");
      toInput.removeAttribute("aria-invalid");
      dateErrorEl.hidden = true;
    }
  };

  if (filterForm && fromInput && toInput) {
    filterForm.addEventListener("submit", (event) => {
      if (fromInput.value && toInput.value && fromInput.value > toInput.value) {
        event.preventDefault();
        setDateError(true);
      } else {
        setDateError(false);
      }
    });

    for (const card of dayCards) {
      card.addEventListener("click", (event) => {
        event.preventDefault();
        const picked = card.dataset.dateCard;
        fromInput.value = picked;
        toInput.value = picked;
        setDateError(false);
        filterForm.submit();
      });
    }
  }

  // 3. Client-side sorting on column headers (default: Ngày -> Giờ -> Rạp)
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
          let cmp = 0;
          if (sortType === "number") {
            cmp = Number(valA) - Number(valB);
          } else {
            cmp = valA.localeCompare(valB, "vi", { numeric: true, sensitivity: "base" });
          }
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

  // 4. Delete confirmation modal + auto-reopen on SQL failure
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

    for (const btn of document.querySelectorAll(".js-delete-showtime")) {
      btn.addEventListener("click", () => {
        deleteForm.action = btn.dataset.action;
        codeEl.textContent = btn.dataset.ma || "";
        const summary = btn.dataset.summary || "";
        summaryEl.textContent = summary;
        summaryEl.hidden = !summary;
        summaryInput.value = summary;
        errorBox.textContent = "";
        errorBox.hidden = true;
        openModal();
      });
    }

    if (modalEl.dataset.autoOpen === "true") {
      openModal();
    }
  }
})();
