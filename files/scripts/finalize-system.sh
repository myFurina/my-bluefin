#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# 1. 修正静态文件权限与建立 systemd 服务软链接
# ==============================================================================
echo "==> 正在校准系统脚本权限、建立服务软链接并编译 GSettings Schema..."
chmod 644 /usr/share/my-bluefin/config.env.default /etc/my-bluefin/config.env /usr/share/my-bluefin/templates/*.rules /usr/share/polkit-1/actions/io.github.myfurina.mybluefin.policy 2>/dev/null || true
chmod 755 /usr/bin/fcitx5-prestart-setup /usr/bin/optimize-flathub /usr/bin/my-bluefin-center
chmod 755 /usr/libexec/my-bluefin/* 2>/dev/null || true
chmod 644 /usr/share/ublue-os/grub2/user.cfg /usr/share/applications/*.desktop /usr/lib/systemd/user/app-dev.lizardbyte.app.Sunshine.service.d/*.conf /usr/lib/firmware/edid/*.bin 2>/dev/null || true
chmod 644 /etc/homebrew/brew.env /etc/profile.d/90-rust-cargo.sh /etc/environment.d/10-rust-mirror.conf /usr/lib/environment.d/00-linuxbrew.conf /usr/lib/environment.d/20-android.conf /usr/lib/environment.d/99-input-method.conf /etc/ssh/ssh_config.d/99-libvirt-vms.conf /usr/lib/tmpfiles.d/libvirt-selinux-fix.conf /usr/lib/tmpfiles.d/my-flatpak-overrides.conf 2>/dev/null || true

chmod 644 /usr/share/sunshine/apps.json /usr/share/icons/hicolor/*/*/*.png /usr/share/fonts/NotoSansSC-Mega/*.ttf 2>/dev/null || true
fc-cache -f /usr/share/fonts/NotoSansSC-Mega 2>/dev/null || true
ln -sf /usr/libexec/my-bluefin/sunshine-privacy-screen /usr/bin/sunshine-privacy-screen
ln -sf /usr/libexec/my-bluefin/my-bluefin-ctl /usr/bin/my-bluefin-ctl
chmod 755 /usr/share/ublue-os/user-setup.hooks.d/*.sh 2>/dev/null || true

# 为原生 Sunshine 固化 KMS 抓屏特权 (CAP_SYS_ADMIN) 并建立 sunshine.service 兼容别名软链接
if [ -f /usr/bin/sunshine ]; then
    echo "==> 正在为原生 Sunshine 赋予 KMS 硬件捕获特权 (cap_sys_admin)..."
    setcap cap_sys_admin+p /usr/bin/sunshine || true
fi
if [ -f /usr/lib/systemd/user/app-dev.lizardbyte.app.Sunshine.service ] && [ ! -f /usr/lib/systemd/user/sunshine.service ]; then
    ln -sf app-dev.lizardbyte.app.Sunshine.service /usr/lib/systemd/user/sunshine.service
fi

# 彻底屏蔽 GNOME 默认 IBus 会话拉起，确保单 Fcitx5 雾凇常驻零冲突（全局屏蔽由 recipe.yml 原生 systemd 模块托管）
rm -f /usr/lib/systemd/user/gnome-session.target.wants/org.freedesktop.IBus.session.GNOME.service
rm -f /etc/xdg/Xwayland-session.d/10-ibus-x11

# 清理上游依赖第三方 GitHub Tap 的预装 Brewfile（如 chairlift / compass / bluefin-report），
# 确保 Homebrew 仅保留纯 homebrew/core 包并 100% 走清华 TUNA 镜像，避免 uupd 后台直连 GitHub 失败
if [ -d /usr/share/ublue-os/homebrew/preinstall.d ]; then
    for bf in /usr/share/ublue-os/homebrew/preinstall.d/*.Brewfile; do
        [ -f "${bf}" ] || continue
        if grep -Eq '^[[:space:]]*tap[[:space:]]+' "${bf}"; then
            echo "==> 移除第三方 Tap 预装清单: $(basename "${bf}")"
            rm -f "${bf}"
        fi
    done
fi
# 同步移除不再预装的 ChairLift 菜单入口与旧版 Compass 残余单元（防止出现失效入口）
rm -f /usr/share/applications/io.projectbluefin.chairlift.desktop \
      /usr/lib/systemd/user/compass.service \
      /etc/systemd/user/graphical-session.target.wants/compass.service

glib-compile-schemas --strict /usr/share/glib-2.0/schemas/
