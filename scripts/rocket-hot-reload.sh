#!/usr/bin/env bash
# Rocket Hot Reload helper for Android Compose projects opened in VSCodroid.
# No MCP components are installed or started by this script.
set -Eeuo pipefail
die() { printf 'rocket-hot-reload: ERROR: %s\n' "$*" >&2; exit 1; }
info() { printf 'rocket-hot-reload: %s\n' "$*"; }
need() { command -v "$1" >/dev/null 2>&1 || die "Required command not found: $1"; }
usage() {
  cat <<'USAGE'
Rocket Hot Reload : VSCodroid helper
Usage:
  rocket-hot-reload doctor [project-dir]
  rocket-hot-reload devices
  rocket-hot-reload pair HOST:PORT
  rocket-hot-reload connect HOST:PORT
  rocket-hot-reload hotswan-run [project-dir]
  rocket-hot-reload hotswan-reload [project-dir] [-- files...]
  rocket-hot-reload hotswan-watch [project-dir]
  rocket-hot-reload ytlog-run [project-dir] [gradle-task]
  rocket-hot-reload ytlog-reload [project-dir] [gradle-task]
Environment:
  ANDROID_SERIAL   Select a specific authorized ADB device.
  ADB              Override the adb executable path.
  HOTSWAN          Override the HotSwan CLI path/name.
Notes:
  Pair/connect use Android Wireless debugging pairing and connection ports.
  Configure the selected engine's Gradle plugin in the target project first.
  ytlog requires JDK 21, compileSdk 37+, Android API 30+, arm64-v8a.
USAGE
}
ACTION="${1:-}"
[[ -n "$ACTION" ]] || { usage; exit 2; }
shift || true
PROJECT="."
if [[ "${1:-}" != "" && "${1:-}" != "--" && "$ACTION" != "devices" && "$ACTION" != "pair" && "$ACTION" != "connect" ]]; then
  PROJECT="$1"; shift
fi
ADB_BIN="${ADB:-adb}"
HOTSWAN_BIN="${HOTSWAN:-hotswan}"
PROJECT="$(cd "$PROJECT" 2>/dev/null && pwd)" || die "Project directory does not exist."
GRADLEW="$PROJECT/gradlew"
select_device() {
  need "$ADB_BIN"
  local output count
  output="$("$ADB_BIN" devices)"
  if [[ -n "${ANDROID_SERIAL:-}" ]]; then
    grep -Fq "$ANDROID_SERIAL"$'\tdevice' <<<"$output" || die "ANDROID_SERIAL is not an authorized online device."
  else
    count="$(awk 'NR>1 && $2=="device" {n++} END {print n+0}' <<<"$output")"
    [[ "$count" -gt 0 ]] || die "No authorized ADB device. Enable Wireless debugging and pair/connect first."
    [[ "$count" -eq 1 ]] || die "Multiple devices connected. Set ANDROID_SERIAL to the desired serial."
    ANDROID_SERIAL="$(awk 'NR>1 && $2=="device" {print $1; exit}' <<<"$output")"
    export ANDROID_SERIAL
  fi
  info "Using ADB device: $ANDROID_SERIAL"
}
check_project() {
  [[ -f "$GRADLEW" ]] || die "No Gradle wrapper found at $GRADLEW."
  [[ -x "$GRADLEW" ]] || die "Gradle wrapper is not executable; run chmod +x gradlew."
}
case "$ACTION" in
  help|-h|--help) usage ;;
  devices) need "$ADB_BIN"; "$ADB_BIN" devices -l ;;
  pair) [[ $# -ge 1 ]] || die "Usage: pair HOST:PAIR_PORT"; need "$ADB_BIN"; "$ADB_BIN" pair "$1" ;;
  connect) [[ $# -ge 1 ]] || die "Usage: connect HOST:CONNECT_PORT"; need "$ADB_BIN"; "$ADB_BIN" connect "$1" ;;
  doctor)
    info "Host: $(uname -srm 2>/dev/null || echo unknown)"
    if command -v java >/dev/null 2>&1; then java -version 2>&1 | head -n 3; else info "Java not found"; fi
    if command -v "$ADB_BIN" >/dev/null 2>&1; then "$ADB_BIN" version; "$ADB_BIN" devices -l; else info "ADB not found: $ADB_BIN"; fi
    if command -v "$HOTSWAN_BIN" >/dev/null 2>&1; then "$HOTSWAN_BIN" --version || true; else info "HotSwan CLI not found: $HOTSWAN_BIN"; fi
    if [[ -f "$GRADLEW" ]]; then (cd "$PROJECT" && ./gradlew --version); else info "Gradle wrapper not found: $GRADLEW"; fi
    ;;
  hotswan-run|hotswan-reload|hotswan-watch)
    check_project; select_device; need "$HOTSWAN_BIN"
    case "$ACTION" in
      hotswan-run) "$HOTSWAN_BIN" run --project "$PROJECT" ;;
      hotswan-reload) [[ "${1:-}" != "--" ]] || shift; "$HOTSWAN_BIN" reload --project "$PROJECT" "$@" ;;
      hotswan-watch) "$HOTSWAN_BIN" watch --project "$PROJECT" ;;
    esac
    ;;
  ytlog-run|ytlog-reload)
    check_project; select_device
    TASK="${1:-}"
    if [[ "$ACTION" == "ytlog-run" ]]; then
      TASK="${TASK:-:app:hotRunDebug}"
      [[ "$TASK" == *hotRun* ]] || die "Expected a hotRun Gradle task."
      (cd "$PROJECT" && ANDROID_SERIAL="$ANDROID_SERIAL" ./gradlew "$TASK" --auto)
    else
      TASK="${TASK:-:app:reload}"
      [[ "$TASK" == *reload* ]] || die "Expected a reload Gradle task."
      (cd "$PROJECT" && ANDROID_SERIAL="$ANDROID_SERIAL" ./gradlew "$TASK")
    fi
    ;;
  *) usage; die "Unknown action: $ACTION" ;;
esac
