#!/usr/bin/env bash
# ==============================================================================
# My-Bluefin VS Code 扩展用户空间增量静默安装钩子
# - 纯后台异步执行：零阻塞用户桌面登录
# - 增量差分防复活：已推介过的扩展若被用户手动卸载，绝不重新强装
# ==============================================================================

[ "$(id -u)" -lt 1000 ] && exit 0
[ "${XDG_SESSION_CLASS:-}" = "greeter" ] && exit 0
case "${USER:-$(id -u -n 2>/dev/null || true)}" in
    gdm|gdm-*|gnome-initial-setup) exit 0 ;;
esac
case "${HOME:-}" in
    /run/gdm/home/*) exit 0 ;;
esac

EXT_LIST="/usr/share/ublue-os/vscode/extensions.list"
PROVISIONED_FILE="$HOME/.local/state/vscode-provisioned.list"
LOG_FILE="$HOME/.local/state/vscode-setup.log"

# 1. 基础环境核验
if [ ! -f "${EXT_LIST}" ] || ! command -v code >/dev/null 2>&1; then
    exit 0
fi

mkdir -p "$HOME/.local/state"
touch "${PROVISIONED_FILE}"

# 2. 超轻量前置检查（纯文本对比，不拉起任何外部进程，耗时 < 1ms）
# 若系统预置清单中的所有扩展已在用户的历史清单中，毫秒级直接退出，彻底消除 Electron CLI 进程开销
all_provisioned=true
while IFS= read -r ext || [ -n "${ext}" ]; do
    [[ -z "${ext}" || "${ext}" =~ ^[[:space:]]*# ]] && continue
    ext_clean=$(echo "${ext}" | tr -d '[:space:]')
    if ! grep -Fxq "${ext_clean}" "${PROVISIONED_FILE}" 2>/dev/null; then
        all_provisioned=false
        break
    fi
done < "${EXT_LIST}"

if [ "${all_provisioned}" = "true" ]; then
    exit 0
fi

# 3. 仅在确实存在未记录的新扩展时，才拉起 VS Code 查询当前实际已装扩展（统一转小写比对，避免大小写差异）
installed_exts=$(code --list-extensions 2>/dev/null | tr '[:upper:]' '[:lower:]' || true)

# 4. 自动同步：若扩展实际上已经在 VS Code 中，直接同步记录到已推介清单，杜绝重复弹窗
if [ -n "${installed_exts}" ]; then
    while IFS= read -r ext || [ -n "${ext}" ]; do
        [[ -z "${ext}" || "${ext}" =~ ^[[:space:]]*# ]] && continue
        ext_clean=$(echo "${ext}" | tr -d '[:space:]')
        ext_lower=$(echo "${ext_clean}" | tr '[:upper:]' '[:lower:]')

        if echo "${installed_exts}" | grep -Fxq "${ext_lower}"; then
            if ! grep -Fxq "${ext_clean}" "${PROVISIONED_FILE}" 2>/dev/null; then
                echo "${ext_clean}" >> "${PROVISIONED_FILE}"
            fi
        fi
    done < "${EXT_LIST}"
fi

# 5. 计算真正需要增量安装的扩展（排除历史已推介 与 实际已安装的项目）
pending_extensions=()
while IFS= read -r ext || [ -n "${ext}" ]; do
    [[ -z "${ext}" || "${ext}" =~ ^[[:space:]]*# ]] && continue
    ext_clean=$(echo "${ext}" | tr -d '[:space:]')
    ext_lower=$(echo "${ext_clean}" | tr '[:upper:]' '[:lower:]')

    # 若已在推介清单中，跳过
    if grep -Fxq "${ext_clean}" "${PROVISIONED_FILE}" 2>/dev/null; then
        continue
    fi

    # 若实际已安装在 VS Code 中，补齐记录并跳过
    if [ -n "${installed_exts}" ] && echo "${installed_exts}" | grep -Fxq "${ext_lower}"; then
        echo "${ext_clean}" >> "${PROVISIONED_FILE}"
        continue
    fi

    pending_extensions+=("${ext_clean}")
done < "${EXT_LIST}"

# 若无待处理扩展，毫秒级直接退出（绝不弹窗、绝不打扰用户）
if [ ${#pending_extensions[@]} -eq 0 ]; then
    exit 0
fi

# 6. 通过 systemd-run 启动独立瞬态用户服务异步静默安装（符合 systemd CGroup 规范，完全不阻塞桌面登录）
if [ -z "${MY_BLUEFIN_BG_WORKER:-}" ] && command -v systemd-run >/dev/null 2>&1; then
    if systemd-run --user --no-block --collect --unit=my-bluefin-vscode-setup \
        --setenv=MY_BLUEFIN_BG_WORKER=1 "$0" >/dev/null 2>&1; then
        exit 0
    fi
fi

run_vscode_worker() {
    LOCK_FILE="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/my-bluefin-vscode-${UID}.lock"
    exec 202>"${LOCK_FILE}"
    if ! flock -n 202; then
        exit 0
    fi

    # 等待桌面网络就绪
    sleep 5

    echo "==> [$(date '+%Y-%m-%d %H:%M:%S')] 开始增量安装 VS Code 扩展: ${pending_extensions[*]}" >> "${LOG_FILE}"

    success_count=0
    for ext in "${pending_extensions[@]}"; do
        echo "--> 正在安装: ${ext}..." >> "${LOG_FILE}"
        ext_lower=$(echo "${ext}" | tr '[:upper:]' '[:lower:]')

        # 优先使用镜像预置的离线 .vsix 安装包（零网络依赖，秒装就绪）
        local_vsix="/usr/share/ublue-os/vscode/extensions/${ext}.vsix"
        if [ -f "${local_vsix}" ]; then
            echo "    发现本地离线安装包: ${local_vsix}" >> "${LOG_FILE}"
            target_install="${local_vsix}"
        else
            target_install="${ext}"
        fi

        # 若本地 Clash 代理端口可用，自动附加代理参数加速网络下载兜底
        extra_args=()
        if [ "${target_install}" = "${ext}" ] && curl -s --connect-timeout 1 http://127.0.0.1:7897 >/dev/null 2>&1; then
            extra_args+=("--proxy-server=http://127.0.0.1:7897")
        fi

        install_ok=0
        if code --install-extension "${target_install}" ${extra_args[@]+"${extra_args[@]}"} --force >> "${LOG_FILE}" 2>&1; then
            install_ok=1
        elif code --list-extensions 2>/dev/null | tr '[:upper:]' '[:lower:]' | grep -Fxq "${ext_lower}"; then
            # 即使命令退出码非零，若 VS Code 中实际已存在该扩展，也判定为成功
            install_ok=1
        fi

        if [ ${install_ok} -eq 1 ]; then
            echo "${ext}" >> "${PROVISIONED_FILE}"
            ((success_count++)) || true
            echo "✔ 成功安装: ${ext}" >> "${LOG_FILE}"
        else
            echo "✖ 安装失败: ${ext}" >> "${LOG_FILE}"
        fi
    done

    echo "==> [$(date '+%Y-%m-%d %H:%M:%S')] 扩展安装结束，成功: ${success_count}/${#pending_extensions[@]}" >> "${LOG_FILE}"
}

if [ -n "${MY_BLUEFIN_BG_WORKER:-}" ]; then
    run_vscode_worker >/dev/null 2>&1
else
    run_vscode_worker >/dev/null 2>&1 &
fi
