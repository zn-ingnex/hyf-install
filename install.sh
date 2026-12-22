#!/usr/bin/env bash
# Public launcher only. GitHub checks access before fetching Hyf.
install_hyf() {
    set -euo pipefail
    if [[ ! -t 0 || ! -t 1 ]]; then
        echo "Open an interactive terminal and try again." >&2
        exit 1
    fi
    if [[ $(id -u) == 0 ]]; then
        echo "Run as your normal Ubuntu user with sudo access." >&2
        exit 1
    fi
    if [[ $(uname -s)-$(uname -m) != Linux-x86_64 || ! -r /etc/os-release ]]; then
        echo "Use Ubuntu Server 24.04 or later on x86-64." >&2
        exit 1
    fi
    . /etc/os-release
    if [[ $ID != ubuntu ]] || ! dpkg --compare-versions "$VERSION_ID" ge 24.04; then
        echo "Ubuntu 24.04 or later is required." >&2
        exit 1
    fi

    echo "Installing GitHub CLI, Git and CA certificates for Hyf."
    sudo apt-get update
    sudo apt-get install -y --no-remove ca-certificates git gh
    if ! gh auth status -h github.com >/dev/null 2>&1; then
        echo "Sign in with a GitHub account that has access to Hyf."
        if [[ -n ${SSH_CONNECTION:-} || ( -z ${DISPLAY:-} && -z ${WAYLAND_DISPLAY:-} ) ]]; then
            echo "On your own computer, open https://github.com/login/device."
            echo "Press Enter when prompted here and enter the GitHub code in your browser."
            echo "If the server cannot open a browser, leave this terminal open while you authorize."
        fi
        gh auth login -h github.com -p https -w
    fi

    dir=$(mktemp -d)
    trap 'rm -rf -- "$dir"' EXIT
    local tag revision
    tag=$(gh api repos/zn-ingnex/HYF/releases/latest --jq .tag_name)
    [[ $tag =~ ^v(0|[1-9][0-9]{0,7})[.](0|[1-9][0-9]{0,7})[.](0|[1-9][0-9]{0,7})$ ]] || { echo "Invalid stable release" >&2; exit 1; }
    revision=$(gh api "repos/zn-ingnex/HYF/commits/$tag" --jq .sha)
    [[ $revision =~ ^[0-9a-f]{40}$ ]] || { echo "Invalid release revision" >&2; exit 1; }
    if ! gh repo clone github.com/zn-ingnex/HYF "$dir/src" -- --depth 1 -b "$tag"; then
        echo "Could not download Hyf. Check GitHub access and your connection." >&2
        exit 1
    fi
    [[ $(git -C "$dir/src" rev-parse HEAD) == "$revision" ]] || { echo "Release changed. Installation cancelled." >&2; exit 1; }
    echo "Verified Hyf $tag ($revision)"
    sh "$dir/src/bootstrap.sh"
}

# Restore interactive input for sudo, GitHub authentication and the wizard.
install_hyf </dev/tty
