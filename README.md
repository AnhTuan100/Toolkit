# Toolkit

Công cụ chẩn đoán PC và laptop Windows 10/11 bằng PowerShell.

## Chạy nhanh

Tải repository bằng **Code → Download ZIP**, giải nén, mở Windows PowerShell tại thư mục Toolkit rồi chạy:

```powershell
.\Diagnostic\PC_Diagnostic_V2.ps1
```

Mặc định lấy mẫu 60 giây, xuất TXT/JSON ra Desktop. Xem [hướng dẫn đầy đủ](docs/Huong_dan_PC_Diagnostic_V2.md).

```powershell
.\Diagnostic\PC_Diagnostic_V2.ps1 -Mode Idle
.\Diagnostic\PC_Diagnostic_V2.ps1 -Mode Load -Purpose Gaming -DurationSeconds 180
```

Chỉ đọc thông tin hệ thống và ghi báo cáo. Không tự tối ưu. Không đưa báo cáo khách hàng vào repository công khai.

**Trạng thái:** bản thử nghiệm 2.0.0, mới kiểm tra tĩnh, chưa kiểm thử thực tế trên Windows. Cảm biến và bộ đếm tùy phần cứng/driver; thiếu dữ liệu không đồng nghĩa máy bình thường.
