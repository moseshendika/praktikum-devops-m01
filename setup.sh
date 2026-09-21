#!/usr/bin/env bash
# setup.sh
# Otomasi Penyiapan & Verifikasi Aplikasi dengan Zero-Touch Verification
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VENV_DIR="$APP_DIR/.venv"
DEFAULT_PORT=5000
CHECK_ONLY=0

# Parsing Argumen
if [[ "${1:-}" == "--check" ]]; then
  CHECK_ONLY=1
fi

# Fungsi memeriksa apakah port sedang terpakai
is_port_in_use() {
  local p="$1"
  python3 -c "import socket, sys; s = socket.socket(); s.settimeout(1); sys.exit(0 if s.connect_ex(('127.0.0.1', int(sys.argv[1]))) == 0 else 1)" "$p" 2>/dev/null
}

# Fungsi mencari port bebas berikutnya
find_free_port() {
  local start_port="$1"
  local port="$start_port"
  while is_port_in_use "$port"; do
    port=$((port + 1))
  done
  echo "$port"
}

echo "=== [DevOps Zero-Touch Verification Setup] ==="

# 1. Memeriksa Prasyarat Lingkungan
echo "[1/5] Memeriksa prasyarat..."

if ! command -v python3 >/dev/null 2>&1; then
  echo "GAGAL: python3 tidak ditemukan di sistem."
  exit 1
fi

if ! python3 -c 'import sys; sys.exit(0 if sys.version_info >= (3,10) else 1)' 2>/dev/null; then
  echo "GAGAL: Dibutuhkan Python 3.10 atau versi yang lebih baru."
  exit 1
fi

if ! python3 -m venv --help >/dev/null 2>&1; then
  echo "GAGAL: Modul python3-venv tidak tersedia."
  exit 1
fi

if ! command -v curl >/dev/null 2>&1; then
  echo "GAGAL: curl tidak ditemukan."
  exit 1
fi

# 2. Deteksi Port Bentrok & Alokasi Port Bebas
TARGET_PORT="${PORT:-$DEFAULT_PORT}"
if is_port_in_use "$TARGET_PORT"; then
  FREE_PORT=$(find_free_port "$TARGET_PORT")
  echo "PERINGATAN: Port $TARGET_PORT sedang terpakai."
  echo "Otomatis mengalihkan ke port bebas: $FREE_PORT"
  PORT="$FREE_PORT"
else
  PORT="$TARGET_PORT"
fi

echo "Prasyarat sistem OK. Port yang digunakan: $PORT"

# Jika mode --check aktif, keluar dengan kode 0 tanpa menjalankan aplikasi
if [[ "$CHECK_ONLY" -eq 1 ]]; then
  echo "[CHECK MODE] Seluruh prasyarat lingkungan valid dan siap."
  exit 0
fi

# 3. Menyiapkan Virtual Environment & Dependensi
echo "[2/5] Menyiapkan virtual environment..."
if [[ ! -d "$VENV_DIR" ]]; then
  python3 -m venv "$VENV_DIR"
fi

# shellcheck source=/dev/null
source "$VENV_DIR/bin/activate"

echo "[3/5] Memasang dependensi..."
pip install --quiet --upgrade pip
if [[ -f "$APP_DIR/requirements.txt" ]]; then
  pip install --quiet -r "$APP_DIR/requirements.txt"
else
  echo "GAGAL: requirements.txt tidak ditemukan."
  exit 1
fi

# 4. Menjalankan Aplikasi
echo "[4/5] Menjalankan aplikasi pada port $PORT..."
PORT="$PORT" python3 "$APP_DIR/src/app.py" &
APP_PID=$!

echo "$APP_PID" > "$APP_DIR/.app.pid"

cleanup() {
  if [[ -n "${APP_DIR:-}" && -f "$APP_DIR/.app.pid" ]]; then
    rm -f "$APP_DIR/.app.pid"
  fi
  if [[ -n "${APP_PID:-}" ]] && kill -0 "$APP_PID" 2>/dev/null; then
    kill "$APP_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT

sleep 1

# 5. Smoke Test / Health Check dengan Retry Mechanism (Maks 5x, Jeda 2 dtk)
echo "[5/5] Melakukan health check (smoke test)..."
MAX_RETRIES=5
RETRY_INTERVAL=2
HEALTH_PASSED=0

for ((i=1; i<=MAX_RETRIES; i++)); do
  echo "Percobaan $i/$MAX_RETRIES: Memeriksa http://127.0.0.1:$PORT/health ..."
  if curl -fsS "http://127.0.0.1:$PORT/health" >/dev/null 2>&1; then
    HEALTH_PASSED=1
    break
  fi
  sleep "$RETRY_INTERVAL"
done

if [[ "$HEALTH_PASSED" -eq 1 ]]; then
  echo "SUKSES: Aplikasi berjalan lancar dan lulus health check (PID $APP_PID)."
else
  echo "GAGAL: Aplikasi tidak merespons health check setelah $MAX_RETRIES percobaan."
  exit 1
fi

echo "Aplikasi aktif. Tekan Ctrl+C untuk menghentikan."
wait "$APP_PID"
