#!/usr/bin/env bash
set -euo pipefail

echo "=============================================================================="
echo "==> 启动 dae 安装模块 (dae)..."
echo "=============================================================================="

CONFIG_JSON="${1:-"{}"}"
REPO=$(echo "${CONFIG_JSON}" | jq -r 'try .repo // empty')
REPO="${REPO:-daeuniverse/dae}"

echo "==> 正在解析 GitHub [${REPO}] 最新发布版本..."
DAE_RPM=$(curl -sfSL --connect-timeout 15 --retry 3 "https://api.github.com/repos/${REPO}/releases/latest" \
    | grep -oE '"browser_download_url":[[:space:]]*"[^"]*x86_64\.rpm"' \
    | head -n 1 \
    | cut -d'"' -f4 || true)

if [ -z "${DAE_RPM}" ]; then
    FINAL_URL=$(curl -sfSL --connect-timeout 15 --retry 3 -o /dev/null -w '%{url_effective}' "https://github.com/${REPO}/releases/latest" || true)
    TAG="${FINAL_URL##*/}"

    if [ -z "${FINAL_URL}" ] || [ "${TAG}" = "latest" ] || [ -z "${TAG}" ]; then
        echo "==> 错误: 无法解析 dae 最新发布版本，请检查网络或 GitHub 状态。"
        exit 1
    fi
    DAE_RPM="https://github.com/${REPO}/releases/download/${TAG}/dae-linux-x86_64.rpm"
fi

echo "==> 检测到最新安装包: ${DAE_RPM}"
dnf install -y "${DAE_RPM}"
dnf clean all

echo "==> dae 安装完成！(服务默认不自启，配置 /etc/dae/config.dae 后执行 sudo systemctl enable --now dae)"
echo "=============================================================================="
