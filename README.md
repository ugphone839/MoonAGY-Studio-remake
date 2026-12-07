# MoonAGY Studio — Bản make lại của DS_Zeus

> **Đây là bản make lại (rebuild) của DS_Zeus.**
> - **Fork từ repo:** https://github.com/tatv-dev/MoonAGY.git
> - **Liên hệ / Contact:** https://discord.gg/bwZ5H67KSv
> - **Repo này:** https://github.com/ugphone839/MoonAGY-Studio-remake-

Giải pháp trọn gói (**Local Gateway + tiện ích Antigravity IDE**) giúp bạn chạy các model AI
riêng — **ChatGPT Subscription**, **API Keys** (OpenRouter / OpenAI / Anthropic / DeepSeek /
Qwen / ...), và **Local LLM** (Ollama / LM Studio) — ngay bên trong **Antigravity IDE**.

---

## Điểm khác so với bản gốc

| Thêm mới | Mô tả |
| :--- | :--- |
| 🌐 **Tab Proxy** | Thêm / sửa / xoá proxy, bật–tắt, **test live/die**, **test all**. Hỗ trợ nhiều dạng proxy (`http`, `https`, `socks4`, `socks5`, có hoặc không có user/pass). |
| 🔁 **Xoay proxy & tự loại proxy chết** | Khi bật nhiều proxy, request sẽ **xoay vòng**. Proxy nào die sẽ **tự động bị tắt** và chuyển sang proxy kế tiếp — không rò rỉ IP thật. |
| ▶️ **Nút Start gateway** | Bật gateway **ngay trong plugin**, không cần tự chạy file thực thi (`moonagy.exe`) bên ngoài. |
| 🐧 **Hỗ trợ Linux** | Kèm binary dựng sẵn **amd64 + arm64** và script cài **1 lệnh**. |

Phần mô tả gốc của dự án vẫn được giữ nguyên tại **[README-UPSTREAM.md](README-UPSTREAM.md)**.

---

## Demo giao diện

| Bảng điều khiển MoonAGY trong Antigravity IDE | Danh sách Model trong bộ chọn |
| :---: | :---: |
| ![Bảng điều khiển MoonAGY](./docs/images/moonagy-panel.png) | ![Bộ chọn Model](./docs/images/moonagy-model-picker.png) |

---

## Tính năng nổi bật

- **Tích hợp trực tiếp vào Antigravity IDE**: icon **MoonAGY** ở sidebar trái (Activity Bar) và
  nút trạng thái `MoonAGY: ON/OFF` ở góc dưới phải.
- **Điều khiển Gateway 1 bấm**: `Start`, `Restart`, `Stop`, `Sync`, và `Restart Antigravity` ngay trong panel.
- **Tab Proxy đầy đủ**: quản lý danh sách proxy, test live/die, xoay vòng khi bật nhiều proxy,
  tự tắt proxy die.
- **Tự động nhận model trên Windows**: gán 3 biến môi trường User (`CLOUD_CODE_URL`,
  `GOOGLE_GEMINI_BASE_URL`, `AICODE_ENDPOINT_URL`) trỏ về `http://127.0.0.1:24180`.
- **Tự động đồng bộ & làm mới**: panel cập nhật trạng thái mỗi 5 giây khi đang mở; tự lấy & sync
  model ngay sau khi đăng nhập ChatGPT OAuth xong.
- **An toàn cục bộ**: mọi lưu lượng đi qua `127.0.0.1:24180`; tài khoản và key lưu cục bộ trong
  `%APPDATA%\moonagy\config.json`, không can thiệp file gốc của Antigravity.

---

## Yêu cầu hệ thống

- **Windows 10 / 11** (64-bit) hoặc **Linux** (amd64 / arm64)
- **Go 1.26+** — *chỉ cần nếu bạn tự build lại* từ mã nguồn
- **Node.js** — chỉ cần khi kiểm tra cú pháp extension
- **Antigravity IDE**

---

## Cài đặt

### Windows — 1 lệnh

```powershell
cd <thư_mục_moonagy>
powershell -ExecutionPolicy Bypass -File .\scripts\build-and-install.ps1
```

Script sẽ tự: build `moonagy.exe` vào `%LOCALAPPDATA%\moonagy\bin\`, thêm vào `PATH`, tạo file tự
chạy khi khởi động, đồng bộ cấu hình Antigravity, đóng gói và cài tiện ích IDE.

Sau khi cài: vào Antigravity IDE nhấn **`Ctrl+Shift+P`** → **`Developer: Reload Window`** → **Enter**.

### Linux — dùng binary dựng sẵn

Tải file **`moonagy-linux-patched.zip`** ở mục **[Releases](../../releases)**, giải nén rồi chạy:

```bash
cd moonagy-linux
chmod +x install-linux.sh
./install-linux.sh
```

Chi tiết đầy đủ (kiểm tra kiến trúc CPU, cài thủ công, gỡ cài đặt, xử lý lỗi) xem trong
`HUONG-DAN-LINUX.md` ở trong gói zip.

---

## Hướng dẫn sử dụng

### Tab `Tổng quan`
- Bấm **Start** để khởi chạy gateway local (`127.0.0.1:24180`).
- Bấm **Bật tự động** ở mục *Tự động nhận model* để gán 3 biến môi trường User.
- Bấm **Restart Antigravity** để tải lại cửa sổ IDE.

### Tab `Models`
- Hiển thị toàn bộ provider và danh sách model đang chạy.
- Tích / bỏ tích checkbox để bật–tắt và tự động đồng bộ lại với Antigravity.

### Tab `Connect`
- **ChatGPT Subscription**: **Đăng nhập ChatGPT** → đăng nhập trên trình duyệt → kéo model về.
- **Local LLM**: bật server local rồi bấm **Quét & thêm Local LLM**.
- **API Provider**: chọn **Preset**, nhập **Model ID** + **API Key** → **Thêm & Sync**.

### Tab `Proxy` *(mới)*
1. Nhập proxy theo dạng `host:port` hoặc `scheme://user:pass@host:port`
   (hỗ trợ `http`, `https`, `socks4`, `socks5`).
2. Bấm **Thêm** để đưa vào danh sách.
3. Bấm **Test** để kiểm tra live/die từng proxy, hoặc **Test all** để kiểm tra hàng loạt.
4. **Bật** công tắc proxy để dùng khi gửi request.
5. Bật **nhiều proxy** → hệ thống **xoay vòng**; proxy nào die sẽ **tự tắt** và chuyển sang cái kế tiếp.
6. Sửa / xoá proxy bất cứ lúc nào trong danh sách.

---

## Các lệnh CLI thường dùng

| Lệnh | Công dụng |
|---|---|
| `moonagy serve` | Chạy local gateway tại `127.0.0.1:24180` |
| `moonagy doctor --json` | Kiểm tra cấu hình, trạng thái sync và probe các model |
| `moonagy chatgpt login` | Đăng nhập tài khoản ChatGPT OAuth qua CLI |
| `moonagy chatgpt models --add --sync` | Kéo toàn bộ model ChatGPT vào cấu hình và sync |
| `moonagy detect-local --add --sync` | Quét Ollama / LM Studio / vLLM trên localhost |
| `moonagy sync-antigravity` | Đồng bộ danh sách model sang Antigravity |

---

## Cấu trúc thư mục

- `gateway/` — Mã nguồn Go của local gateway (`./cmd/moonagy`), gồm cả **`internal/proxypool/`** (pool proxy) và **`plugin/sidecars/moonagy_studio/`** (panel có tab Proxy).
- `ide-extension/` — Mã nguồn extension **MoonAGY** (`moonagy.moonagy-ide`) cho Antigravity IDE.
- `docs/images/` — Ảnh chụp màn hình demo.
- `scripts/build-and-install.ps1` — Script build & cài đặt (Windows).
- `scripts/uninstall.ps1` — Script gỡ cài đặt (Windows).
- `NOTICE-DS-ZEUS.md` — Ghi nguồn / attribution.

---

## Tác giả & Bản quyền

- **Bản make lại (rebuild):** **DS_Zeus** — fork từ https://github.com/tatv-dev/MoonAGY.git
  (liên hệ Discord: https://discord.gg/bwZ5H67KSv)
- **Dự án gốc:** phát triển & tùy biến bởi [moonio.vn](https://moonio.vn)
- **Giấy phép:** [MIT](LICENSE) — toàn bộ bản quyền của tác giả gốc được giữ nguyên.
- Binary trong mục Releases là bản **tự dựng**, **chưa ký số**, **không phải** bản phát hành chính thức của dự án gốc.
