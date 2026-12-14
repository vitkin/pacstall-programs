#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACSCRIPT="${SCRIPT_DIR}/tailremote.pacscript"
REPO="vitkin/tailremote"

usage() {
    printf 'Usage: %s [latest|VERSION]\n' "$(basename "$0")"
    printf 'Update tailremote.pacscript version and checksum for the latest or a specified release.\n'
}

if [[ "${1-}" == "-h" || "${1-}" == "--help" ]]; then
    usage
    exit 0
fi

if [[ "$#" -gt 1 ]]; then
    usage >&2
    exit 2
fi

if [[ ! -f "${PACSCRIPT}" ]]; then
    printf 'Error: Pacscript not found: %s\n' "${PACSCRIPT}" >&2
    exit 1
fi

VERSION="${1:-latest}"
if [[ "${VERSION}" == "latest" ]]; then
    printf '[-] Checking the latest %s release...\n' "${REPO}"
    RELEASE_JSON="$(curl -fsSL \
        -H "Accept: application/vnd.github+json" \
        -H "User-Agent: pacstall-programs-update-script" \
        "https://api.github.com/repos/${REPO}/releases/latest")"
    TAG="$(printf '%s\n' "${RELEASE_JSON}" |
        grep -m1 -oE '"tag_name"[[:space:]]*:[[:space:]]*"[^"]+"' |
        sed -E 's/^"tag_name"[[:space:]]*:[[:space:]]*"([^"]+)"$/\1/')"
    VERSION="${TAG#v}"
fi

if [[ ! "${VERSION}" =~ ^[0-9]+([.][0-9]+)*(\+kde[0-9]+)?$ ]]; then
    printf 'Error: Invalid TailRemote version: %s\n' "${VERSION}" >&2
    exit 2
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

SOURCE_URL="https://github.com/${REPO}/archive/refs/tags/v${VERSION}.tar.gz"
printf '[-] Downloading %s...\n' "${SOURCE_URL}"
curl -fsSL "${SOURCE_URL}" -o "${TMP_DIR}/source.tar.gz"
SOURCE_SHA="$(sha256sum "${TMP_DIR}/source.tar.gz" | awk '{print $1}')"

printf '[-] Updating %s...\n' "${PACSCRIPT}"
awk -v ver="${VERSION}" -v sha="${SOURCE_SHA}" '
    BEGIN { in_sha = 0; replaced_sha = 0 }
    /^pkgver=/ { print "pkgver=\"" ver "\""; next }
    /^sha256sums=\(/ { in_sha = 1; print; next }
    in_sha && !replaced_sha && /^[[:space:]]*"[a-f0-9]{64}"[[:space:]]*$/ {
        print "  \"" sha "\""
        replaced_sha = 1
        next
    }
    in_sha && /^\)/ { in_sha = 0 }
    { print }
' "${PACSCRIPT}" > "${TMP_DIR}/updated.pacscript"

chmod --reference="${PACSCRIPT}" "${TMP_DIR}/updated.pacscript"
mv "${TMP_DIR}/updated.pacscript" "${PACSCRIPT}"

printf '[+] Updated %s\n' "${PACSCRIPT}"
printf '    Version: %s\n' "${VERSION}"
printf '    SHA256:  %s\n' "${SOURCE_SHA}"

generate_srcinfo() {
    local srcinfo="${SCRIPT_DIR}/.SRCINFO"
    local tmp="${TMP_DIR}/.SRCINFO"

    printf '[-] Regenerating %s...\n' "${srcinfo}"
    (
        # The recipe is a plain bash file; sourcing it exposes the fields as
        # arrays. Disable nounset so optional arrays may be absent.
        set +u
        # shellcheck disable=SC1090
        source "${PACSCRIPT}"

        printf 'pkgbase = %s\n' "${pkgname}"
        printf '\tpkgver = %s\n' "${pkgver}"
        printf '\tpkgdesc = %s\n' "${pkgdesc}"
        printf '\turl = %s\n' "${url}"
        for v in "${arch[@]}"; do printf '\tarch = %s\n' "${v}"; done
        for v in "${depends[@]}"; do printf '\tdepends = %s\n' "${v}"; done
        for v in "${makedepends[@]}"; do printf '\tmakedepends = %s\n' "${v}"; done
        for v in "${optdepends[@]}"; do printf '\toptdepends = %s\n' "${v}"; done
        for v in "${license[@]}"; do printf '\tlicense = %s\n' "${v}"; done
        for v in "${maintainer[@]}"; do printf '\tmaintainer = %s\n' "${v}"; done
        for v in "${repology[@]}"; do printf '\trepology = %s\n' "${v}"; done
        for v in "${source[@]}"; do printf '\tsource = %s\n' "${v}"; done
        for v in "${sha256sums[@]}"; do printf '\tsha256sums = %s\n' "${v}"; done
        printf '\npkgname = %s\n' "${pkgname}"
    ) > "${tmp}"

    mv "${tmp}" "${srcinfo}"
}

generate_srcinfo
