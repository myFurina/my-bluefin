# vim: set ft=make :

# 系统出厂自愈与还原 (System Reset & Recovery)
[group('System')]
reset-system:
    #!/usr/bin/env bash
    /usr/libexec/my-bluefin/system-factory-reset

# reset-system 快捷别名
[group('System')]
factory-reset:
    @ujust reset-system

# 系统快照与时光机还原面板 (Snapshot & Time Machine TUI)
[group('Snapshot')]
snapshot:
    #!/usr/bin/env bash
    /usr/libexec/my-bluefin/system-snapshot

# 创建系统与数据完整快照 (Create full system snapshot)
[group('Snapshot')]
snapshot-create NAME="":
    #!/usr/bin/env bash
    /usr/libexec/my-bluefin/system-snapshot create "{{ NAME }}"

# 查看所有系统快照历史 (List system snapshots)
[group('Snapshot')]
snapshot-list:
    #!/usr/bin/env bash
    /usr/libexec/my-bluefin/system-snapshot list

# 还原指定系统快照 (Restore a system snapshot)
[group('Snapshot')]
snapshot-restore ID="":
    #!/usr/bin/env bash
    /usr/libexec/my-bluefin/system-snapshot restore "{{ ID }}"

# 删除指定系统快照 (Delete a system snapshot)
[group('Snapshot')]
snapshot-delete ID="":
    #!/usr/bin/env bash
    /usr/libexec/my-bluefin/system-snapshot delete "{{ ID }}"

# Sunshine 游戏串流服务启停与管理 (Sunshine GameStream Management)
[group('Streaming')]
sunshine ACTION="toggle":
    #!/usr/bin/env bash
    exec /usr/libexec/my-bluefin/sunshine-gui-launcher "{{ ACTION }}"

# 从云端拉取并应用最新个人 Dotfiles 配置
[group('Dotfiles')]
sync-dotfiles:
    #!/usr/bin/env bash
    set -euo pipefail
    export PATH="/home/linuxbrew/.linuxbrew/bin:$PATH"
    chezmoi update --apply

# 导出 GNOME 桌面设置并重新收纳本机变更至 chezmoi
[group('Dotfiles')]
backup-dotfiles:
    #!/usr/bin/env bash
    set -euo pipefail
    export PATH="/home/linuxbrew/.linuxbrew/bin:$PATH"
    if [ -x "$HOME/.local/share/chezmoi/scripts/export-dconf.sh" ]; then
        "$HOME/.local/share/chezmoi/scripts/export-dconf.sh"
    fi
    chezmoi re-add
    chezmoi git -- add -A
    if chezmoi git -- diff --cached --quiet; then
        echo "✔ 当前个人配置已是最新，无需提交。"
        exit 0
    fi
    echo "=== 待提交的变更 ==="
    chezmoi git -- status -s
    read -rp "是否提交并推送到远端 dotfiles 仓库? [y/N] " ans
    case "$ans" in
        y|Y|yes|YES)
            chezmoi git -- commit -m "chore: update dotfiles ($(date '+%Y-%m-%d %H:%M'))"
            chezmoi git -- push
            echo "✔ 已提交并推送至 dotfiles 远端仓库。"
            ;;
        *)
            echo "已保留在暂存区，可稍后手动执行 chezmoi git -- commit && chezmoi git -- push。"
            ;;
    esac
