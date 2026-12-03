#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# 1. 收敛 Cloudflare WARP 自启残留与恢复标准软件源
# ==============================================================================
echo "==> 正在清理 Cloudflare WARP 开机与桌面自启残留..."
mkdir -p /usr/lib/systemd/system
if [ -f /etc/systemd/system/warp-svc.service ]; then
    mv -f /etc/systemd/system/warp-svc.service /usr/lib/systemd/system/warp-svc.service
elif [ -f /opt/cloudflare-warp/warp-svc.service ]; then
    cp -f /opt/cloudflare-warp/warp-svc.service /usr/lib/systemd/system/warp-svc.service
fi
rm -f /etc/systemd/system/multi-user.target.wants/warp-svc.service
rm -f /etc/xdg/autostart/com.cloudflare.WarpTaskbar.desktop /etc/xdg/autostart/warp-taskbar.desktop

if [ -f /etc/yum.repos.d/cloudflare-warp.repo ]; then
    echo "==> 正在恢复 Cloudflare WARP 系统源为标准自适应 \$releasever 配置 (支持未来自动升级与容错)..."
    cat << 'EOF' > /etc/yum.repos.d/cloudflare-warp.repo
[cloudflare-warp-stable]
name=cloudflare-warp-stable
baseurl=https://pkg.cloudflareclient.com/rpm/$releasever
enabled=1
type=rpm
gpgcheck=1
gpgkey=https://pkg.cloudflareclient.com/pubkey.gpg
skip_if_unavailable=True
EOF
fi

rm -f /etc/dnf/libdnf5.conf.d/99-build-speed.conf

# ==============================================================================
# 2. 修正静态文件权限与建立 systemd 服务软链接
# ==============================================================================
echo "==> 正在校准系统脚本权限、建立服务软链接并编译 GSettings Schema..."
chmod 644 /usr/share/polkit-1/rules.d/50-warp-service.rules /usr/share/polkit-1/rules.d/50-libvirt-nopasswd.rules
chmod 755 /usr/bin/fcitx5-prestart-setup /usr/bin/optimize-flathub
chmod 755 /usr/libexec/my-bluefin/* 2>/dev/null || true
chmod 644 /usr/share/ublue-os/grub2/user.cfg 2>/dev/null || true
chmod 644 /usr/share/ublue-os/just/60-custom.just /usr/share/applications/*.desktop 2>/dev/null || true
chmod 644 /etc/homebrew/brew.env /etc/profile.d/90-rust-cargo.sh /usr/lib/environment.d/00-linuxbrew.conf /usr/lib/environment.d/10-rust-mirror.conf /usr/lib/environment.d/20-android.conf /usr/lib/environment.d/99-input-method.conf /etc/ssh/ssh_config.d/99-libvirt-vms.conf /usr/lib/tmpfiles.d/libvirt-selinux-fix.conf /usr/lib/tmpfiles.d/my-flatpak-overrides.conf 2>/dev/null || true
# 尝试同步社区最新 Android udev 规则（先落临时文件校验非空后再覆盖，网络受限则保留仓库内置静态兜底版本）
if curl -fsSL --connect-timeout 10 --max-time 30 \
    https://raw.githubusercontent.com/M0Rf30/android-udev-rules/main/51-android.rules \
    -o /tmp/51-android.rules.tmp 2>/dev/null && [ -s /tmp/51-android.rules.tmp ]; then
    mv -f /tmp/51-android.rules.tmp /usr/lib/udev/rules.d/51-android.rules
else
    rm -f /tmp/51-android.rules.tmp
fi

chmod 644 /usr/lib/udev/rules.d/*.rules /usr/share/sunshine/apps.json /usr/share/icons/hicolor/*/*/*.png /usr/share/fonts/NotoSansSC-Mega/*.ttf 2>/dev/null || true
fc-cache -f /usr/share/fonts/NotoSansSC-Mega 2>/dev/null || true
ln -sf /usr/libexec/my-bluefin/sunshine-privacy-screen /usr/bin/sunshine-privacy-screen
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
