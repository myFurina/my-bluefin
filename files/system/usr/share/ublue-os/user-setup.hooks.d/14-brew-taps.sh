#!/usr/bin/env bash
# Runs before 15-brew-trust.sh so rebased users get pre-seeded taps locally
# without waiting on GitHub clones.
set -euo pipefail

exec /usr/libexec/my-bluefin/sync-brew-taps
