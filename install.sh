#!/usr/bin/env bash
# AgentReminder-Update: 1
set -euo pipefail
umask 077

# Release policy. Keep this self-contained for older menus that download
# only install.sh and pass --ref SHA without a repository.
primary_repo=Teneva-ai/smartreminder
fallback_repo=popomars/agentreminder
fallback_branch=main
# This copy ships in the fallback repository. Its --ref-only entry point
# must resolve against the publisher, independently of future check priority.
publisher=$fallback_repo
repo=
ref=$fallback_branch
expected_version=
plist_hash=
update_digest=
update_chunks=
pinned=false
use_checkout=true
platform=$(uname -s)
pair=true
menu_bar=false
if [[ "$platform" == Darwin ]]; then menu_bar=true; fi
install_hooks=true
refresh_codex_hooks=false
init_tailnet=false
autostart=true
flash=false
board=
flash_port=
flash_baud=
lang=zh
agents=()
auto_workbuddy=false
say() { if [[ "$lang" == en ]]; then printf '%s\n' "$2"; else printf '%s\n' "$1"; fi; }
usage() {
  say '用法：bash install.sh [--agent codex|claude|dsh|workbuddy] [--ref REF] [--flash [--board waveshare-amoled-2.16|folotoy-passport] [--port DEVICE] [--baud RATE]] [--menu-bar|--no-menu-bar] [--skip-hooks] [--refresh-codex-hooks] [--no-pair] [--init-tailnet] [--no-autostart] [--lang zh|en]' \
      'Usage: bash install.sh [--agent codex|claude|dsh|workbuddy] [--ref REF] [--flash [--board waveshare-amoled-2.16|folotoy-passport] [--port DEVICE] [--baud RATE]] [--menu-bar|--no-menu-bar] [--skip-hooks] [--refresh-codex-hooks] [--no-pair] [--init-tailnet] [--no-autostart] [--lang zh|en]'
}
while (( $# )); do
  case "$1" in
    --agent)
      case "${2:-}" in codex|claude|dsh|workbuddy) agents+=("$2");; *) usage >&2; exit 2;; esac
      shift 2;;
    --repository)
      case "${2:-}" in "$primary_repo"|"$fallback_repo") repo=$2;; *) usage >&2; exit 2;; esac
      pinned=true; shift 2;;
    --expected-version) expected_version=${2:-}; pinned=true; shift 2;;
    --plist-sha256) plist_hash=${2:-}; pinned=true; shift 2;;
    --update-digest) update_digest=${2:-}; pinned=true; shift 2;;
    --update-chunks) update_chunks=${2:-}; pinned=true; shift 2;;
    --ref)
      if [[ ! ${2:-} =~ ^[A-Za-z0-9._/-]+$ || $2 == *..* || $2 == /* ]]; then usage >&2; exit 2; fi
      ref=$2; use_checkout=false
      shift 2;;
    --flash) flash=true; shift;;
    --board)
      case "${2:-}" in waveshare-amoled-2.16|folotoy-passport) board=$2;; *) usage >&2; exit 2;; esac
      shift 2;;
    --port) [[ -n ${2:-} ]] || { usage >&2; exit 2; }; flash_port=$2; shift 2;;
    --baud) [[ ${2:-} =~ ^[0-9]+$ ]] || { usage >&2; exit 2; }; flash_baud=$2; shift 2;;
    --lang) case "${2:-}" in zh|en) lang=$2;; *) usage >&2; exit 2;; esac; shift 2;;
    --menu-bar) menu_bar=true; shift;;
    --no-menu-bar) menu_bar=false; shift;;
    --skip-hooks) install_hooks=false; shift;;
    --refresh-codex-hooks) refresh_codex_hooks=true; shift;;
    --no-pair) pair=false; shift;;
    --init-tailnet) init_tailnet=true; shift;;
    --no-autostart) autostart=false; shift;;
    -h|--help) usage; exit 0;;
    *) usage >&2; exit 2;;
  esac
done

if "$pinned" && { "$use_checkout" || ! "$menu_bar" || [[ -z $repo || ! $ref =~ ^[a-f0-9]{40}$ ||
    ! $expected_version =~ ^[0-9]{1,9}\.[0-9]{1,9}\.[0-9]{1,9}$ || ! $plist_hash =~ ^[a-f0-9]{64}$ ]]; }; then
  usage >&2; exit 2
fi

repo=${repo:-$publisher}

case "$platform" in Darwin|Linux) ;; *) say '目前安装脚本支持 macOS 和 Linux。' 'The installer supports macOS and Linux.' >&2; exit 1;; esac
command -v node >/dev/null && node -e 'process.exit(+process.versions.node.split(".")[0] < 18 ? 1 : 0)' || {
  say '请先安装 Node.js 18 或更新版本。' 'Install Node.js 18 or newer first.' >&2
  exit 1
}
if "$menu_bar"; then
  if [[ "$platform" != Darwin ]] || (( $(sw_vers -productVersion | cut -d. -f1) < 13 )) ||
     ! xcrun --find swiftc >/dev/null 2>&1; then
    say '菜单栏应用需要 macOS 13 或更新版本及 Xcode 命令行工具。仅安装后台程序可加 --no-menu-bar。' \
        'The menu bar app requires macOS 13 or later and Xcode Command Line Tools. For a headless install, add --no-menu-bar.' >&2
    exit 1
  fi
fi
if "$init_tailnet" && ! "$menu_bar"; then
  say '--init-tailnet 需要 macOS 菜单栏应用。' '--init-tailnet requires the macOS menu bar app.' >&2
  exit 2
fi
if "$flash" || "$menu_bar"; then
  command -v python3 >/dev/null && python3 -c "import hashlib, venv" || { say '刷机需要 Python 3。' 'Flashing requires Python 3.' >&2; exit 1; }
fi
if ! "$flash" && [[ -n "$board$flash_port$flash_baud" ]]; then
  usage >&2
  exit 2
fi

# Native Claude Code installs here even before a shell has added it to PATH.
export PATH="$PATH:$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin"
if "$install_hooks" && (( ${#agents[@]} == 0 )); then
  if command -v codex >/dev/null || [[ -n ${CODEX_HOME:-} || -d "$HOME/.codex" ||
    -x "/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex" ||
    -x "$HOME/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex" ]]; then agents+=(codex); fi
  if command -v claude >/dev/null || [[ -n ${CLAUDE_CONFIG_DIR:-} || -d "$HOME/.claude" ]]; then agents+=(claude); fi
  if command -v dsh >/dev/null; then agents+=(dsh); fi
  if [[ -d "$HOME/.workbuddy" || -d /Applications/WorkBuddy.app || -d "$HOME/Applications/WorkBuddy.app" ]]; then
    auto_workbuddy=true
  fi
fi

install_dir="${AGENTREMINDER_HOME:-"$HOME/.agentreminder"}/app"
mkdir -p "$install_dir/host/tools" "$install_dir/integrations/dsh"
stage="$(mktemp -d "$install_dir/.install.XXXXXXXX")"
menu_stage=
# Restore the runtime as well as the bundle if activation fails. Keep
# the backup on disk if an I/O error prevents restoration.
replaced=()
cleanup() {
  local status=$? file
  trap - EXIT
  if (( status != 0 )); then
    for file in "${replaced[@]+"${replaced[@]}"}"; do
      if [[ -e "$stage/previous/$file" || -L "$stage/previous/$file" ]]; then
        mv -f "$stage/previous/$file" "$install_dir/$file"
      else
        rm -f "$install_dir/$file"
      fi
    done
  fi
  rm -rf "$stage"
  if [[ -n "$menu_stage" && ! -e "$menu_stage/previous.app" && ! -L "$menu_stage/previous.app" ]]; then
    rm -rf "$menu_stage"
  fi
  exit "$status"
}
trap cleanup EXIT
source_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
sha=
files=(uninstall.sh host/uninstall.js host/agentreminder.js host/bluetooth.js host/codex-approval-proxy.js host/codex-approval-cli host/open-codex.sh host/configure-codex-dock.js
  host/tools/hardware-check.js integrations/dsh/cordis.patch.yml)
add_firmware() {
  local firmware_id=$1
  shift
  local firmware_dir="firmware/release/$firmware_id"
  files+=("$firmware_dir/SHA256SUMS")
  local image
  for image in "$@"; do files+=("$firmware_dir/$image"); done
}
if "$flash" || "$menu_bar"; then
  files+=(flash.sh)
  if "$menu_bar" || [[ "$board" != folotoy-passport ]]; then
    add_firmware waveshare-amoled-2.16 bootloader.bin partitions.bin boot_app0.bin firmware.bin
  fi
  if "$menu_bar" || [[ "$board" == folotoy-passport ]]; then
    add_firmware folotoy-ai-passport AgentReminder-AI-Passport-app.bin AgentReminder-AI-Passport-full.bin
  fi
fi
if [[ "$board" == folotoy-passport ]]; then
  board_args=(--board "$board")
else
  # The default also works with flash.sh from older refs.
  board_args=()
fi
if [[ "$platform" == Darwin ]]; then
  files+=(host/bluetooth/agentreminder-bluetooth)
  mkdir -p "$install_dir/host/bluetooth"
fi
# The old and new menu both pass a full SHA. Only interactive branch/tag
# installs need to spend a REST request resolving a ref.
if ! "$use_checkout" || [[ ! -f "$source_dir/host/agentreminder.js" || "$source_dir" == "$install_dir" ]]; then
  options=(-q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 12 --max-time 120 --retry 2)
  sha=$ref
  if [[ ! $sha =~ ^[a-f0-9]{40}$ ]]; then
    sha=$(curl "${options[@]}" --max-redirs 0 -H 'Accept: application/vnd.github.sha' \
      "https://api.github.com/repos/$repo/commits/$ref")
    [[ $sha =~ ^[a-f0-9]{40}$ ]] || exit 1
  fi
  if [[ -n $update_digest || -n $update_chunks ]]; then
    # The menu verifies the signed manifest before invoking this script.
    [[ $update_digest =~ ^[a-f0-9]{64}$ && $update_chunks =~ ^[a-f0-9]{64}(,[a-f0-9]{64}){0,7}$ ]] || exit 2
    version=$expected_version
    digest=$update_digest
    IFS=, read -ra parts <<< "$update_chunks"
    : > "$stage/package.tar"
    for part in "${parts[@]}"; do
      verified=false
      for attempt in 1 2 3; do
        : > "$stage/part"
        if curl -q -fsSL --proto '=https' --max-redirs 0 --connect-timeout 15 --max-time 900 \
             --max-filesize 8388608 -o "$stage/part" "https://updates.teneva.ai/v1/objects/$part.bin" &&
           node -e 'const b=require("node:fs").readFileSync(process.argv[1]);
             process.exit(b.length > 0 && b.length <= 8388608 &&
               require("node:crypto").createHash("sha256").update(b).digest("hex") === process.argv[2] ? 0 : 1)' "$stage/part" "$part"; then
          verified=true
          break
        fi
        if (( attempt < 3 )); then sleep "$attempt"; fi
      done
      "$verified" || { echo 'Update chunk unavailable or corrupt.' >&2; exit 1; }
      cat "$stage/part" >> "$stage/package.tar"
    done
  else
    # Authenticate the package against the selected commit, independently
    # of the mutable Release assets. Never take a download URL from metadata.
    curl "${options[@]}" --max-redirs 0 --max-filesize 512 \
      "https://raw.githubusercontent.com/$repo/$sha/release-package.sha256" > "$stage/checksum"
    record=$(cat "$stage/checksum")
    pattern='^([0-9a-f]{64})  (AgentReminder-([0-9]{1,9}\.[0-9]{1,9}\.[0-9]{1,9})-([0-9a-f]{12})\.tar)$'
    if [[ ! $record =~ $pattern ]]; then echo 'Invalid release-package.sha256' >&2; exit 1; fi
    digest=${BASH_REMATCH[1]}
    asset=${BASH_REMATCH[2]}
    version=${BASH_REMATCH[3]}
    prefix=${BASH_REMATCH[4]}
    if [[ ${digest:0:12} != "$prefix" || ( -n "$expected_version" && $version != "$expected_version" ) ]]; then
      echo 'Inconsistent package version or digest.' >&2; exit 1
    fi
    expected_version=$version
    download_package() {
      local url=$1 output=$2 redirect
      # Release assets normally redirect to a signed GitHub CDN URL. Do not
      # follow arbitrary redirects or send any GitHub credentials.
      redirect=$(curl -q -fsS --proto '=https' --connect-timeout 12 --max-time 900 --retry 2 \
        --max-filesize 67108864 -o "$output" -w '%{redirect_url}' "$url") || return 1
      case "$redirect" in
        '') return 0;;
        https://release-assets.githubusercontent.com/*|https://objects.githubusercontent.com/*)
          curl "${options[@]}" --max-redirs 0 --max-filesize 67108864 --max-time 900 -o "$output" "$redirect";;
        *) return 1;;
      esac
    }
    if ! download_package "https://github.com/$repo/releases/download/v$version/$asset" "$stage/package.tar"; then
      say '完整安装包暂不可用，请稍后重试。' 'Release package unavailable. Please try again later.' >&2
      exit 1
    fi
  fi
  actual=$(node -e 'process.stdout.write(require("node:crypto").createHash("sha256")
    .update(require("node:fs").readFileSync(process.argv[1])).digest("hex"))' "$stage/package.tar")
  if [[ $actual != "$digest" ]]; then
    say '安装包 SHA-256 校验失败。' 'Release package SHA-256 mismatch.' >&2; exit 1
  fi
  source_dir="$stage/package"
  mkdir "$source_dir"
  # The builder emits regular files only. Reject links, devices and
  # non-relative paths before extracting into a private empty directory.
  tar -tvf "$stage/package.tar" | awk 'substr($0,1,1) != "-" {exit 1}'
  tar -tf "$stage/package.tar" | awk '!/^[A-Za-z0-9_-][A-Za-z0-9._\/-]*$/ || /(^|\/)\.\.(\/|$)/ || seen[$0]++ {exit 1}'
  tar -xf "$stage/package.tar" -C "$source_dir"
  cmp -s "${BASH_SOURCE[0]}" "$source_dir/install.sh" || { echo 'Installer mismatch.' >&2; exit 1; }
  grep -Fxq "const VERSION = '$version';" "$source_dir/host/agentreminder.js" || exit 1
fi
for file in "${files[@]}"; do
  mkdir -p "$stage/$(dirname "$file")"
  cp "$source_dir/$file" "$stage/$file"
done
# Fetch runtime modules only when the selected revision uses them.
for module in tailnet workbuddy codex-hooks wifi; do
  if grep -Fq "require('./$module')" "$stage/host/agentreminder.js"; then
    file="host/$module.js"
    cp "$source_dir/$file" "$stage/$file"
    node --check "$stage/$file"
    files+=("$file")
  fi
done
if "$auto_workbuddy" && [[ -f "$stage/host/workbuddy.js" ]]; then agents+=(workbuddy); fi
if "$install_hooks"; then
  for agent in "${agents[@]+"${agents[@]}"}"; do
    if [[ "$agent" == workbuddy && ! -f "$stage/host/workbuddy.js" ]]; then
      say '所选版本不支持 WorkBuddy。' 'The selected revision does not support WorkBuddy.' >&2
      exit 2
    fi
  done
  if (( ${#agents[@]} == 0 )); then
    say '未找到 agent。安装 agent 后可用 --agent 选项配置 hooks。' \
        'No agent detected. After installing one, rerun with the --agent option to configure hooks.' >&2
    if ! "$menu_bar"; then exit 1; fi
  fi
fi
if "$menu_bar"; then
  mkdir -p "$stage/menu-bar"
  for file in Main.swift Info.plist; do
    cp "$source_dir/host/menu-bar/$file" "$stage/menu-bar/$file"
  done
  if "$init_tailnet" && ! grep -Fq -- '--init-tailnet' "$stage/menu-bar/Main.swift"; then
    say '所选版本不支持 --init-tailnet。' 'The selected revision does not support --init-tailnet.' >&2
    exit 2
  fi
  menu_app=AgentReminder.app
  legacy_menu="$(cd "$install_dir" && pwd -P)/$menu_app"
  menu_path="$legacy_menu"
  if [[ -z ${AGENTREMINDER_HOME:-} ]]; then
    mkdir -p "$HOME/Applications"
    menu_path="$(cd "$HOME/Applications" && pwd -P)/$menu_app"
  fi
  if [[ -L "$menu_path" ]]; then
    node -e '
      const fs = require("node:fs"), path = require("node:path");
      const [link, expected] = process.argv.slice(1);
      const target = path.resolve(path.dirname(link), fs.readlinkSync(link));
      const canonical = path.join(fs.realpathSync(path.dirname(target)), path.basename(target));
      if (canonical !== expected) process.exit(1);
    ' "$menu_path" "$legacy_menu" 2>/dev/null || {
      say "已有其他应用程序链接：$menu_path" "Another app link already exists at $menu_path." >&2
      exit 1
    }
  elif [[ -e "$menu_path" ]]; then
    if [[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$menu_path/Contents/Info.plist" 2>/dev/null || true)" != io.github.popomars.agentreminder.menu ]] ||
       ! node -e 'const c = require(process.argv[1]); if (c.statePath !== process.argv[2]) process.exit(1)' \
         "$menu_path/Contents/Resources/Installation.json" "$(cd "$install_dir/.." && pwd -P)" 2>/dev/null; then
      say "已有其他应用程序：$menu_path" "Another app already exists at $menu_path." >&2
      exit 1
    fi
  fi
  # Verify the checked catalog and host before compiling or changing live files.
  staged_plist="$stage/menu-bar/Info.plist"
  if "$pinned"; then
    [[ "$(shasum -a 256 "$staged_plist" | cut -d' ' -f1)" == "$plist_hash" ]] || {
      echo 'Update catalog checksum mismatch.' >&2; exit 1
    }
  fi
  if [[ -n $sha ]]; then
    plutil -convert json -o "$stage/catalog.json" "$staged_plist"
    if [[ -f "$menu_path/Contents/Info.plist" ]]; then
      cp "$menu_path/Contents/Info.plist" "$stage/current.plist"
      plutil -convert json -o "$stage/current.json" "$stage/current.plist"
    fi
    node - "$stage" "$expected_version" "$pinned" <<'JS'
const fs = require('node:fs');
const [stage, expected, pinned] = process.argv.slice(2);
const next = require(stage + '/catalog.json');
const version = next.CFBundleShortVersionString;
const host = fs.readFileSync(stage + '/host/agentreminder.js', 'utf8');
if (next.CFBundleIdentifier !== 'io.github.popomars.agentreminder.menu' ||
    !/^\d{1,9}\.\d{1,9}\.\d{1,9}$/.test(version) || (expected && version !== expected) ||
    host.match(/^const VERSION = '([^']+)';$/m)?.[1] !== version) throw Error('Inconsistent release');
if (fs.existsSync(stage + '/current.json')) {
  const current = require(stage + '/current.json');
  const compare = (a, b) => a.localeCompare(b, 'en', { numeric: true });
  const delta = compare(version, current.CFBundleShortVersionString);
  const changes = Object.entries(current.AgentReminderFirmwareVersions || {}).map(([key, value]) =>
    compare(next.AgentReminderFirmwareVersions?.[key] || '0.0.0', value));
  if (delta < 0 || changes.some(n => n < 0) || (pinned === "true" && !delta && !changes.some(n => n > 0))) {
    throw Error('Refusing stale update or downgrade');
  }
}
JS
  fi
  # An ad hoc signature identifies a single build. Only reuse a developer
  # identity explicitly chosen for this app and verified against its leaf.
  signing_identity=${AGENTREMINDER_SIGN_IDENTITY:-}
  if [[ -z "$signing_identity" && -f "$menu_path/Contents/Resources/Installation.json" ]]; then
    signing_identity=$(node -e 'process.stdout.write(require(process.argv[1]).signingIdentity || "")' \
      "$menu_path/Contents/Resources/Installation.json")
    if [[ -n "$signing_identity" ]]; then
      [[ "$signing_identity" =~ ^[0-9a-fA-F]{40}$ ]] || exit 2
      codesign --verify --strict -R="certificate leaf = H\"$signing_identity\"" "$menu_path"
    fi
  fi
  if [[ -n "$signing_identity" && ! "$signing_identity" =~ ^[0-9a-fA-F]{40}$ ]]; then
    say '请用完整的 40 位代码签名证书指纹指定身份。' 'Specify a full 40-digit code signing certificate fingerprint.' >&2
    exit 2
  fi
  menu_contents="$stage/$menu_app/Contents"
  mkdir -p "$menu_contents/MacOS" "$menu_contents/Resources"
  cp "$stage/menu-bar/Info.plist" "$menu_contents/Info.plist"
  if grep -Fq 'AgentReminderLocalizedPrivacy' "$stage/menu-bar/Info.plist"; then
    for privacy_language in en zh-Hans; do
      privacy_file="host/menu-bar/$privacy_language.lproj/InfoPlist.strings"
      mkdir -p "$menu_contents/Resources/$privacy_language.lproj"
      cp "$source_dir/$privacy_file" "$menu_contents/Resources/$privacy_language.lproj/InfoPlist.strings"
    done
  fi
  menu_sources=("$stage/menu-bar/Main.swift")
  if grep -Fq 'UpdateCheck' "$stage/menu-bar/Main.swift"; then
    cp "$source_dir/host/menu-bar/UpdateCheck.swift" "$stage/menu-bar/UpdateCheck.swift"
    menu_sources+=("$stage/menu-bar/UpdateCheck.swift")
  fi
  if grep -Fq 'DeviceGuideController' "$stage/menu-bar/Main.swift"; then
    cp "$source_dir/host/menu-bar/DeviceSetup.swift" "$stage/menu-bar/DeviceSetup.swift"
    menu_sources+=("$stage/menu-bar/DeviceSetup.swift")
    for model in waveshare-amoled-2.16 folotoy-ai-passport; do
      cp "$stage/firmware/release/$model/SHA256SUMS" "$menu_contents/Resources/$model.sha256"
    done
  fi
  if grep -Fq 'WifiSettingsController' "$stage/menu-bar/Main.swift"; then
    cp "$source_dir/host/menu-bar/WiFiSettings.swift" "$stage/menu-bar/WiFiSettings.swift"
    menu_sources+=("$stage/menu-bar/WiFiSettings.swift")
  fi
  xcrun swiftc -O -parse-as-library -target "$(uname -m)-apple-macos13" -module-cache-path "$stage/swift-cache" \
    "${menu_sources[@]}" -o "$menu_contents/MacOS/AgentReminder"
  installed_revision="$sha"
  if [[ -z "$installed_revision" && -e "$source_dir/.git" ]] &&
     checkout_changes="$(git -C "$source_dir" status --porcelain 2>/dev/null)" &&
     [[ -z "$checkout_changes" ]]; then
    installed_revision="$(git -C "$source_dir" rev-parse HEAD 2>/dev/null || true)"
  fi
  node - "$(cd "$install_dir" && pwd -P)" "$lang" "$(command -v node)" "$(command -v python3)" "$installed_revision" "$signing_identity" "$repo" > "$menu_contents/Resources/Installation.json" <<'JS'
const path = require('node:path');
const [installDir, language, node, python, revision, signingIdentity, repository] = process.argv.slice(2);
console.log(JSON.stringify({
  node: path.resolve(node), python: path.resolve(python), statePath: path.resolve(installDir, '..'), language,
  ...(signingIdentity ? { signingIdentity } : {}),
  ...(/^[a-f0-9]{40}$/.test(revision) ? { revision, repository } : {}),
}));
JS
  codesign --sign "${signing_identity:--}" "$stage/$menu_app"
  if [[ -n "$signing_identity" ]]; then
    codesign --verify --strict -R="certificate leaf = H\"$signing_identity\"" "$stage/$menu_app"
  fi
  codesign --verify --strict "$stage/$menu_app"
fi
node --check "$stage/host/agentreminder.js"
node --check "$stage/host/uninstall.js"
node --check "$stage/host/bluetooth.js"
node --check "$stage/host/codex-approval-proxy.js"
node --check "$stage/host/configure-codex-dock.js"
node --check "$stage/host/tools/hardware-check.js"
if "$menu_bar"; then
  AGENTREMINDER_LANG="$lang" bash "$stage/flash.sh" --check --board waveshare-amoled-2.16
  AGENTREMINDER_LANG="$lang" bash "$stage/flash.sh" --check --board folotoy-passport
elif "$flash"; then
  AGENTREMINDER_LANG="$lang" bash "$stage/flash.sh" --check ${board_args[@]+"${board_args[@]}"}
fi
# An old menu may still have a checked result while another update compiles.
if [[ -f "$stage/current.plist" ]] && ! cmp -s "$stage/current.plist" "$menu_path/Contents/Info.plist"; then
  echo 'Installed version changed. Check for updates again.' >&2
  exit 1
fi
for file in "${files[@]}"; do
  mkdir -p "$install_dir/$(dirname "$file")"
  if [[ -e "$install_dir/$file" || -L "$install_dir/$file" ]]; then
    [[ -f "$install_dir/$file" ]] || exit 1
    mkdir -p "$stage/previous/$(dirname "$file")"
    cp -pP "$install_dir/$file" "$stage/previous/$file"
  fi
  replaced+=("$file")
  mv "$stage/$file" "$install_dir/$file"
done
chmod 700 "$install_dir/uninstall.sh" "$install_dir/host/codex-approval-cli" "$install_dir/host/open-codex.sh"
if [[ "$platform" == Darwin ]]; then chmod 700 "$install_dir/host/bluetooth/agentreminder-bluetooth"; fi

host="$install_dir/host/agentreminder.js"
if "$flash"; then
  set -- ${board_args[@]+"${board_args[@]}"}
  if [[ -n "$flash_port" ]]; then set -- "$@" --port "$flash_port"; fi
  if [[ -n "$flash_baud" ]]; then set -- "$@" --baud "$flash_baud"; fi
  AGENTREMINDER_LANG="$lang" bash "$install_dir/flash.sh" "$@"
fi

run_host() {
  if [[ "$lang" == en ]]; then
    local output
    if ! output="$(node "$host" "$@" 2>&1)"; then
      printf 'AgentReminder setup failed (%s).\n%s\n' "$1" "$output" >&2
      return 1
    fi
  else
    node "$host" "$@"
  fi
}

supports_codex_hook_status=false
if grep -Fq "case 'codex-hook-status':" "$host"; then supports_codex_hook_status=true; fi
if "$install_hooks"; then
  for agent in "${agents[@]}"; do
    if [[ "$agent" == codex ]] && "$supports_codex_hook_status"; then
      AGENTREMINDER_LANG="$lang" node "$host" install codex
    else
      run_host install "$agent"
    fi
  done
fi
if "$refresh_codex_hooks" && "$supports_codex_hook_status"; then
  AGENTREMINDER_LANG="$lang" node "$host" refresh-codex-hooks
fi
if "$pair" && ! "$menu_bar"; then
  run_host setup-usb
  if [[ "$lang" == en ]]; then echo 'Connect the board by USB. Follow the prompt on its screen to confirm.'; fi
fi

if "$menu_bar"; then
  menu_stage="$(mktemp -d "$(dirname "$menu_path")/.agentreminder-install.XXXXXXXX")"
  /usr/bin/ditto "$stage/$menu_app" "$menu_stage/$menu_app"
  codesign --verify --strict "$menu_stage/$menu_app"
  if [[ -e "$menu_path" || -L "$menu_path" ]]; then mv "$menu_path" "$menu_stage/previous.app"; fi
  if ! mv "$menu_stage/$menu_app" "$menu_path"; then
    if [[ -e "$menu_stage/previous.app" || -L "$menu_stage/previous.app" ]]; then
      mv "$menu_stage/previous.app" "$menu_path"
    fi
    exit 1
  fi
  launch_args=(--replace-existing)
  if "$autostart" && [[ -z ${AGENTREMINDER_HOME:-} ]]; then launch_args+=(--register-login); fi
  if "$pair"; then launch_args+=(--setup-usb); fi
  if "$init_tailnet"; then launch_args+=(--init-tailnet); fi
  if open -n "$menu_path" --args "${launch_args[@]}"; then
    rm -rf "$menu_stage/previous.app"
    say '请从菜单栏的 AgentReminder 铃铛开始配对或发送测试通知。' 'Open the AgentReminder bell in the menu bar to pair a device or send a test notification.'
    say "应用程序：$menu_path" "Application: $menu_path"
  else
    if [[ -e "$menu_stage/previous.app" || -L "$menu_stage/previous.app" ]]; then
      mv "$menu_path" "$menu_stage/failed.app"
      mv "$menu_stage/previous.app" "$menu_path"
      say '未能启动新版菜单栏应用，已恢复原应用。' \
          'The updated menu bar app could not start. The previous app was restored.' >&2
      exit 1
    fi
    say "未能自动启动菜单栏应用。登录 macOS 桌面后打开 $menu_path。" \
        "The menu bar app could not open automatically. After signing in to macOS, open $menu_path." >&2
    exit 1
  fi
fi

say "AgentReminder 已安装到 $install_dir" "AgentReminder is installed in $install_dir"
if ! "$menu_bar"; then
  say "查看连接状态：node \"$host\" status" "Check connection: node \"$host\" status"
  if ! "$pair"; then say "连接设备后配对：node \"$host\" pair" "Pair after connecting by USB: node \"$host\" pair"; fi
fi
say "卸载主机服务：bash \"$install_dir/uninstall.sh\"" "Uninstall: bash \"$install_dir/uninstall.sh\" --lang en"
if "$install_hooks"; then
  for agent in ${agents[@]+"${agents[@]}"}; do
    if [[ "$agent" == dsh ]]; then
      say "dsh 需安装 Claude Code hooks 桥接，并将示例合并到所用 profile：$install_dir/integrations/dsh/cordis.patch.yml" \
          "For dsh, install the Claude Code hooks bridge and merge this example into your profile: $install_dir/integrations/dsh/cordis.patch.yml"
    elif [[ "$agent" == codex ]]; then
      if command -v codex >/dev/null && ! codex --version >/dev/null 2>&1; then
        say '已写入 Codex hooks，但终端中的 codex 无法启动。请确认 codex --version 可运行。' \
            'Codex hooks are installed, but the terminal command could not start. Check that codex --version works.' >&2
      fi
      if ! "$supports_codex_hook_status"; then
        say '在 Codex CLI 重新打开会话，输入 /hooks，审核并信任 AgentReminder 的 PermissionRequest 和 Stop。' \
            'Open a new Codex CLI session. In /hooks, review and trust the AgentReminder PermissionRequest and Stop hooks.'
      fi
    elif [[ "$agent" == claude ]]; then
      say 'Claude Code hooks 已配置。重新打开 Claude Code 会话即可使用。' \
          'Claude Code hooks are installed. Open a new Claude Code session to use them.'
    elif [[ "$agent" == workbuddy ]]; then
      say '请重开 WorkBuddy，以加载任务完成通知。命令审批仍在 WorkBuddy 确认。' \
          'Reopen WorkBuddy to load completion notifications. Confirm command approvals in WorkBuddy.'
    fi
  done
fi
