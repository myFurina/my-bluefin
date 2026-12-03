#!/usr/bin/env bash
set -euo pipefail

echo "=============================================================================="
echo "==> 启动 Google 官方 Android CLI 部署模块 (android-cli)..."
echo "=============================================================================="

CONFIG_JSON="${1:-"{}"}"
TARGET_DIR=$(echo "${CONFIG_JSON}" | jq -r 'try .target_dir // empty')
TARGET_DIR="${TARGET_DIR:-/usr/bin}"

ARCH="$(uname -m)"
case "${ARCH}" in
    x86_64)  URL_OS="linux_x86_64" ;;
    aarch64) URL_OS="linux_arm64" ;;
    *)
        echo "==> 错误: 不支持的 CPU 架构: ${ARCH}" >&2
        exit 1
        ;;
esac

DOWNLOAD_URL="https://dl.google.com/android/cli/latest/${URL_OS}/android"
echo "==> 正在下载 Android CLI (${URL_OS}): ${DOWNLOAD_URL}"

WORK_TMP="$(mktemp -d)"
trap 'rm -rf "${WORK_TMP}"' EXIT
BIN_TMP="${WORK_TMP}/android"

curl -fsSL --connect-timeout 15 --retry 3 "${DOWNLOAD_URL}" -o "${BIN_TMP}"

if [ ! -s "${BIN_TMP}" ] || ! head -c 4 "${BIN_TMP}" | od -An -tx1 | tr -d ' \n' | grep -qx '7f454c46'; then
    echo "==> 错误: 下载产物不是有效的 ELF 二进制文件！" >&2
    exit 1
fi

install -D -m 0755 "${BIN_TMP}" "${TARGET_DIR}/android"

echo "==> Android CLI 已成功部署至 ${TARGET_DIR}/android！"
echo "=============================================================================="
