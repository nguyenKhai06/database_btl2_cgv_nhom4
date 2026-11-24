const branch = document.getElementById("MaChiNhanh");
const room = document.getElementById("MaPhong");
const film = document.getElementById("MaPhim");
const start = document.getElementById("KhungGioChieu");
const end = document.getElementById("end-time");

if (branch) {
  branch.addEventListener("change", () => {
    for (const option of room.querySelectorAll("[data-branch]")) {
      option.hidden = option.disabled = option.dataset.branch !== branch.value;
    }
    room.selectedIndex = 0;
    room.options[0].textContent = branch.value ? "Chọn phòng" : "Chọn chi nhánh trước";
  });

  function showEndTime() {
    const duration = Number(film.selectedOptions[0]?.dataset.duration);
    if (!duration || !start.value) {
      end.value = "—";
      return;
    }
    const [hours, minutes, seconds = 0] = start.value.split(":").map(Number);
    const total = hours * 60 + minutes + duration;
    const days = Math.floor(total / (24 * 60));
    const hour = String(Math.floor(total / 60) % 24).padStart(2, "0");
    const minute = String(total % 60).padStart(2, "0");
    const second = seconds ? ":" + String(seconds).padStart(2, "0") : "";
    end.value = `${hour}:${minute}${second}${days ? ` (+${days} ngày)` : ""}`;
  }

  film.addEventListener("change", showEndTime);
  start.addEventListener("input", showEndTime);
  showEndTime();
}
