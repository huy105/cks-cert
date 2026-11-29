#!/usr/bin/env bash
# Runner cho bài tập CKS.
#   ./run.sh list                      # liệt kê bài
#   ./run.sh setup   <id|path>         # dựng đề trên cluster hiện có
#   ./run.sh verify  <id|path>         # chấm điểm (exit 0 = PASS)
#   ./run.sh cleanup <id|path>         # dọn
#   ./run.sh random  [domain-number]   # chọn ngẫu nhiên 1 bài và chạy setup
# <id> = tiền tố thư mục bài, vd: 1-03  (domain 1, bài 03)
set -uo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"

find_ex() {
  local q="$1"
  if [ -d "$q" ]; then echo "$q"; return; fi
  # id dạng D-NN -> thư mục D-domain-name/NN-name
  local d="${q%%-*}" n="${q#*-}"
  ls -d "$ROOT"/${d}-*/${n}-*/ 2>/dev/null | head -1
}

cmd="${1:-list}"; arg="${2:-}"
case "$cmd" in
  list)
    for e in "$ROOT"/[0-9]-*/[0-9][0-9]-*/; do
      d="$(basename "$(dirname "$e")")"; n="$(basename "$e")"
      printf '%s/%s\n' "$d" "$n"
    done ;;
  random)
    pool=("$ROOT"/${arg:-[0-9]}-*/[0-9][0-9]-*/)
    pick="${pool[RANDOM % ${#pool[@]}]}"
    echo ">>> Bài được chọn: $pick"; bash "$pick/setup.sh"; echo; cat "$pick/README.md" | sed '/<details>/,$d' ;;
  setup|verify|cleanup)
    ex="$(find_ex "$arg")"
    [ -n "$ex" ] || { echo "Không tìm thấy bài '$arg'"; exit 2; }
    [ -f "$ex/$cmd.sh" ] || { echo "Thiếu $cmd.sh trong $ex"; exit 2; }
    bash "$ex/$cmd.sh" ;;
  *) sed -n '2,9p' "$0"; exit 1 ;;
esac
