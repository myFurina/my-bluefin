#!/usr/bin/env bash
# ==============================================================================
# Build-time Homebrew Tap pre-seeding into /usr/share/homebrew.tar.zst
#
# Scans /usr/share/ublue-os/homebrew/preinstall.d/*.Brewfile for declared taps
# and full-clones any missing taps into /usr/share/homebrew.tar.zst inside the
# CI runner (where GitHub connectivity is reliable).
#
# Full clones (not --depth=1) are required so Homebrew's Tap#install treats
# them as already tapped instead of running `git fetch --unshallow`.
# ==============================================================================
set -euo pipefail

BREW_TARBALL="${MY_BLUEFIN_BREW_TARBALL:-/usr/share/homebrew.tar.zst}"
PREINSTALL_DIR="${MY_BLUEFIN_PREINSTALL_DIR:-/usr/share/ublue-os/homebrew/preinstall.d}"

if [[ ! -f "${BREW_TARBALL}" ]]; then
    echo "==> 未检测到 ${BREW_TARBALL}，跳过构建期 Homebrew Tap 预置。"
    exit 0
fi

if [[ ! -d "${PREINSTALL_DIR}" ]]; then
    echo "==> 未检测到 ${PREINSTALL_DIR}，跳过构建期 Homebrew Tap 预置。"
    exit 0
fi

shopt -s nullglob
brewfiles=("${PREINSTALL_DIR}"/*.Brewfile)
shopt -u nullglob

if [[ ${#brewfiles[@]} -eq 0 ]]; then
    echo "==> ${PREINSTALL_DIR} 下无 Brewfile，跳过构建期 Homebrew Tap 预置。"
    exit 0
fi

# Collect unique tap -> clone URL pairs declared across all preinstall Brewfiles.
declare -A tap_urls=()
for bf in "${brewfiles[@]}"; do
    while IFS= read -r line || [[ -n "${line}" ]]; do
        if [[ "${line}" =~ ^[[:space:]]*tap[[:space:]]+[\"\']([A-Za-z0-9._-]+/[A-Za-z0-9._-]+)[\"\']([[:space:]]*,[[:space:]]*[\"\']([^\"\']+)[\"\'])? ]]; then
            tap_name="${BASH_REMATCH[1]}"
            custom_url="${BASH_REMATCH[3]:-}"
            owner="${tap_name%%/*}"
            repo="${tap_name#*/}"
            owner="${owner,,}"
            repo="${repo,,}"
            repo="${repo#homebrew-}"
            canonical_tap="${owner}/${repo}"
            clone_url="${custom_url:-https://github.com/${owner}/homebrew-${repo}}"
            tap_urls["${canonical_tap}"]="${clone_url}"
        fi
    done < "${bf}"
done

if [[ ${#tap_urls[@]} -eq 0 ]]; then
    echo "==> preinstall.d/*.Brewfile 未声明任何 Tap，跳过预置。"
    exit 0
fi

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR}"' EXIT

echo "==> 正在解包 ${BREW_TARBALL} 以预置上游/本地 Brewfile 所需的 Tap..."
tar -p --zstd -xf "${BREW_TARBALL}" -C "${WORK_DIR}"

TAPS_ROOT="${WORK_DIR}/home/linuxbrew/.linuxbrew/Homebrew/Library/Taps"
if [[ ! -d "${WORK_DIR}/home/linuxbrew/.linuxbrew/Homebrew" ]]; then
    echo "==> 警告: ${BREW_TARBALL} 内部目录结构与预期不符，保持原包不变。"
    exit 0
fi

mkdir -p "${TAPS_ROOT}"

clone_with_retries() {
    local url="$1"
    local dest="$2"
    local attempt
    for attempt in 1 2 3; do
        rm -rf "${dest}"
        if git clone --origin=origin --template= --config core.fsmonitor=false --quiet "${url}" "${dest}"; then
            return 0
        fi
        echo "==> 警告: 第 ${attempt} 次克隆 ${url} 失败，准备重试..." >&2
        sleep $((attempt * 2))
    done
    return 1
}

ADDED=0
for canonical_tap in $(printf '%s\n' "${!tap_urls[@]}" | sort); do
    owner="${canonical_tap%%/*}"
    repo="${canonical_tap#*/}"
    tap_dir="${TAPS_ROOT}/${owner}/homebrew-${repo}"
    clone_url="${tap_urls[${canonical_tap}]}"

    if [[ -d "${tap_dir}/.git" ]] && [[ "$(git -C "${tap_dir}" rev-parse --is-shallow-repository 2>/dev/null || echo true)" != "true" ]]; then
        echo "==> Tap ${canonical_tap} 已在 tarball 中完整存在，跳过。"
        continue
    fi

    echo "==> 正在完整克隆 Tap ${canonical_tap} (${clone_url})..."
    mkdir -p "${TAPS_ROOT}/${owner}"
    if clone_with_retries "${clone_url}" "${tap_dir}"; then
        [[ "$(id -u)" -eq 0 ]] && chown -R root:root "${tap_dir}"
        ADDED=$((ADDED + 1))
    else
        rm -rf "${tap_dir}"
        echo "==> 警告: 克隆 Tap ${canonical_tap} 失败，保留其余配置继续构建。" >&2
    fi
done

if [[ "${ADDED}" -eq 0 ]]; then
    echo "==> 没有新增预置 Tap，保留原始 ${BREW_TARBALL}。"
    exit 0
fi

TMP_TAR="${BREW_TARBALL}.tmp"
echo "==> 正在重新压缩 ${BREW_TARBALL} (新增 ${ADDED} 个 Tap)..."
tar -p -I 'zstd -T0' -cf "${TMP_TAR}" -C "${WORK_DIR}" home
chmod 644 "${TMP_TAR}"
mv -f "${TMP_TAR}" "${BREW_TARBALL}"
echo "==> 完成 Homebrew Tap 构建期预置！"
