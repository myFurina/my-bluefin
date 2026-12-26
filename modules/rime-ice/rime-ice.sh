#!/usr/bin/env bash
set -euo pipefail

echo "=============================================================================="
echo "==> 启动官方雾凇拼音 (Rime-ICE) 模板集成模块 (rime-ice)..."
echo "=============================================================================="

CONFIG_JSON="${1:-"{}"}"
TARGET_DIR=$(echo "${CONFIG_JSON}" | jq -r 'try .target_dir // empty')
TARGET_DIR="${TARGET_DIR:-/usr/share/ublue-os/rime-ice}"
REPO_URL=$(echo "${CONFIG_JSON}" | jq -r 'try .repo_url // empty')
REPO_URL="${REPO_URL:-https://github.com/iDvel/rime-ice.git}"
SHIFT_R_ACTION=$(echo "${CONFIG_JSON}" | jq -r 'try .shift_r // empty')
SHIFT_R_ACTION="${SHIFT_R_ACTION:-commit_code}"

echo "==> 正在克隆官方雾凇拼音仓库 [${REPO_URL}]..."
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT
git clone --depth 1 "${REPO_URL}" "${TMP_DIR}"

# 清理仓库中与 Rime 运行无关的杂项文件，避免污染系统词库目录
rm -rf "${TMP_DIR}/.git" \
       "${TMP_DIR}/.github" \
       "${TMP_DIR}/others" \
       "${TMP_DIR}/LICENSE" \
       "${TMP_DIR}"/*.md \
       "${TMP_DIR}"/recipe.* \
       "${TMP_DIR}/squirrel.yaml" \
       "${TMP_DIR}/weasel.yaml"

mkdir -p "${TARGET_DIR}"
cp -rf "${TMP_DIR}"/* "${TARGET_DIR}/"

# 直接修改 default.yaml 默认配置，避免 default.custom.yaml 被用户目录同名文件整体遮蔽
echo "==> 正在修改 default.yaml 默认配置 (Shift_R: ${SHIFT_R_ACTION})..."
if [ ! -f "${TARGET_DIR}/default.yaml" ]; then
    echo "==> 错误: 未找到 ${TARGET_DIR}/default.yaml" >&2
    exit 1
fi
sed -i -E "s/^([[:space:]]*Shift_R:[[:space:]]*)[a-z_]+/\1${SHIFT_R_ACTION}/" "${TARGET_DIR}/default.yaml"
if ! grep -Eq "^[[:space:]]*Shift_R:[[:space:]]*${SHIFT_R_ACTION}([[:space:]]|#|$)" "${TARGET_DIR}/default.yaml"; then
    echo "==> 错误: 未能在 ${TARGET_DIR}/default.yaml 中写入 Shift_R: ${SHIFT_R_ACTION}" >&2
    exit 1
fi
rm -f "${TARGET_DIR}/default.custom.yaml"

chmod -R a+rX "${TARGET_DIR}"

echo "==> 雾凇拼音词库模板已成功预置至 ${TARGET_DIR}！"
echo "=============================================================================="
