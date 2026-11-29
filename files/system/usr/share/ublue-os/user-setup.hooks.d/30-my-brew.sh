#!/usr/bin/env bash
set -euo pipefail

# 0. 仅对普通真实用户执行，跳过 gdm、gdm-greeter 等系统与登录器会话
[ "$(id -u)" -lt 1000 ] && exit 0
[ "${XDG_SESSION_CLASS:-}" = "greeter" ] && exit 0
case "$(id -u -n 2>/dev/null)" in
    gdm|gdm-greeter|gnome-initial-setup) exit 0 ;;
esac
case "${HOME:-}" in
    /run/gdm/home/*) exit 0 ;;
esac

mkdir -p "$HOME/.local/state" "$HOME/.local/bin"

# 1. 桌面出厂环境一次性初装（仅在首登时执行一次，成功后永久跳过）
DESKTOP_INIT_FLAG="$HOME/.local/state/.desktop-firstboot-done"
if [ ! -f "${DESKTOP_INIT_FLAG}" ]; then
    mkdir -p "$HOME/.config/wezterm"
    touch "$HOME/.config/no-show-user-motd"
    if [ ! -f "$HOME/.config/wezterm/wezterm.lua" ] && [ -f /usr/share/ublue-os/my-brew/wezterm.lua ]; then
        cp /usr/share/ublue-os/my-brew/wezterm.lua "$HOME/.config/wezterm/wezterm.lua"
    fi
    touch "${DESKTOP_INIT_FLAG}"
fi

# 2. 托管应用专属字体（LocalSend、MarkText 与 wiliwili）
if [ -d /usr/share/fonts/NotoSansSC-Mega ]; then
    mkdir -p "$HOME/.local/share/fonts"
    for f in /usr/share/fonts/NotoSansSC-Mega/*.ttf; do
        if [ -f "$f" ]; then
            fname=$(basename "$f")
            if [ ! -f "$HOME/.local/share/fonts/$fname" ] || ! cmp -s "$f" "$HOME/.local/share/fonts/$fname"; then
                cp -f "$f" "$HOME/.local/share/fonts/$fname"
            fi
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
fi

# 3. 托管 OpenCode V2 至用户可写目录 ~/.local/bin/opencode（按镜像哈希增量同步，不覆盖用户手动升级）
IMAGE_OPENCODE="/usr/share/ublue-os/my-brew/opencode"
OPENCODE_SHA_FILE="$HOME/.local/state/opencode-image.sha256"
if [ -f "${IMAGE_OPENCODE}" ]; then
    current_img_sha=$(sha256sum "${IMAGE_OPENCODE}" | awk '{print $1}')
    last_img_sha=$(cat "${OPENCODE_SHA_FILE}" 2>/dev/null || true)
    if [ ! -f "$HOME/.config/opencode-initialized" ] || [ ! -x "$HOME/.local/bin/opencode" ] || [ "${current_img_sha}" != "${last_img_sha}" ]; then
        cp -f "${IMAGE_OPENCODE}" "$HOME/.local/bin/opencode"
        chmod 755 "$HOME/.local/bin/opencode"
        echo "${current_img_sha}" > "${OPENCODE_SHA_FILE}"
        touch "$HOME/.config/opencode-initialized"
    fi
fi

# 4. 确保 ~/.bashrc 中包含 Homebrew PATH 与首次就绪检测（软件包由上游 brew-preinstall.service 托管，镜像源由 /etc/homebrew/brew.env 托管）
if ! grep -q "linuxbrew" "$HOME/.bashrc" 2>/dev/null; then
    cat << 'BREWENV' >> "$HOME/.bashrc"
eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv 2>/dev/null)"
export HOMEBREW_NO_AUTO_UPDATE=1

# 首次登录 brew-preinstall 尚未完成时的轻量终端进度指引
if [ ! -f "$HOME/.local/share/ublue-os/brew-preinstall-state.json" ]; then
    echo "💡 提示: 后台正在自动配置 Homebrew 预装工具链 (可查看日志: journalctl --user -u brew-preinstall -f)"
fi
BREWENV
fi

# 5. 自动校准 Homebrew 自身 Git 仓库至清华镜像（仅对有写权限的主用户执行，成功后立 flag 永久跳过）
BREW_MIRROR_FLAG="$HOME/.local/state/.brew-git-mirror-done"
BREW_PREFIX="/home/linuxbrew/.linuxbrew"
if [ ! -f "${BREW_MIRROR_FLAG}" ] && [ -w "${BREW_PREFIX}" ]; then
    brew_repo="${BREW_PREFIX}/Homebrew"
    if [ -d "${brew_repo}/.git" ]; then
        current_brew_remote=$(git -C "${brew_repo}" remote get-url origin 2>/dev/null || true)
        if [[ "${current_brew_remote}" =~ github\.com/Homebrew/brew ]]; then
            git -C "${brew_repo}" remote set-url origin "https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git" 2>/dev/null || true
        fi

        core_tap="${brew_repo}/Library/Taps/homebrew/homebrew-core"
        if [ -d "${core_tap}/.git" ]; then
            current_core_remote=$(git -C "${core_tap}" remote get-url origin 2>/dev/null || true)
            if [[ "${current_core_remote}" =~ github\.com/Homebrew/homebrew-core ]]; then
                git -C "${core_tap}" remote set-url origin "https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/homebrew-core.git" 2>/dev/null || true
            fi
        fi
        touch "${BREW_MIRROR_FLAG}"
    fi
fi
