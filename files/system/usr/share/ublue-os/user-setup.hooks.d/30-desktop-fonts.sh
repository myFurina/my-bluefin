#!/usr/bin/env bash
# ==============================================================================
# My-Bluefin 桌面与 Flatpak 字体同步钩子（纯离线，无网络依赖）
# - 仅同步 NotoSansSC-Mega 至 ~/.local/share/fonts（供 Flatpak 沙盒匹配）
# - 同步 wiliwili UI (Regular) 与弹幕 (Bold) 专用字体
# ==============================================================================
set -euo pipefail

[ "$(id -u)" -lt 1000 ] && exit 0
[ "${XDG_SESSION_CLASS:-}" = "greeter" ] && exit 0
case "${USER:-$(id -u -n 2>/dev/null || true)}" in
    gdm|gdm-*|gnome-initial-setup) exit 0 ;;
esac
case "${HOME:-}" in
    /run/gdm/home/*) exit 0 ;;
esac

[ -d /usr/share/fonts/NotoSansSC-Mega ] || exit 0

mkdir -p "$HOME/.local/share/fonts"
for f in /usr/share/fonts/NotoSansSC-Mega/*.ttf; do
    [ -f "$f" ] || continue
    fname=$(basename "$f")
    if [ ! -f "$HOME/.local/share/fonts/$fname" ] || ! cmp -s "$f" "$HOME/.local/share/fonts/$fname"; then
        cp -f "$f" "$HOME/.local/share/fonts/$fname"
    fi
done

if [ ! -f "$HOME/.local/share/fonts/NotoSansSC-Mega.ttf" ] && [ -f "$HOME/.local/share/fonts/NotoSansSC-Mega-Regular.ttf" ]; then
    ln -sf NotoSansSC-Mega-Regular.ttf "$HOME/.local/share/fonts/NotoSansSC-Mega.ttf"
fi

if [ ! -f "$HOME/.local/share/fonts/DroidSansFallbackFull.ttf" ] && [ -f /usr/share/fonts/google-droid-sans-fonts/DroidSansFallbackFull.ttf ]; then
    cp /usr/share/fonts/google-droid-sans-fonts/DroidSansFallbackFull.ttf "$HOME/.local/share/fonts/"
fi

WILIWILI_CONF_DIR="$HOME/.var/app/cn.xfangfang.wiliwili/config/wiliwili"
mkdir -p "${WILIWILI_CONF_DIR}"
if [ -f "$HOME/.local/share/fonts/NotoSansSC-Mega-Regular.ttf" ]; then
    if [ ! -f "${WILIWILI_CONF_DIR}/font.ttf" ] || ! cmp -s "$HOME/.local/share/fonts/NotoSansSC-Mega-Regular.ttf" "${WILIWILI_CONF_DIR}/font.ttf"; then
        cp -f "$HOME/.local/share/fonts/NotoSansSC-Mega-Regular.ttf" "${WILIWILI_CONF_DIR}/font.ttf"
    fi
fi
if [ -f "$HOME/.local/share/fonts/NotoSansSC-Mega-Bold.ttf" ]; then
    if [ ! -f "${WILIWILI_CONF_DIR}/danmaku.ttf" ] || ! cmp -s "$HOME/.local/share/fonts/NotoSansSC-Mega-Bold.ttf" "${WILIWILI_CONF_DIR}/danmaku.ttf"; then
        cp -f "$HOME/.local/share/fonts/NotoSansSC-Mega-Bold.ttf" "${WILIWILI_CONF_DIR}/danmaku.ttf"
    fi
fi
