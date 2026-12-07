# Cài MoonAGY trên Windows

> **Bản make lại (rebuild) của DS_Zeus**
> - Fork từ repo: **https://github.com/tatv-dev/MoonAGY.git**
> - Liên hệ / Contact: **https://discord.gg/bwZ5H67KSv**

Gói `MoonAGY.zip` đã bao gồm **binary Windows dựng sẵn** (`bin\moonagy-windows-amd64.exe`),
**binary Linux** (amd64 + arm64) và **toàn bộ mã nguồn đã vá**. Bạn **không cần cài Go** để dùng.

> Binary trong gói là bản **tự dựng**, **chưa ký số**, **không phải** bản phát hành chính thức
> của dự án gốc.

---

## 1. Nội dung gói

```
MoonAGY/
├── install-windows.ps1                    # script cài 1 lệnh cho Windows
├── install-linux.sh                       # script cài 1 lệnh cho Linux
├── HUONG-DAN-WINDOWS.md                   # tài liệu này
├── HUONG-DAN-LINUX.md                     # hướng dẫn cho Linux
├── NOTICE-DS-ZEUS.md                      # ghi nguồn (bản make lại của DS_Zeus)
├── bin/
│   ├── moonagy-windows-amd64.exe          # binary cho Windows 64-bit
│   ├── moonagy-linux-amd64                # binary cho Linux Intel/AMD 64-bit
│   ├── moonagy-linux-arm64                # binary cho Linux ARM 64-bit
│   └── SHA256SUMS.txt                     # checksum để script tự kiểm tra
└── source/                                # mã nguồn đầy đủ (đã vá), để tham chiếu / build lại
```

---

## 2. Yêu cầu

| Thành phần | Ghi chú |
|---|---|
| Windows 10 / 11 (64-bit) | Windows on ARM cũng chạy được (qua giả lập x64) |
| PowerShell 5.1+ | Có sẵn trong Windows, không cần cài thêm |
| Antigravity IDE | Để dùng panel **MoonAGY Studio** |
| Go 1.26+ | **Chỉ cần nếu bạn tự build lại** từ mã nguồn (xem mục 6) |

---

## 3. Cài bằng script (1 lệnh)

Giải nén `MoonAGY.zip`, rồi mở **PowerShell** tại thư mục vừa giải nén và chạy:

```powershell
powershell -ExecutionPolicy Bypass -File .\MoonAGY\install-windows.ps1
```

Script sẽ lần lượt:

1. Kiểm tra kiến trúc CPU.
2. Dùng binary có sẵn trong `bin\` và **kiểm tra SHA-256** trước khi cài (sai thì dừng, không cài).
3. Cài vào `%LOCALAPPDATA%\moonagy\bin\moonagy.exe`, tự dừng gateway cũ nếu đang chạy.
4. Thêm `%LOCALAPPDATA%\moonagy\bin` vào **PATH** (User).
5. Chạy `moonagy install --sync` → tạo file tự chạy khi khởi động tại
   `%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\moonagy.vbs`
   và khởi động gateway ngay (`127.0.0.1:24180`).
6. Chạy `moonagy install-plugin --source ...\source\gateway\plugin` → cài plugin **MoonAGY Studio**
   vào `%USERPROFILE%\.gemini\config\plugins\moonagy`.
7. Chạy `moonagy doctor` để kiểm tra.

Sau khi cài: vào Antigravity IDE nhấn **`Ctrl+Shift+P`** → **`Developer: Reload Window`** → **Enter**.

### Tuỳ chọn nâng cao

| Biến môi trường | Công dụng |
|---|---|
| `MOONAGY_BIN_DIR` | Đổi thư mục cài (mặc định `%LOCALAPPDATA%\moonagy\bin`) |
| `MOONAGY_SKIP_DOCTOR=1` | Bỏ qua bước kiểm tra cuối |
| `MOONAGY_SKIP_PLUGIN=1` | Không đụng vào plugin Antigravity đang cài |
| `MOONAGY_SKIP_CHECKSUM=1` | Bỏ qua kiểm tra SHA-256 (**không khuyến khích**) |
| `MOONAGY_BASE_URL` | Đổi URL tải binary dự phòng (khi thiếu `bin\`) |

```powershell
$env:MOONAGY_BIN_DIR = "$env:USERPROFILE\bin"
powershell -ExecutionPolicy Bypass -File .\MoonAGY\install-windows.ps1
```

---

## 4. Cài thủ công (nếu không muốn dùng script)

```powershell
# 1. Chọn binary
$Asset = "moonagy-windows-amd64.exe"

# 2. Kiểm tra checksum (phải khớp dòng trong bin\SHA256SUMS.txt)
Get-FileHash -Algorithm SHA256 .\MoonAGY\bin\$Asset

# 3. Cài
$BinDir = Join-Path $env:LOCALAPPDATA "moonagy\bin"
New-Item -ItemType Directory -Force -Path $BinDir | Out-Null
Copy-Item .\MoonAGY\bin\$Asset (Join-Path $BinDir "moonagy.exe") -Force

# 4. Cho PATH (mở terminal mới để có hiệu lực)
$BinDir | ForEach-Object {
  $p = [Environment]::GetEnvironmentVariable("Path", "User")
  if (($p -split ";") -notcontains $_) { [Environment]::SetEnvironmentVariable("Path", "$p;$_", "User") }
}

# 5. Tự chạy khi khởi động + tích hợp Antigravity
& "$BinDir\moonagy.exe" install --sync

# 6. Plugin MoonAGY Studio
& "$BinDir\moonagy.exe" install-plugin --source .\MoonAGY\source\gateway\plugin

# 7. Kiểm tra
& "$BinDir\moonagy.exe" doctor
```

---

## 5. Xác nhận đã chạy

```powershell
# Gateway trả lời không (phải ra JSON có "ok":true)
curl.exe -s http://127.0.0.1:24180/healthz

# Danh sách proxy (tab Proxy trong panel gọi đúng endpoint này)
curl.exe -s http://127.0.0.1:24180/api/v1/proxies

# Bác sĩ kiểm tra tổng thể
moonagy doctor
```

Cách dùng panel:

1. Mở **Antigravity** → panel **MoonAGY Studio** ở cột phải.
2. Tab **Connect**: thêm provider (Base URL + API key), hoặc **Detect local** cho Ollama / LM Studio.
3. Tab **Proxy** nếu cần: dán proxy, bấm **Test**, bật công tắc để định tuyến.
4. Bấm **Save & Apply**, rồi khởi động lại Antigravity một lần để model hiện trong picker.

---

## 6. Build lại từ mã nguồn (chỉ khi cần)

Dùng khi bạn muốn tự sửa code. Cần **Go 1.26+**.

Cài Go trên Windows (chọn 1 cách):

```powershell
# Cách 1: winget (nhanh nhất)
winget install --id GoLang.Go -e
```

Hoặc tải bộ cài MSI tại **https://go.dev/dl/** → chọn bản `go1.26.x.windows-amd64.msi` → chạy cài đặt.

Kiểm tra:

```powershell
go version        # phải ra go1.26 hoặc mới hơn
```

Build:

```powershell
cd .\MoonAGY\source\gateway

# 1. Đồng bộ plugin vào bản nhúng trong binary (BẮT BUỘC, nếu không binary sẽ thiếu bản vá UI)
Remove-Item -Recurse -Force .\internal\plugin\dist -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force .\internal\plugin\dist | Out-Null
Copy-Item -Recurse -Force .\plugin\* .\internal\plugin\dist\

# 2. Build
go build -trimpath -ldflags "-s -w" -o "$env:LOCALAPPDATA\moonagy\bin\moonagy.exe" .\cmd\moonagy
```

> Bước đồng bộ plugin phải chạy **trước** `go build`. Nó copy `plugin/` → `internal/plugin/dist/`,
> mà `internal/plugin/dist` chính là phần được **nhúng vào binary**. Bỏ bước này thì
> `moonagy install-plugin` sẽ cài ra bản plugin cũ, thiếu tab Proxy.
>
> Nếu bạn có `make` (Git Bash / MSYS2 / WSL) thì có thể dùng gọn hơn:
> `make sync-plugin && make build`.

---

## 7. Gỡ cài đặt

```powershell
moonagy uninstall              # gỡ file tự chạy + các mục MoonAGY trong settings.json
moonagy uninstall --purge      # gỡ luôn config, telemetry và plugin đã cài
```

---

## 8. Đường dẫn trên Windows

| Thành phần | Đường dẫn |
|---|---|
| Binary | `%LOCALAPPDATA%\moonagy\bin\moonagy.exe` |
| Config vault | `%APPDATA%\moonagy\config.json` |
| Telemetry | `%APPDATA%\moonagy\data\metrics.json` |
| File tự chạy khi khởi động | `%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\moonagy.vbs` |
| Plugin Antigravity | `%USERPROFILE%\.gemini\config\plugins\moonagy` |

---

## 9. Lỗi thường gặp

| Triệu chứng | Cách xử lý |
|---|---|
| `install-windows.ps1 cannot be loaded ... running scripts is disabled` | Đã có `-ExecutionPolicy Bypass` trong lệnh — chạy đúng lệnh ở mục 3 |
| `Checksum mismatch` | Tải lại gói; file binary đã hỏng hoặc bị sửa |
| `Access to the path ... denied` khi cài | Gateway đang chạy — script tự dừng rồi; nếu vẫn lỗi, mở Task Manager kết thúc `moonagy.exe` rồi chạy lại |
| Panel báo **Gateway offline** | Bấm nút **Start gateway** (bản vá này thêm nút đó), hoặc chạy `moonagy serve` |
| Tab Proxy trống | Panel phải được Antigravity nạp lại — tắt/mở lại Antigravity |
| Model không hiện trong picker | Khởi động lại Antigravity sau khi **Save & Apply** |
| `moonagy: command not found` | Mở terminal mới, hoặc kiểm tra `%LOCALAPPDATA%\moonagy\bin` có trong `PATH` |
| Plugin báo **request failed** / thư mục plugin bị trống sau khi cài | Chạy `powershell -ExecutionPolicy Bypass -File .\fix-plugin.ps1` (chép đè tại chỗ, **không xoá** thư mục), rồi **Reload Window** (`Ctrl+Shift+P`). Nếu báo `main.mjs` bị khoá: tắt hẳn Antigravity rồi chạy lại |

### Sửa plugin bị hỏng / bị xoá

Bản cũ của `install-plugin` gọi `RemoveAll` lên thư mục plugin trước khi chép; nếu Antigravity đang giữ file, nó xoá dở và làm plugin trống (panel báo **request failed**).

Cách sửa — chạy trong thư mục đã giải nén `MoonAGY\`:

```powershell
powershell -ExecutionPolicy Bypass -File .\fix-plugin.ps1
```

Script chỉ **chép đè** file lên thư mục plugin, không bao giờ xoá, nên chạy lại bao nhiêu lần cũng an toàn. Sau đó **Reload Window**.
