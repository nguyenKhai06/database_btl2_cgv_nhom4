/* Màn 3.1: lọc phòng theo rạp, đọc query string điền sẵn, vẽ dải thời gian phòng 09:00–24:00 & gợi ý trùng giờ */
(() => {
  const formEl = document.getElementById("showtime-main-form");
  if (!formEl) return;

  const branch = document.getElementById("MaChiNhanh");
  const room = document.getElementById("MaPhong");
  const film = document.getElementById("MaPhim");
  const dateIso = document.getElementById("NgayChieu");
  const dateDisp = document.getElementById("NgayChieu_display");
  const start = document.getElementById("KhungGioChieu");
  const currentMa = (formEl.dataset.currentMa || "").trim().toUpperCase();
  const timelineApi = formEl.dataset.timelineApi || "";

  const previewHeading = document.getElementById("room-preview-heading");
  const stripTrack = document.getElementById("room-strip-track");
  const statusBox = document.getElementById("overlap-status-box");

  const CHECK_SVG =
    '<svg width="18" height="18" viewBox="0 0 20 20" fill="none" aria-hidden="true">' +
    '<path d="M4.5 10.5L8.2 14.2L15.8 6.2" stroke="#11592F" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>' +
    "</svg>";
  const ALERT_SVG =
    '<svg width="18" height="18" viewBox="0 0 20 20" fill="none" aria-hidden="true">' +
    '<circle cx="10" cy="10" r="8" stroke="#B3140B" stroke-width="1.8"/>' +
    '<path d="M10 6.2V10.8M10 13.8H10.01" stroke="#B3140B" stroke-width="2" stroke-linecap="round"/>' +
    "</svg>";

  let existingItems = [];
  const initJsonEl = document.getElementById("room-timeline-data");
  if (initJsonEl) {
    try {
      existingItems = JSON.parse(initJsonEl.textContent || "[]");
    } catch {
      existingItems = [];
    }
  }
  let loadedKey = `${branch?.value || ""}|${room?.value || ""}|${dateIso?.value || ""}`;

  const syncRoomOptions = (keepSelected) => {
    if (!branch || !room) return;
    const targetBranch = branch.value;
    let hasValidSelection = false;
    for (const option of room.querySelectorAll("[data-branch]")) {
      const match = option.dataset.branch === targetBranch;
      option.hidden = !match;
      option.disabled = !match;
      if (match && keepSelected && option.value === room.value) {
        hasValidSelection = true;
      }
    }
    if (!hasValidSelection) {
      room.selectedIndex = 0;
    }
    if (room.options[0]) {
      room.options[0].textContent = targetBranch ? "Chọn phòng" : "Chọn rạp trước";
    }
  };

  // Đọc query string trên URL (?chi_nhanh=...&phong=...&ngay=...&gio=...) nếu ô chưa có giá trị
  const applyQueryPrefill = () => {
    if (currentMa) return;
    const params = new URLSearchParams(window.location.search);
    const qBranch = params.get("chi_nhanh");
    const qRoom = params.get("phong");
    const qDay = params.get("ngay");
    const qTime = params.get("gio");
    const qFilm = params.get("phim");
    const qFmt = params.get("dinh_dang");

    if (qBranch && branch && !branch.value) {
      branch.value = qBranch;
    }
    syncRoomOptions(true);
    if (qRoom && room && !room.value) {
      const opt = Array.from(room.options).find(
        (o) => !o.disabled && o.value.toUpperCase() === qRoom.toUpperCase()
      );
      if (opt) room.value = opt.value;
    }
    if (qDay && dateIso && !dateIso.value && window.CGVDate) {
      const parsed = window.CGVDate.parseISO(qDay);
      if (parsed) {
        dateIso.value = parsed.iso;
        if (dateDisp) dateDisp.value = parsed.dmy;
      }
    }
    if (qTime && start && !start.value) {
      start.value = qTime;
    }
    if (qFilm && film && !film.value) {
      film.value = qFilm;
    }
    if (qFmt) {
      const checked = formEl.querySelector('input[name="DinhDangChieu"]:checked');
      if (!checked) {
        const radio = formEl.querySelector(`input[name="DinhDangChieu"][value="${qFmt}"]`);
        if (radio && !radio.disabled) radio.checked = true;
      }
    }
  };

  const formatGap = (minutes) => {
    const m = Math.max(0, Math.round(minutes));
    const h = Math.floor(m / 60);
    const rem = m % 60;
    if (h > 0 && rem > 0) return `${h} giờ ${rem} phút`;
    if (h > 0) return `${h} giờ`;
    return `${rem} phút`;
  };

  const formatClock = (totalMinutes) => {
    const norm = ((totalMinutes % 1440) + 1440) % 1440;
    const hh = String(Math.floor(norm / 60)).padStart(2, "0");
    const mm = String(norm % 60).padStart(2, "0");
    return `${hh}:${mm}`;
  };

  const parseDraftSpan = () => {
    const duration = Number(film?.selectedOptions[0]?.dataset.duration || 0);
    const rawTime = (start?.value || "").trim();
    if (!duration || !rawTime) return null;
    const parts = rawTime.split(":").map(Number);
    if (parts.length < 2 || Number.isNaN(parts[0]) || Number.isNaN(parts[1])) return null;
    const startMin = parts[0] * 60 + parts[1];
    const endMin = startMin + duration;
    return {
      startMin,
      endMin,
      duration,
      label: currentMa ? `Suất ${currentMa}` : "Suất mới",
      timeText: `${formatClock(startMin)}–${formatClock(endMin)}`,
    };
  };

  const updatePreviewHeader = () => {
    if (!previewHeading) return;
    const branchName = branch?.value ? branch.selectedOptions[0]?.textContent.trim() : "";
    const roomCode = room?.value || "";
    const parsedDay = window.CGVDate?.parseISO(dateIso?.value || "");
    if (branchName && roomCode && parsedDay) {
      const shortRap = branchName.replace(/^CGV\s+/i, "");
      const shortDay = `${String(parsedDay.day).padStart(2, "0")}/${String(parsedDay.month).padStart(2, "0")}`;
      previewHeading.textContent = `Phòng ${roomCode}, ${shortRap} ngày ${shortDay}`;
    } else {
      previewHeading.textContent = "Chọn rạp, phòng và ngày chiếu để xem lịch phòng";
    }
  };

  const renderTimeline = () => {
    updatePreviewHeader();
    if (!stripTrack || !statusBox) return;

    stripTrack.innerHTML = "";
    const others = existingItems.filter(
      (item) => (item.MaSuatChieu || "").toUpperCase() !== currentMa
    );

    for (const item of others) {
      const sMin = Number(item.PhutBatDau || 0);
      const dMin = Number(item.ThoiLuongPhut || 60);
      const visStart = Math.max(540, Math.min(1425, sMin));
      const visEnd = Math.max(visStart + 15, Math.min(1440, sMin + dMin));
      const leftPct = ((visStart - 540) / 900) * 100;
      const widthPct = ((visEnd - visStart) / 900) * 100;

      const block = document.createElement("div");
      const fmtClass = `fmt-${(item.DinhDangChieu || "2D").toLowerCase()}`;
      block.className = `room-strip-block ${fmtClass}`;
      block.style.left = `${leftPct.toFixed(3)}%`;
      block.style.width = `${widthPct.toFixed(3)}%`;
      block.title = `${item.MaSuatChieu} – ${item.TenPhim} (${item.GioBatDau}–${item.GioKetThuc})`;

      const stTitle = document.createElement("strong");
      stTitle.textContent = item.TenPhim;
      const stTime = document.createElement("span");
      stTime.textContent = `${item.GioBatDau}–${item.GioKetThuc}`;
      block.append(stTitle, stTime);
      stripTrack.appendChild(block);
    }

    const draft = parseDraftSpan();
    if (draft) {
      const visStart = Math.max(540, Math.min(1425, draft.startMin));
      const visEnd = Math.max(visStart + 15, Math.min(1440, draft.endMin));
      const leftPct = ((visStart - 540) / 900) * 100;
      const widthPct = ((visEnd - visStart) / 900) * 100;

      const draftEl = document.createElement("div");
      draftEl.className = "room-strip-block is-draft";
      draftEl.style.left = `${leftPct.toFixed(3)}%`;
      draftEl.style.width = `${widthPct.toFixed(3)}%`;

      const dTitle = document.createElement("strong");
      dTitle.textContent = draft.label;
      const dTime = document.createElement("span");
      dTime.textContent = draft.timeText;
      draftEl.append(dTitle, dTime);
      stripTrack.appendChild(draftEl);
    }

    if (!branch?.value || !room?.value || !window.CGVDate?.parseISO(dateIso?.value || "")) {
      statusBox.className = "overlap-status is-neutral";
      statusBox.textContent = "Chọn đủ rạp, phòng và ngày chiếu để tải các suất đã có của phòng.";
      return;
    }

    if (!draft) {
      statusBox.className = "overlap-status is-neutral";
      statusBox.textContent = others.length
        ? `Phòng đang có ${others.length} suất trong ngày. Chọn phim và giờ bắt đầu để kiểm tra khoảng trống.`
        : "Phòng chưa có suất chiếu nào trong ngày này. Chọn phim và giờ bắt đầu để xem trên dải giờ.";
      return;
    }

    const conflicts = others.filter((item) => {
      const bStart = Number(item.PhutBatDau || 0);
      const bEnd = bStart + Number(item.ThoiLuongPhut || 0);
      return draft.startMin < bEnd && bStart < draft.endMin;
    });

    if (conflicts.length > 0) {
      const names = conflicts
        .map((c) => `${c.TenPhim} (${c.GioBatDau}–${c.GioKetThuc}, mã ${c.MaSuatChieu})`)
        .join("; ");
      statusBox.className = "overlap-status is-conflict";
      statusBox.innerHTML = `${ALERT_SVG}<span>Bị trùng giờ với suất: ${names}.</span>`;
      return;
    }

    let prevGap = null;
    let nextGap = null;
    for (const item of others) {
      const bStart = Number(item.PhutBatDau || 0);
      const bEnd = bStart + Number(item.ThoiLuongPhut || 0);
      if (bEnd <= draft.startMin) {
        const g = draft.startMin - bEnd;
        if (prevGap === null || g < prevGap) prevGap = g;
      } else if (bStart >= draft.endMin) {
        const g = bStart - draft.endMin;
        if (nextGap === null || g < nextGap) nextGap = g;
      }
    }

    const gapParts = [];
    if (prevGap !== null) gapParts.push(`cách suất trước ${formatGap(prevGap)}`);
    if (nextGap !== null) gapParts.push(`cách suất sau ${formatGap(nextGap)}`);
    let detailSentence = "Phòng chưa có suất khác trong ngày.";
    if (gapParts.length) {
      const joined = gapParts.join(", ");
      detailSentence = joined.charAt(0).toUpperCase() + joined.slice(1) + ".";
    }

    statusBox.className = "overlap-status is-ok";
    statusBox.innerHTML = `${CHECK_SVG}<span>Không trùng suất nào. ${detailSentence}</span>`;
  };

  let fetchSeq = 0;
  const loadRoomSchedule = async () => {
    const bVal = branch?.value || "";
    const rVal = room?.value || "";
    const dVal = dateIso?.value || "";
    const nextKey = `${bVal}|${rVal}|${dVal}`;

    if (!bVal || !rVal || !window.CGVDate?.parseISO(dVal)) {
      existingItems = [];
      loadedKey = nextKey;
      renderTimeline();
      return;
    }
    if (nextKey === loadedKey) {
      renderTimeline();
      return;
    }

    loadedKey = nextKey;
    const mySeq = ++fetchSeq;
    try {
      const url = new URL(timelineApi, window.location.origin);
      url.searchParams.set("chi_nhanh", bVal);
      url.searchParams.set("phong", rVal);
      url.searchParams.set("ngay", dVal);
      const resp = await fetch(url.toString(), { headers: { Accept: "application/json" } });
      if (mySeq !== fetchSeq) return;
      if (resp.ok) {
        const payload = await resp.json();
        existingItems = Array.isArray(payload.items) ? payload.items : [];
      } else {
        existingItems = [];
      }
    } catch {
      if (mySeq !== fetchSeq) return;
      existingItems = [];
    }
    renderTimeline();
  };

  if (branch) {
    branch.addEventListener("change", () => {
      syncRoomOptions(false);
      loadRoomSchedule();
    });
  }
  if (room) {
    room.addEventListener("change", loadRoomSchedule);
  }
  if (dateIso) {
    dateIso.addEventListener("change", loadRoomSchedule);
    dateIso.addEventListener("input", loadRoomSchedule);
  }
  if (film) {
    film.addEventListener("change", renderTimeline);
  }
  if (start) {
    start.addEventListener("input", renderTimeline);
    start.addEventListener("change", renderTimeline);
  }

  applyQueryPrefill();
  loadRoomSchedule();
})();
