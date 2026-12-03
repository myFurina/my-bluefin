#!/usr/bin/env bash
# ==============================================================================
# My-Bluefin 既有用户换基首登默认配置补齐钩子（严格仅执行一次）
# - 解决从官方 Bluefin 等已有用户的系统换基过来时，/etc/skel/ 不会自动补拷到已有 $HOME 的问题
# - 绝不覆盖用户已有配置；且仅执行一次，尊重用户后续手动删除或 ujust toggle-user-motd 切换
# ==============================================================================

[ "$(id -u)" -lt 1000 ] && exit 0
[ "${XDG_SESSION_CLASS:-}" = "greeter" ] && exit 0
case "${USER:-$(id -u -n 2>/dev/null || true)}" in
    gdm|gdm-*|gnome-initial-setup) exit 0 ;;
esac
case "${HOME:-}" in
    /run/gdm/home/*) exit 0 ;;
esac

# shellcheck disable=SC1091
source /usr/lib/ublue/setup-services/libsetup.sh

set -euo pipefail

apply_defaults() {
    # 1. WezTerm 配置：仅当用户既无 ~/.config/wezterm/wezterm.lua 也无 ~/.wezterm.lua 时从 /etc/skel 补齐
    if [ ! -e "$HOME/.config/wezterm/wezterm.lua" ] && [ ! -e "$HOME/.wezterm.lua" ] && [ -f /etc/skel/.config/wezterm/wezterm.lua ]; then
        install -D -m 0644 /etc/skel/.config/wezterm/wezterm.lua "$HOME/.config/wezterm/wezterm.lua"
    fi

    # 2. 终端 MOTD 屏蔽标记：首登按 /etc/skel 补齐（仅首次执行一次，后续 ujust toggle-user-motd 不会被重置）
    if [ ! -e "$HOME/.config/no-show-user-motd" ] && [ -f /etc/skel/.config/no-show-user-motd ]; then
        install -D -m 0644 /etc/skel/.config/no-show-user-motd "$HOME/.config/no-show-user-motd"
    fi

    # 3. Gradle 国内镜像初始化配置：首登按 /etc/skel 补齐（不覆盖用户已有自定义）
    if [ ! -e "$HOME/.gradle/init.d/mirrors.gradle" ] && [ -f /etc/skel/.gradle/init.d/mirrors.gradle ]; then
        install -D -m 0644 /etc/skel/.gradle/init.d/mirrors.gradle "$HOME/.gradle/init.d/mirrors.gradle"
    fi
}

if declare -F version-script-check >/dev/null 2>&1; then
    version-script-check my-bluefin-defaults user 2 || exit 0
    apply_defaults
    version-script-commit my-bluefin-defaults user 2
else
    version-script my-bluefin-defaults user 2 || exit 0
    apply_defaults
fi
