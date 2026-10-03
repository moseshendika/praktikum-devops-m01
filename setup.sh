#!/usr/bin/env bash
# setup.sh
# Otomasi Penyiapan & Verifikasi Aplikasi dengan Zero-Touch Verification
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$APP_DIR/lib/common.sh"

VENV_DIR="$APP_DIR/.venv"
DEFAULT_PORT=5000
CHECK_ONLY=0

if [[ "${1:-}" == "--check" ]]; then
  CHECK_ONLY=1
fi

log_info "=== [DevOps Zero-Touch Verification Setup] ==="

# 1. Memeriksa Prasyarat Lingkungan
log_info "[1/5] Memeriksa prasyarat..."
require_cmd python3
python3 -c 'import sys; sys.exit(0 if sys.version_info >= (3,10) else 1)' 2>/dev/null \
  || die "Dibutuhkan Python 3.10 atau versi yang lebih baru."
python3 -m venv --help >/dev/null 2>&1 || die "Modul python3-venv tidak tersedia."
require_cmd curl

# 2. Deteksi Port Bentrok & Alokasi Port Bebas
TARGET_PORT="${PORT:-$DEFAULT_PORT}"
if is_port_in_use "$TARGET_PORT"; then
  FREE_PORT=$(find_free_port "$TARGET_PORT")
  log_warn "Port $TARGET_PORT sedang terpakai. Dialihkan ke port bebas: $FREE_PORT"
  PORT="$FREE_PORT"
else
  PORT="$TARGET_PORT"
fi
log_info "Prasyarat sistem OK. Port yang digunakan: $PORT"

if [[ "$CHECK_ONLY" -eq 1 ]]; then
  log_info "[CHECK MODE] Seluruh prasyarat lingkungan valid dan siap."
  exit 0
fi

# 3. Menyiapkan Virtual Environment & Dependensi
log_info "[2/5] Menyiapkan virtual environment..."
if [[ ! -d "$VENV_DIR" ]]; then
  python3 -m venv "$VENV_DIR"
fi

# shellcheck source=/dev/null
source "$VENV_DIR/bin/activate"

log_info "[3/5] Memasang dependensi..."
pip install --quiet --upgrade pip
[[ -f "$APP_DIR/requirements.txt" ]] || die "requirements.txt tidak ditemukan."
pip install --quiet -r "$APP_DIR/requirements.txt"

# 4. Menjalankan Aplikasi
log_info "[4/5] Menjalankan aplikasi pada port $PORT..."
PORT="$PORT" python3 "$APP_DIR/src/app.py" &
APP_PID=$!
echo "$APP_PID" > "$APP_DIR/.app.pid"

cleanup() {
  rm -f "$APP_DIR/.app.pid"
  if [[ -n "${APP_PID:-}" ]] && kill -0 "$APP_PID" 2>/dev/null; then
    kill "$APP_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT

sleep 1

# 5. Smoke Test / Health Check (maks 5x, jeda 2 dtk)
log_info "[5/5] Melakukan health check (smoke test)..."
MAX_RETRIES=5
RETRY_INTERVAL=2
HEALTH_PASSED=0

for ((i=1; i<=MAX_RETRIES; i++)); do
  log_info "Percobaan $i/$MAX_RETRIES: Memeriksa http://127.0.0.1:$PORT/health ..."
  if curl -fsS "http://127.0.0.1:$PORT/health" >/dev/null 2>&1; then
    HEALTH_PASSED=1
    break
  fi
  sleep "$RETRY_INTERVAL"
done

if [[ "$HEALTH_PASSED" -eq 1 ]]; then
  log_info "SUKSES: Aplikasi berjalan lancar dan lulus health check (PID $APP_PID)."
else
  die "Aplikasi tidak merespons health check setelah $MAX_RETRIES percobaan."
fi

log_info "Aplikasi aktif. Tekan Ctrl+C untuk menghentikan."
wait "$APP_PID"
