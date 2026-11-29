# BTL2 – Hệ thống đặt vé xem phim (CO2014, L03, Nhóm 4)

CSDL SQL Server `CGV_Nhom4` và ứng dụng web Flask. Quy ước tên bảng, cột, mã lỗi, thủ tục, hàm, trigger được trình bày trong báo cáo (`report/`).

## Cấu trúc

```
sql/   00_create_db … 08_seed, 99_demo, run_all.sql, 03_triggers/, tests/
app/   Flask: app.py, db.py, templates/, test_conn.py, tests/
report/
```

## Cài đặt lần đầu (Windows)

1. Cài SQL Server 2025 Developer, bật TCP/IP. Có thể đăng nhập bằng **Windows Authentication** (nhóm dùng cách này khi thử nghiệm) hoặc bằng tài khoản `sa` nếu cài ở chế độ Mixed Mode.
2. Cài ODBC Driver 18 for SQL Server và `sqlcmd` (`winget install sqlcmd`).
3. Tạo môi trường Python:
   ```
   cd app
   python -m venv .venv
   .venv\Scripts\activate
   pip install -r requirements.txt
   copy .env.example .env
   ```
   Trong `app/.env`: dùng Windows Authentication thì để trống `DB_USER=`; dùng tài khoản `sa` thì giữ `DB_USER=sa` và điền `DB_PASSWORD`.

## Dựng CSDL

```
cd sql
sqlcmd -S localhost -E -C -i run_all.sql                    # Windows Authentication
sqlcmd -S localhost -U sa -P <mật khẩu> -C -i run_all.sql    # tài khoản sa
```

Chỉ chạy lại `run_all.sql` khi cần dựng lại từ đầu (sau khi pull code mới hoặc đổi cấu trúc bảng). Sửa một thủ tục, hàm, trigger thì chỉ chạy lại file đó.

## Chạy ứng dụng

```
cd app
.venv\Scripts\activate
python test_conn.py        # kiểm tra kết nối
python app.py              # mở http://127.0.0.1:5000/health
```

## Git

- Nhánh: `n1-csdl`, `n2-suatchieu`, `n3-dulieu`, `n4-app`; gộp vào `main` qua pull request.
- Commit: `[N2] sp_SuatChieu_Them: kiểm tra định dạng chiếu`.
- Không commit `app/.env`.
