#!/usr/bin/env bash
# Only remove preinstalled toolchains from a disposable GitHub-hosted runner.
set -euo pipefail
if [[ "${GITHUB_ACTIONS:-}" != true || "${RUNNER_ENVIRONMENT:-}" != github-hosted ]]; then
  echo 'Refusing to clean outside a disposable GitHub-hosted runner.' >&2
  exit 2
fi
df -h /
for toolchain in /usr/local/lib/android /usr/share/dotnet /opt/ghc /usr/local/.ghcup /opt/hostedtoolcache /usr/local/share/powershell /usr/share/swift; do
  available=$(df -Pk "$GITHUB_WORKSPACE" | awk 'NR == 2 {print $4}')
  if (( available >= 110 * 1024 * 1024 )); then break; fi
  if [[ -d "$toolchain" && ! -L "$toolchain" ]]; then
    sudo du -sh "$toolchain"
    sudo rm -rf -- "$toolchain"
  fi
done
df -h /

