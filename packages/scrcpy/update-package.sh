#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACSCRIPT="${SCRIPT_DIR}/scrcpy.pacscript"
REPO="Genymobile/scrcpy"

usage() {
    printf 'Usage: %s [latest|VERSION]\n' "$(basename "$0")"
    printf 'Update scrcpy.pacscript checksums for the latest or a specified release.\n'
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
    printf '[-] Checking the latest scrcpy release...\n'
    RELEASE_JSON="$(curl -fsSL \
        -H "Accept: application/vnd.github+json" \
        -H "User-Agent: pacstall-programs-update-script" \
        "https://api.github.com/repos/${REPO}/releases/latest")"
    TAG="$(printf '%s\n' "${RELEASE_JSON}" |
        grep -m1 -oE '"tag_name"[[:space:]]*:[[:space:]]*"[^"]+"' |
        sed -E 's/^"tag_name"[[:space:]]*:[[:space:]]*"([^"]+)"$/\1/')"
    VERSION="${TAG#v}"
fi

if [[ ! "${VERSION}" =~ ^[0-9]+([.][0-9]+)*$ ]]; then
    printf 'Error: Invalid scrcpy version: %s\n' "${VERSION}" >&2
    exit 2
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

SOURCE_URL="https://github.com/${REPO}/archive/refs/tags/v${VERSION}.tar.gz"
SERVER_URL="https://github.com/${REPO}/releases/download/v${VERSION}/scrcpy-server-v${VERSION}"

printf '[-] Downloading scrcpy %s source and server...\n' "${VERSION}"
curl -fsSL "${SOURCE_URL}" -o "${TMP_DIR}/source.tar.gz"
curl -fsSL "${SERVER_URL}" -o "${TMP_DIR}/scrcpy-server"

if [[ ! -s "${TMP_DIR}/source.tar.gz" || ! -s "${TMP_DIR}/scrcpy-server" ]]; then
    printf 'Error: Downloaded source archive or server is empty.\n' >&2
    exit 1
fi

SOURCE_SHA="$(sha256sum "${TMP_DIR}/source.tar.gz" | awk '{print $1}')"
SERVER_SHA="$(sha256sum "${TMP_DIR}/scrcpy-server" | awk '{print $1}')"
UPDATED_PACSCRIPT="${TMP_DIR}/scrcpy.pacscript"

if ! awk \
    -v version="${VERSION}" \
    -v source_sha="${SOURCE_SHA}" \
    -v server_sha="${SERVER_SHA}" '
    BEGIN {
        checksums[1] = source_sha
        checksums[2] = server_sha
    }
    /^pkgver=/ {
        print "pkgver=\"" version "\""
        version_count++
        next
    }
    /^sha256sums=\(/ {
        in_checksums = 1
        print
        next
    }
    in_checksums && /^[[:space:]]*"[[:xdigit:]]+"[[:space:]]*$/ {
        checksum_count++
        if (checksum_count <= 2) {
            sub(/"[[:xdigit:]]+"/, "\"" checksums[checksum_count] "\"")
        }
        print
        next
    }
    in_checksums && /^\)/ {
        in_checksums = 0
    }
    {
        print
    }
    END {
        if (version_count != 1 || checksum_count != 2) {
            printf "Error: Expected one pkgver and two SHA-256 entries; found %d and %d.\n", version_count, checksum_count > "/dev/stderr"
            exit 1
        }
    }
    ' "${PACSCRIPT}" > "${UPDATED_PACSCRIPT}"; then
    exit 1
fi

chmod --reference="${PACSCRIPT}" "${UPDATED_PACSCRIPT}"
mv "${UPDATED_PACSCRIPT}" "${PACSCRIPT}"

printf '[+] Updated %s\n' "${PACSCRIPT}"
printf '    Version:      %s\n' "${VERSION}"
printf '    Source SHA256: %s\n' "${SOURCE_SHA}"
printf '    Server SHA256: %s\n' "${SERVER_SHA}"

generate_srcinfo() {
    local repo_root srcinfo_script tmp_tools

    repo_root="$(dirname "$(dirname "${SCRIPT_DIR}")")"
    srcinfo_script="${repo_root}/scripts/srcinfo.sh"

    if [[ -f "${srcinfo_script}" && -f "${repo_root}/distrolist" ]]; then
        printf '[-] Generating .SRCINFO (monorepo detected)...\n'
        (
            cd "${repo_root}"
            ./scripts/srcinfo.sh write "packages/$(basename "${SCRIPT_DIR}")/$(basename "${PACSCRIPT}")"
            ./scripts/srcinfo.sh build all
        )
    else
        printf '[-] Generating .SRCINFO (standalone repository)...\n'
        tmp_tools="$(mktemp -d)"
        if ! curl -fsSL \
            "https://raw.githubusercontent.com/pacstall/pacstall-programs/master/scripts/srcinfo.sh" \
            -o "${tmp_tools}/srcinfo.sh" ||
            ! curl -fsSL \
                "https://raw.githubusercontent.com/pacstall/pacstall-programs/master/distrolist" \
                -o "${tmp_tools}/distrolist"; then
            rm -rf "${tmp_tools}"
            printf 'Error: Failed to fetch Pacstall srcinfo tools.\n' >&2
            return 1
        fi

        chmod +x "${tmp_tools}/srcinfo.sh"
        if ! (
            cd "${tmp_tools}"
            ./srcinfo.sh write "${PACSCRIPT}"
        ); then
            rm -rf "${tmp_tools}"
            return 1
        fi
        rm -rf "${tmp_tools}"
    fi

    printf '[+] .SRCINFO updated.\n'
}

generate_srcinfo

# vim: set filetype=bash tabstop=4 foldmethod=marker expandtab:
