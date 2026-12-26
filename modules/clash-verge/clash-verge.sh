#!/usr/bin/env bash
set -euo pipefail

echo "=============================================================================="
echo "==> 启动 Clash Verge Rev 安装模块 (clash-verge)..."
echo "=============================================================================="

CONFIG_JSON="${1:-"{}"}"
REPO=$(echo "${CONFIG_JSON}" | jq -r 'try .repo // empty')
REPO="${REPO:-clash-verge-rev/clash-verge-rev}"

echo "==> 正在解析 GitHub [${REPO}] 最新发布版本..."
RELEASE_JSON=$(curl -sfSL --connect-timeout 15 --retry 3 \
    -H "Accept: application/vnd.github+json" \
    "https://api.github.com/repos/${REPO}/releases/latest" || true)
CLASH_RPM=$(printf '%s' "${RELEASE_JSON}" \
    | jq -r '.assets[]?.browser_download_url // empty | select(test("\\.x86_64\\.rpm$"))' \
    | head -n 1 || true)

if [ -z "${CLASH_RPM}" ]; then
    FINAL_URL=$(curl -sfSL --connect-timeout 15 --retry 3 -o /dev/null -w '%{url_effective}' "https://github.com/${REPO}/releases/latest" || true)
    TAG="${FINAL_URL##*/}"
    VER="${TAG#v}"

    if [ -z "${FINAL_URL}" ] || [ "${TAG}" = "latest" ] || [ -z "${VER}" ]; then
        echo "==> 错误: 无法解析 Clash Verge 最新发布版本，请检查网络或 GitHub 状态。"
        exit 1
    fi
    ASSET_PATH=$(curl -sfSL --connect-timeout 15 --retry 3 \
        "https://github.com/${REPO}/releases/expanded_assets/${TAG}" \
        | grep -oE 'href="[^"]*\.x86_64\.rpm"' \
        | head -n 1 \
        | cut -d'"' -f2 || true)
    if [ -n "${ASSET_PATH}" ]; then
        case "${ASSET_PATH}" in
            http://*|https://*) CLASH_RPM="${ASSET_PATH}" ;;
            /*) CLASH_RPM="https://github.com${ASSET_PATH}" ;;
            *) CLASH_RPM="https://github.com/${ASSET_PATH}" ;;
        esac
    else
        CLASH_RPM="https://github.com/${REPO}/releases/download/${TAG}/Clash.Verge-${VER}-1.x86_64.rpm"
    fi
fi

echo "==> 检测到最新安装包: ${CLASH_RPM}"
VER="${VER:-$(basename "${CLASH_RPM}")}"
dnf install -y "${CLASH_RPM}"
dnf clean all

echo "==> Clash Verge Rev [${VER}] 安装完成！"
echo "=============================================================================="
