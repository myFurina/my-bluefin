#!/usr/bin/env bash
# ==============================================================================
# My-Bluefin 既有用户换基首登默认配置补齐钩子（严格仅执行一次）
# - 解决从官方 Bluefin 等已有用户的系统换基过来时，/etc/skel/ 不会自动补拷到已有 $HOME 的问题
# - 绝不覆盖用户已有配置；且仅执行一次，尊重用户后续手动删除或 ujust toggle-user-motd 切换
# ==============================================================================

[ "$(id -u)" -lt 1000 ] && exit 0
[ "${XDG_SESSION_CLASS:-}" = "greeter" ] && exit 0
case "$(id -u -n 2>/dev/null)" in
    gdm|gdm-greeter|gnome-initial-setup) exit 0 ;;
esac
case "${HOME:-}" in
    /run/gdm/home/*) exit 0 ;;
esac

source /usr/lib/ublue/setup-services/libsetup.sh

version-script my-bluefin-defaults user 1 || exit 0

set -euo pipefail

# 1. WezTerm 配置：仅当用户既无 ~/.config/wezterm/wezterm.lua 也无 ~/.wezterm.lua 时从 /etc/skel 补齐
if [ ! -e "$HOME/.config/wezterm/wezterm.lua" ] && [ ! -e "$HOME/.wezterm.lua" ] && [ -f /etc/skel/.config/wezterm/wezterm.lua ]; then
    mkdir -p "$HOME/.config/wezterm"
    cp -f /etc/skel/.config/wezterm/wezterm.lua "$HOME/.config/wezterm/wezterm.lua"
    chmod 644 "$HOME/.config/wezterm/wezterm.lua"
fi

# 2. 终端 MOTD 屏蔽标记：首登按 /etc/skel 补齐（因有 version-script 仅跑一次，后续 ujust toggle-user-motd 不会被重置）
if [ ! -e "$HOME/.config/no-show-user-motd" ] && [ -f /etc/skel/.config/no-show-user-motd ]; then
    mkdir -p "$HOME/.config"
    cp -f /etc/skel/.config/no-show-user-motd "$HOME/.config/no-show-user-motd"
fi
