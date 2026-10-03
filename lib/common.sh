#!/usr/bin/env bash
# lib/common.sh - fungsi bersama untuk seluruh skrip proyek
LOG_FILE="${LOG_FILE:-/tmp/sentra-deploy.log}"
_ts() { date '+%Y-%m-%dT%H:%M:%S%z'; }
log_info() { printf '%s [INFO ] %s\n' "$(_ts)" "$*" | tee -a "$LOG_FILE" >&2; }
log_warn() { printf '%s [WARN ] %s\n' "$(_ts)" "$*" | tee -a "$LOG_FILE" >&2; }
log_error(){ printf '%s [ERROR] %s\n' "$(_ts)" "$*" | tee -a "$LOG_FILE" >&2; }
die() { log_error "$*"; exit 1; }
require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "perkakas wajib tidak ditemukan: $1"
}
port_is_free() {
  ! ss -ltn "sport = :$1" 2>/dev/null | grep -q LISTEN
}
is_port_in_use() {
  local p="$1"
  python3 -c "import socket, sys; s = socket.socket(); s.settimeout(1); sys.exit(0 if s.connect_ex(('127.0.0.1', int(sys.argv[1]))) == 0 else 1)" "$p" 2>/dev/null
}
find_free_port() {
  local port="$1"
  while is_port_in_use "$port"; do
    port=$((port + 1))
  done
  echo "$port"
}
