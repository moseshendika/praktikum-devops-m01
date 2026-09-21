#!/usr/bin/env bash
# teardown.sh
# Penghentian aplikasi & pembersihan lingkungan secara aman
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VENV_DIR="$APP_DIR/.venv"
PID_FILE="$APP_DIR/.app.pid"

echo "=== [DevOps Teardown & Cleanup] ==="

# 1. Menghentikan Aplikasi Jika Sedang Berjalan
if [[ -f "$PID_FILE" ]]; then
  PID=$(cat "$PID_FILE")
  if [[ -n "$PID" ]] && kill -0 "$PID" 2>/dev/null; then
    echo "Menghentikan proses aplikasi (PID $PID)..."
    kill "$PID" 2>/dev/null || true
    sleep 1
    if kill -0 "$PID" 2>/dev/null; then
      kill -9 "$PID" 2>/dev/null || true
    fi
    echo "Aplikasi berhasil dihentikan."
  fi
  rm -f "$PID_FILE"
else
  echo "Tidak ditemukan berkas PID. Memeriksa proses aplikasi..."
  if pgrep -f "$APP_DIR/src/app.py" >/dev/null 2>&1; then
    echo "Menghentikan proses app.py yang terdeteksi..."
    pkill -f "$APP_DIR/src/app.py" 2>/dev/null || true
  else
    echo "Tidak ada proses aplikasi yang sedang berjalan."
  fi
fi

# 2. Pembersihan .venv dengan Validasi Path Sesuai Ketentuan
echo "Memeriksa direktori virtual environment untuk dibersihkan..."

if [[ -z "$VENV_DIR" ]]; then
  echo "ERROR: Variabel VENV_DIR kosong. Penghapusan dibatalkan!"
  exit 1
fi

if [[ "$VENV_DIR" == "/" || "$VENV_DIR" == "$HOME" || "$VENV_DIR" == "/root" ]]; then
  echo "ERROR: Path VENV_DIR berbahaya ($VENV_DIR). Penghapusan dibatalkan!"
  exit 1
fi

if [[ ! -d "$VENV_DIR" ]]; then
  echo "Direktori .venv tidak ditemukan. Tidak ada yang perlu dibersihkan."
  exit 0
fi

if [[ "$VENV_DIR" == "$APP_DIR/.venv" ]] && [[ -f "$VENV_DIR/pyvenv.cfg" ]]; then
  echo "Validasi path sukses ($VENV_DIR). Menghapus .venv..."
  rm -rf "$VENV_DIR"
  echo "Virtual environment (.venv) berhasil dibersihkan."
else
  echo "ERROR: Validasi direktori .venv gagal ($VENV_DIR). Penghapusan dibatalkan!"
  exit 1
fi

echo "Teardown selesai dengan sukses."
