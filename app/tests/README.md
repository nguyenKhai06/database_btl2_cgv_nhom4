# Kiểm thử luồng đặt vé N4

## Bộ chọn ngày dùng chung

Từ thư mục gốc repo, chạy `node app/tests/test_datepicker.mjs`. Cần Node.js 22+ và Chrome; script dùng Chrome headless, không cần cài thư viện JavaScript hay SQL Server. Có thể đặt `CGV_CHROME` nếu Chrome ở đường dẫn khác.

Kiểm tra chuyển tháng không đóng lịch, chọn tháng/năm và ngày nhuận, bàn phím, click ra ngoài, nhập ngày và khoảng ngày sai, bố cục 390px. Để kiểm tra thêm trên web local đang chạy với seed: `node app/tests/test_datepicker.mjs --url=http://127.0.0.1:5000`. Chế độ này dùng tài khoản nhân viên mẫu, chỉ thao tác bộ lọc doanh thu và không ghi dữ liệu CSDL. Kết quả và ảnh kiểm tra lưu trong `output/qa/`.

## Luồng đặt vé

Từ thư mục `app/`, chạy kiểm thử không cần SQL:

```powershell
.\.venv\Scripts\python.exe -B -m unittest discover -s tests -v
```

Các ca SQL được bỏ qua mặc định. Để chạy đầy đủ, mở **một PowerShell riêng** tại thư mục gốc repo. Cần SQL Server cục bộ, Windows Authentication và `sqlcmd` trong PATH:

```powershell
.\app\.venv\Scripts\python.exe -B app/tests/setup_checkout_sql.py
$env:DB_NAME = (Get-Content output/qa/checkout_db.json -Raw | ConvertFrom-Json).database
$env:CGV_RUN_SQL_TESTS = '1'
Set-Location app
.\.venv\Scripts\python.exe -B -m unittest discover -s tests -v
```

Script tạo CSDL **mới** tên `CGV_N4CheckoutTest_*`, sao chép SQL vào `output/qa/`, sửa mọi `USE` sang DB thử rồi mới chạy. Nó không drop/reset DB đã tồn tại và không chạy `run_all.sql` trên `CGV_Nhom4`. Test SQL tự kiểm tra tên DB trước khi ghi fixture. Các biến môi trường chỉ dùng trong PowerShell riêng này; không sửa `app/.env`.

Script còn chạy 10 tệp kiểm tra: CRUD N2, RB3, RB12, tham gia toàn phần, RB6 combo, RB7(b) ưu đãi, tổng tiền N1, truy vấn N3 và hai hàm N4. Nếu có mã thoát lỗi hoặc dòng FAIL, script trả mã thoát khác 0. Log SQL cùng tên DB nằm trong `output/qa/`; giữ DB thử để xem dữ liệu hoặc chạy app thử, không dùng làm dữ liệu nộp.

## Những tình huống được kiểm tra

- Luồng chọn ghế → combo → thanh toán; quay lại/tải lại giữ nguyên mã đơn và giờ đặt.
- Thêm/sửa/bỏ combo, sai chi nhánh, vượt tồn kho và rollback lựa chọn cũ.
- Voucher phần trăm, tiền cố định (chặn giảm quá tổng), quà tặng không giảm tiền, bỏ ưu đãi, hết hạn/khác chủ/đã dùng.
- Quyền sở hữu, CSRF, số lượng sai/tràn INT/trường lặp, giả mạo giá.
- Deadlock 1205: lưu combo, áp ưu đãi và thanh toán đều thử lại toàn giao dịch tối đa ba lần trên kết nối mới; không thử lại lỗi nghiệp vụ/lỗi kết nối.
- Đơn quá hạn; thanh toán lặp; hai đơn tranh một combo cuối; hóa đơn giữ tổng đã chốt khi giá combo đổi.
- Qua route: gửi lại đơn đã trả nhận 303 về hóa đơn; đơn hết hạn báo quá giờ; đọc lại đơn nếu trạng thái đổi trong khi ghi; lỗi đọc lại trả 503.
- Form thanh toán bắt buộc có đúng một `expected_total`, là số nguyên 0..2147483647. SQL giữ khóa đơn, tồn kho, giá combo và ưu đãi trước khi so tổng từ view; không khớp trả `54108`, không chốt tiền/trừ kho. Tải lại tổng mới rồi xác nhận thì thanh toán được; tổng 0 đồng vẫn hợp lệ.
- Đổi giá combo hoặc giá trị ưu đãi sau khi tải trang; sửa giá combo đồng thời thanh toán: chỉ thu đúng tổng đã xác nhận hoặc từ chối. Người sửa giá trong test mô phỏng gửi lại giao dịch nếu bị SQL chọn làm nạn nhân deadlock; thứ tự khóa app không loại trừ mọi deadlock từ trigger.
- Route CRUD với thủ tục thật; kiểm thử thành viên cũ.

Kết quả ngày 28/11/2026: **39/39 ca đạt**, gồm 24 ca mock/route và 15 ca SQL thật. Các ca retry chạy cả ba thao tác bằng subtest; ca trạng thái chạy cả mã 54105 và 51008.

Các mã app bổ sung: `54104` không tìm thấy đơn của khách, `54105` đơn không còn chờ, `54106` ưu đãi không thuộc khách, `54107` ưu đãi đã dùng/đang giữ ở đơn khác, `54108` tổng tiền thay đổi cần xác nhận lại. Thuộc dải `54000–54999` dành cho N4. Không thay đổi schema hay trigger N1/N3.

Hủy giữ ghế/hủy vé, hoàn tiền, đổi điểm và thẻ quà có số dư tiền chưa nằm trong đợt này. Thẻ quà hiện chỉ ghi nhận `ThongTinQua` theo hợp đồng nhóm. Tổng đã thanh toán lấy từ cột đã chốt; schema chưa lưu ảnh chụp đơn giá combo lịch sử nên hóa đơn đã trả chỉ liệt kê tên/số lượng combo, không dựng lại tiền từng dòng bằng giá mới.
