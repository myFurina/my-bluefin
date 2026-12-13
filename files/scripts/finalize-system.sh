#!/usr/bin/env bash
set -euo pipefail

echo "==> 正在校准权限、屏蔽 IBus 并清理第三方 Homebrew Tap..."
chmod 755 /usr/bin/fcitx5-prestart-setup /usr/bin/optimize-flathub
chmod 644 /etc/homebrew/brew.env /usr/lib/environment.d/00-linuxbrew.conf /usr/lib/environment.d/99-input-method.conf 2>/dev/null || true

# 彻底屏蔽 GNOME 默认 IBus 会话拉起，确保单 Fcitx5 雾凇常驻零冲突
rm -f /usr/lib/systemd/user/gnome-session.target.wants/org.freedesktop.IBus.session.GNOME.service
rm -f /etc/xdg/Xwayland-session.d/10-ibus-x11

# 清理上游依赖第三方 GitHub Tap 的预装 Brewfile，确保 Homebrew 走清华 TUNA 镜像
if [ -d /usr/share/ublue-os/homebrew/preinstall.d ]; then
    for bf in /usr/share/ublue-os/homebrew/preinstall.d/*.Brewfile; do
        [ -f "${bf}" ] || continue
        if grep -Eq '^[[:space:]]*tap[[:space:]]+' "${bf}"; then
            echo "==> 移除第三方 Tap 预装清单: $(basename "${bf}")"
            rm -f "${bf}"
        fi
    done
fi
rm -f /usr/share/applications/io.projectbluefin.chairlift.desktop \
      /usr/lib/systemd/user/compass.service \
      /etc/systemd/user/graphical-session.target.wants/compass.service

glib-compile-schemas --strict /usr/share/glib-2.0/schemas/
