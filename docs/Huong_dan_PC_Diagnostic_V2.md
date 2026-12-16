# PC Diagnostic V2 — hướng dẫn sử dụng

**Phiên bản 2.0.0 • Windows 10/11 • Windows PowerShell 5.1**

## 1. Công cụ làm gì?

Thu thập cấu hình, lấy mẫu hiệu suất trong 60 giây mặc định, kiểm tra dung lượng và sức khỏe ổ đĩa, driver/PnP, startup, Event Log, mạng, pin, Defender, firewall và Secure Boot. Nếu có bộ cung cấp cảm biến đã chạy hoặc NVIDIA-SMI ở vị trí chuẩn, đọc nhiệt độ trước và sau bài đo. Chỉ xuất báo cáo TXT/JSON, không tối ưu, sửa lỗi, xóa dữ liệu, tắt dịch vụ, chỉnh Registry hay thay đổi chính sách bảo mật.

## 2. Chạy nhanh

1. Tải file mã nguồn **PC_Diagnostic_V2.ps1**, lưu ở Downloads hoặc thư mục riêng.
2. Mở **Windows PowerShell** (không phải Command Prompt). Không bắt buộc quyền Administrator. Có thể chọn Run as administrator nếu muốn đọc thêm các chỉ số bị hạn chế quyền, sau khi kiểm tra mã nguồn.
3. Chuyển đến thư mục chứa file, ví dụ Downloads:

    ~~~powershell
    cd "$HOME\Downloads"
    .\PC_Diagnostic_V2.ps1
    ~~~

4. Chờ công cụ hoàn tất các bước. Giai đoạn lấy mẫu mặc định 60 giây nhưng toàn bộ chẩn đoán có thể mất vài phút.
5. Hai file PC_Diagnostic_V2_<ngày giờ>_<mã>.txt và .json sẽ nằm ở Desktop thực tế (nếu Desktop không tồn tại, dùng thư mục hiện tại). Cuối phiên chạy sẽ in chính xác đường dẫn.

**Nếu PowerShell báo script bị chặn:** kiểm tra file bằng Notepad, chỉ chạy khi tin cậy. Nếu chính sách tổ chức cho phép, mở Properties của file, chọn Unblock nếu xuất hiện, hoặc chạy một phiên PowerShell riêng với chính sách RemoteSigned chỉ cho tiến trình (không đổi chính sách máy/user):

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File ".\PC_Diagnostic_V2.ps1"
~~~

Không tắt Defender hay bỏ qua Group Policy của công ty. Nếu vẫn bị chặn, liên hệ quản trị viên.

## 3. Ba trạng thái cần đo

Chạy mỗi lần riêng biệt và giữ cùng điều kiện khi so sánh.

| Mode | Ý nghĩa | Thao tác |
|---|---|---|
| Idle | Nhàn rỗi | Chờ máy ổn định; giữ nguyên ứng dụng nền, không thao tác |
| Normal | Bình thường | Dùng ứng dụng như thường lệ |
| Load | Có tải | Thực hiện tác vụ thường chậm, chẳng hạn chơi game, render hoặc build |

Ví dụ:

~~~powershell
.\PC_Diagnostic_V2.ps1 -Mode Idle -Purpose General
.\PC_Diagnostic_V2.ps1 -Mode Load -Purpose Gaming -DurationSeconds 180
.\PC_Diagnostic_V2.ps1 -Mode Load -Purpose Coding -DurationSeconds 120
~~~

Công cụ không tự stress test. Chỉ dùng khối lượng công việc quen thuộc, dừng nếu xuất hiện bất thường nghiêm trọng.

## 4. Tùy chọn

| Tham số | Mặc định | Ý nghĩa |
|---|---|---|
| Mode | Normal | Idle / Normal / Load |
| Purpose | General | General, Gaming, Office, Coding, Creative, Streaming, LocalAI, Battery |
| DurationSeconds | 60 | 15–900 giây |
| IntervalSeconds | 5 | 2–15 giây, khoảng lấy mẫu mục tiêu |
| EventDays | 7 | 1–30 ngày, tối đa 1500 sự kiện mỗi log |
| OutputDirectory | Desktop | Thư mục đầu ra tùy chọn |
| InternetTest | Tắt | Cho phép ping địa chỉ công cộng 1.1.1.1; có lưu lượng ICMP ra Internet, không gửi báo cáo |
| SkipPing | Tắt | Bỏ toàn bộ ping (kể cả nội bộ) |
| HideAppNames | Tắt | Ẩn tên tiến trình/startup để hạn chế thông tin riêng tư |

Ví dụ không ping bất kỳ đâu, ẩn tên ứng dụng:

~~~powershell
.\PC_Diagnostic_V2.ps1 -Mode Idle -HideAppNames -SkipPing
~~~

Ví dụ kiểm tra mạng có ping Internet:

~~~powershell
.\PC_Diagnostic_V2.ps1 -Purpose Streaming -InternetTest
~~~

Ví dụ xuất báo cáo vào thư mục riêng:

~~~powershell
.\PC_Diagnostic_V2.ps1 -OutputDirectory "C:\PC-Reports"
~~~

## 5. Đọc kết quả

- **TXT:** xem nhanh bằng Notepad, có cảnh báo, thống kê, phần cứng, driver và độ bao phủ.
- **JSON:** dữ liệu đầy đủ, các mẫu hiệu suất, chỉ số thiếu có giá trị null; tiện phân tích hoặc so sánh tự động.
- **Ưu tiên cao:** dấu hiệu đáng kiểm tra sớm (ví dụ ổ đĩa báo Warning/Unhealthy, phân vùng còn dưới 10%).
- **Cần kiểm tra:** dấu hiệu cần đối chiếu thêm.
- **Theo dõi:** chỉ số đáng lưu ý, có thể bình thường tùy tác vụ.
- **Không đọc được / Không có dữ liệu / Ít mẫu:** không được suy luận là bình thường hay lỗi.

Ngưỡng sàng lọc mặc định: CPU idle trung bình trên 15%; CPU/GPU engine trung bình từ 90%; RAM trung bình từ 85%; commit từ 90%; disk busy trung bình từ 90%; dung lượng trống dưới 10% hoặc 20%; nhiệt độ cảm biến trước/sau từ 90°C (không phải giới hạn an toàn của mọi linh kiện); pin sạc đầy dưới 70% thiết kế; các chỉ số sức khỏe ổ đĩa và một số sự kiện phần cứng. Cần tối thiểu 3 mẫu hợp lệ để áp dụng cảnh báo hiệu suất trung bình.

## 6. Độ chính xác và quyền riêng tư

- GPU dùng WMI engine bận nhất, không cộng các phần trăm thành tổng GPU. VRAM WMI là bộ nhớ đang dùng, tổng VRAM nếu NVIDIA-SMI hỗ trợ. Một số GPU/driver không có bộ đếm.
- Nhiệt CPU/GPU: cần LibreHardwareMonitor hoặc OpenHardwareMonitor **đã chạy và có WMI provider**, hoặc NVIDIA-SMI có sẵn. Không tự tải/cài/khởi động. Chỉ chụp trước và sau bài đo, chưa có nhiệt độ đỉnh. Không đo trực tiếp thermal throttling. Không có cảm biến không phải là máy mát.
- Reliability của ổ đĩa tùy firmware/driver; 0 có thể không đáng tin nếu thiết bị không hỗ trợ, không thay thế SMART đầy đủ. Không chạy CHKDSK/SFC/DISM hoặc benchmark ghi đĩa.
- Startup WMI không bao phủ mọi điểm tự khởi động, không xác nhận trạng thái Enabled/Disabled. Event Log chỉ lấy cấp Critical/Error/Warning, không chứa thông điệp, không đọc Security log. Lỗi cũ không tự chứng minh máy đang hỏng.
- CPU theo tiến trình chỉ tính với tiến trình sống qua cả hai mốc và truy cập được thời gian CPU. Lấy mẫu tuần tự có độ trễ, tải chẩn đoán có thể ảnh hưởng kết quả.
- Mạng mặc định kiểm tra gateway IPv4, mỗi đích 5 gói; không đo tốc độ Internet. ICMP bị chặn có thể gây mất gói giả.
- Không xuất username, hostname, IP/MAC cá nhân, số serial, lệnh khởi chạy, PID, tên Wi-Fi, file cá nhân hoặc nội dung Event Log. Tên ứng dụng/driver/cảm biến có thể là tên tự đặt; xem lại báo cáo và dùng HideAppNames nếu cần. Nếu Desktop đồng bộ đám mây, chọn một thư mục local không đồng bộ để tránh tự đồng bộ theo cài đặt sẵn có của Windows.
- Không tự tải báo cáo lên đâu. Chỉ chia sẻ với người có quyền sau khi kiểm tra.
- Kiểm tra bảo mật chỉ đọc các trạng thái có sẵn, không quét virus, không chứng nhận an toàn.
- Đây là bản mã nguồn hướng tới Windows 10/11. Chưa chạy thử trên Windows vật lý trong môi trường tạo file, nên lần đầu nên chạy trên máy thử nghiệm và kiểm tra báo cáo trước khi triển khai cho khách hàng.

## 7. Mẫu gửi cho người phân tích

- Gửi TXT hoặc JSON (JSON đầy đủ hơn), ưu tiên cả báo cáo Idle và Load.
- Mục đích sử dụng: ...
- Phần mềm/game cụ thể, độ phân giải/FPS mong muốn: ...
- Triệu chứng: lag, nóng, tụt FPS, treo, chậm khởi động hoặc bình thường.
- Thời điểm xảy ra: lúc nào, trong ứng dụng nào, cắm sạc hay pin?
- Mục tiêu: ổn định, FPS, pin, render, đa nhiệm...
- Ngân sách nâng cấp nếu có: ...
- Những thay đổi gần đây: driver, Windows Update, phần cứng...

Sau tối ưu, chạy lại cùng mode, purpose, thời gian, ứng dụng và điều kiện để so sánh. Công cụ không tự thay đổi hệ thống.

## Tài liệu kỹ thuật tham khảo

- Microsoft Learn: https://learn.microsoft.com/en-us/windows/win32/wmisdk/accessing-wmi-preinstalled-performance-classes
- Microsoft Learn: https://learn.microsoft.com/en-us/powershell/module/storage/get-storagereliabilitycounter
- Microsoft Learn: https://learn.microsoft.com/en-us/powershell/module/defender/get-mpcomputerstatus
- Microsoft Learn: https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_character_encoding
