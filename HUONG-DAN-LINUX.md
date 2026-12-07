# Cài MoonAGY trên Linux

> **Bản make lại (rebuild) của DS_Zeus**
> - Fork từ repo: **https://github.com/tatv-dev/MoonAGY.git**
> - Liên hệ / Contact: **https://discord.gg/bwZ5H67KSv**

Gói `MoonAGY.zip` đã bao gồm **binary Linux dựng sẵn** (amd64 + arm64),
**binary Windows** và **toàn bộ mã nguồn đã vá**.
Bạn **không cần cài Go** để dùng.

> Đây là bản tự dựng lấy từ mã nguồn của bạn, đã thêm **tab Proxy** và **nút Start gateway**.
> Binary chưa được ký số, không phải bản phát hành chính thức của tác giả.

---

## 1. Nội dung gói

```
MoonAGY/
├── install-linux.sh                      # script cài 1 lệnh cho Linux (khuyên dùng)
├── install-windows.ps1                   # script cài 1 lệnh cho Windows
├── HUONG-DAN-LINUX.md                    # tài liệu này
├── HUONG-DAN-WINDOWS.md                  # hướng dẫn cho Windows
├── NOTICE-DS-ZEUS.md                     # ghi nguồn (bản make lại của DS_Zeus)
├── bin/
│   ├── moonagy-linux-amd64               # binary cho Intel/AMD 64-bit
│   ├── moonagy-linux-arm64               # binary cho ARM 64-bit (Raspberry Pi 4/5, VPS ARM)
│   ├── moonagy-windows-amd64.exe         # binary cho Windows 64-bit
│   └── SHA256SUMS.txt                    # checksum để script tự kiểm tra
└── source/                               # mã nguồn đầy đủ (đã vá), để tham chiếu hoặc build lại
```

---

## 2. Kiểm tra kiến trúc CPU

```bash
uname -m
```

| Kết quả | Dùng binary |
|---|---|
| `x86_64` hoặc `amd64` | `moonagy-linux-amd64` |
| `aarch64` hoặc `arm64` | `moonagy-linux-arm64` |

Nếu ra thứ khác (ví dụ `armv7l`, `i686`) thì phải build từ mã nguồn — xem mục 6.

---

## 3. Cài bằng script (1 lệnh)

```bash
cd MoonAGY
chmod +x install-linux.sh bin/moonagy-linux-*
./install-linux.sh
```

Script sẽ lần lượt:

1. Chọn đúng binary theo CPU và **kiểm tra SHA-256** trước khi cài (sai thì dừng, không cài).
2. Cài vào `~/.local/bin/moonagy`.
3. Chạy `moonagy install` → tạo **systemd user service** tại
   `~/.config/systemd/user/moonagy.service`, `enable` + `restart`.
   Đồng thời tạo desktop hook và đồng bộ model vào Antigravity.
4. Cài/cập nhật plugin **MoonAGY Studio** vào `~/.gemini/config/plugins/moonagy`
   (nếu đã có plugin sẵn thì ghi đè tại chỗ, không xoá thư mục; thêm `MOONAGY_SKIP_PLUGIN=1` nếu muốn bỏ qua).
5. Chạy `moonagy doctor` để kiểm tra.

Cài vào chỗ khác thì đặt biến môi trường:

```bash
MOONAGY_BIN_DIR="$HOME/bin" ./install-linux.sh
```

---

## 4. Cài thủ công (nếu không muốn dùng script)

```bash
# 1. Chọn binary theo `uname -m`
ARCH=amd64                    # hoặc arm64

# 2. Kiểm tra checksum (gói có cả binary Windows nên sha256sum sẽ báo thiếu file .exe — bỏ qua, không sao)
cd MoonAGY/bin
awk '$2 !~ /\.exe$/ {print}' SHA256SUMS.txt > /tmp/sums.linux
sha256sum -c /tmp/sums.linux   # phải in ra "OK"

# 3. Cài
mkdir -p ~/.local/bin
install -m 755 moonagy-linux-$ARCH ~/.local/bin/moonagy

# 4. Cho PATH (mở terminal mới để có hiệu lực)
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc

# 5. Service nền + tích hợp Antigravity
~/.local/bin/moonagy install

# 6. Plugin MoonAGY Studio
~/.local/bin/moonagy install-plugin --source ~/MoonAGY/source/gateway/plugin
#    (hoặc chỉ `moonagy install-plugin` — plugin đã được nhúng sẵn trong binary)

# 7. Kiểm tra
~/.local/bin/moonagy doctor
```

---

## 5. Xác nhận đã chạy

```bash
# Service còn sống không
systemctl --user status moonagy.service

# Xem log
journalctl --user -u moonagy.service -n 50 --no-pager

# Gateway trả lời không (phải ra JSON có "ok":true)
curl -s http://127.0.0.1:24180/healthz

# Danh sách proxy (tab Proxy trong panel gọi đúng endpoint này)
curl -s http://127.0.0.1:24180/api/v1/proxies

# Bác sĩ kiểm tra tổng thể
moonagy doctor
```

Nếu `systemctl --user` báo `Failed to connect to bus` (thường gặp khi SSH vào VPS hoặc
trong container/WSL không có systemd), hãy bật lingering rồi thử lại:

```bash
loginctl enable-linger "$USER"
```

Không bật được thì cứ chạy tay, gateway vẫn hoạt động đầy đủ:

```bash
moonagy serve            # chạy nền ở foreground, Ctrl+C để dừng
nohup moonagy serve >~/moonagy.log 2>&1 &   # hoặc chạy nền
```

Cách dùng:

1. Mở **Antigravity** → panel **MoonAGY Studio** ở cột phải.
2. Sang tab **Connect**: thêm provider (Base URL + API key), hoặc **Detect local** cho Ollama / LM Studio.
3. Sang tab **Proxy** nếu cần: dán proxy, bấm **Test**, bật công tắc để định tuyến.
4. Bấm **Save & Apply**, sau đó khởi động lại Antigravity một lần để model hiện trong picker.

---

## 6. Build lại từ mã nguồn (chỉ khi cần)

Dùng khi CPU không thuộc amd64/arm64, hoặc bạn muốn tự sửa code.

```bash
# Cài Go 1.26+ (theo go.mod), tải tại https://go.dev/dl/
#   Ubuntu/Debian: sudo apt install golang-go   (kiểm tra đủ 1.26+)
#   Snap:         sudo snap install go --classic
#   Cách chắc chắn nhất: tải .tar.gz tại https://go.dev/dl/
#     sudo tar -C /usr/local -xzf go1.26.*.tar.gz
#     export PATH=$PATH:/usr/local/go/bin
go version

cd MoonAGY/source/gateway

# Đồng bộ plugin vào bản nhúng trong binary (BẮT BUỘC, nếu không binary sẽ thiếu bản vá UI)
make sync-plugin

# Build
go build -trimpath -ldflags="-s -w" -o moonagy ./cmd/moonagy
install -m 755 moonagy ~/.local/bin/moonagy
```

> `make sync-plugin` phải chạy trước `go build`. Nó copy `plugin/` → `internal/plugin/dist/`,
> mà `internal/plugin/dist` chính là phần được **nhúng vào binary**. Bỏ bước này thì
> `moonagy install-plugin` sẽ cài ra bản plugin cũ, thiếu tab Proxy.

Nếu không có `make`:

```bash
rm -rf internal/plugin/dist
mkdir -p internal/plugin/dist
cp -r plugin/. internal/plugin/dist/
go build -trimpath -ldflags="-s -w" -o moonagy ./cmd/moonagy
```

---

## 7. Gỡ cài đặt

```bash
# Gỡ service nền, desktop hook, và các mục MoonAGY trong settings.json
moonagy uninstall

# Gỡ luôn config, telemetry và plugin đã cài
moonagy uninstall --purge
```

---

## 8. Đường dẫn trên Linux

| Thành phần | Đường dẫn |
|---|---|
| Binary | `~/.local/bin/moonagy` |
| Config vault | `~/.config/moonagy/config.json` |
| Telemetry | `~/.config/moonagy/data/metrics.json` |
| systemd unit | `~/.config/systemd/user/moonagy.service` |
| Plugin Antigravity | `~/.gemini/config/plugins/moonagy` |
| Settings Antigravity CLI | `~/.gemini/antigravity-cli/settings.json` |

Đặt `MOONAGY_CONFIG_DIR` để đổi chỗ config & telemetry.

---

## 9. Lỗi thường gặp

| Triệu chứng | Cách xử lý |
|---|---|
| `install-linux.sh: Permission denied` | `chmod +x install-linux.sh bin/moonagy-linux-*` |
| `Checksum mismatch` | Tải lại gói; file binary đã hỏng hoặc bị sửa |
| `Failed to connect to bus` | `loginctl enable-linger "$USER"`, hoặc chạy `moonagy serve` |
| Panel báo **Gateway offline** | Bấm nút **Start gateway** (bản vá này thêm nút đó), hoặc `moonagy serve` |
| Tab Proxy trống | Panel phải được Antigravity nạp lại — tắt/mở lại Antigravity |
| Model không hiện trong picker | Khởi động lại Antigravity sau khi **Save & Apply** |
| `moonagy: command not found` | Mở terminal mới, hoặc kiểm tra `~/.local/bin` có trong `PATH` |
| Plugin báo **request failed** / thư mục plugin bị trống sau khi cài | Chạy `./fix-plugin.sh` (chép đè tại chỗ, **không xoá** thư mục), rồi reload Antigravity. Nếu báo `main.mjs` bị khoá: tắt hẳn Antigravity rồi chạy lại |

### Sửa plugin bị hỏng / bị xoá

Bản cũ của `install-plugin` gọi `RemoveAll` lên thư mục plugin trước khi chép; nếu Antigravity đang giữ file, nó xoá dở và làm plugin trống (panel báo **request failed**).

Cách sửa — chạy trong thư mục đã giải nén `MoonAGY/`:

```bash
chmod +x fix-plugin.sh
./fix-plugin.sh
```

Script chỉ **chép đè** file lên thư mục plugin, không bao giờ xoá, nên chạy lại bao nhiêu lần cũng an toàn. Sau đó reload Antigravity.
