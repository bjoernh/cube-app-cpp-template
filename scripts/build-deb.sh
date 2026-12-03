#!/usr/bin/env bash
set -euo pipefail

# Build the cube-app-apptemplate Debian package (.deb) inside a Debian-trixie
# container and optionally deploy it to the cube device.
#
#   ./scripts/build-deb.sh                       # build arm64 (the cube device)
#   ./scripts/build-deb.sh arm64 --deploy --host cube@<cube-ip>
#   CUBE_HOST=cube@<cube-ip> ./scripts/build-deb.sh --deploy
#   LIBCUBE_DEB_DIR=~/libcube/dist/amd64 ./scripts/build-deb.sh amd64   # local libcube debs
#
# By default libcube2 + libcube-dev are installed from the LED Cube apt
# repository (https://apt.64b.de, arm64 only). To build against your own libcube
# .debs instead (any arch), point LIBCUBE_DEB_DIR at a directory containing
# libcube2_*.deb and libcube-dev_*.deb.
#
# arm64 builds on a non-arm64 host run under QEMU emulation (needs
# binfmt/qemu-user-static). Artifacts land in dist/<arch>/.

CUBE_HOST="${CUBE_HOST:-}"      # e.g. cube@<cube-ip>; required with --deploy
LIBCUBE_DEB_DIR="${LIBCUBE_DEB_DIR:-}"
APT_URL="${APT_URL:-https://apt.64b.de}"
ARCH_ARG=arm64
DEPLOY=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        arm64|aarch64|linux/arm64) ARCH_ARG=arm64 ;;
        amd64|x86_64|linux/amd64)  ARCH_ARG=amd64 ;;
        --deploy)    DEPLOY=1 ;;
        --host)      CUBE_HOST="${2:?--host needs an argument}"; shift ;;
        --host=*)    CUBE_HOST="${1#--host=}" ;;
        -h|--help)   awk 'NR>=4 && /^#/{sub(/^# ?/,"");print;next} NR>=4{exit}' "$0"; exit 0 ;;
        *) echo "unknown argument: $1 (try --help)" >&2; exit 1 ;;
    esac
    shift
done

case "$ARCH_ARG" in
    arm64) PLATFORM=linux/arm64; TAG=arm64 ;;
    amd64) PLATFORM=linux/amd64; TAG=amd64 ;;
esac

if [[ "${DEPLOY}" == 1 && "${TAG}" != arm64 ]]; then
    echo "error: --deploy targets the arm64 cube device; build arm64 (the default)" >&2
    exit 1
fi
if [[ "${DEPLOY}" == 1 && -z "${CUBE_HOST}" ]]; then
    echo "error: --deploy needs a target: pass --host cube@<cube-ip> or set CUBE_HOST" >&2
    exit 1
fi
if [[ "${TAG}" != arm64 && -z "${LIBCUBE_DEB_DIR}" ]]; then
    echo "error: apt.64b.de ships libcube for arm64 only; for ${TAG} set LIBCUBE_DEB_DIR" >&2
    echo "       to a directory with libcube2_*.deb and libcube-dev_*.deb (build libcube from source)." >&2
    exit 1
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${REPO_ROOT}/dist/${TAG}"
mkdir -p "${OUT}"

echo "==> Building .deb in a Debian trixie container (${PLATFORM})"
mounts=(-v "${REPO_ROOT}:/src:ro" -v "${OUT}:/out")
if [[ -n "${LIBCUBE_DEB_DIR}" ]]; then
    mounts+=(-v "$(cd "${LIBCUBE_DEB_DIR}" && pwd):/libcube-debs:ro")
fi
docker run --rm --platform "${PLATFORM}" "${mounts[@]}" \
    -e DEBIAN_FRONTEND=noninteractive -e APT_URL="${APT_URL}" \
    -e USE_LOCAL_LIBCUBE="$([[ -n "${LIBCUBE_DEB_DIR}" ]] && echo 1 || echo 0)" \
    debian:trixie bash -euo pipefail -c '
        apt-get update -qq
        apt-get install -y -qq --no-install-recommends \
            build-essential debhelper cmake ninja-build pkg-config rsync \
            ca-certificates curl gnupg >/dev/null

        if [[ "${USE_LOCAL_LIBCUBE}" == 1 ]]; then
            apt-get install -y -qq /libcube-debs/libcube2_*.deb /libcube-debs/libcube-dev_*.deb >/dev/null
        else
            install -d -m 0755 /etc/apt/keyrings
            curl -fsSL "${APT_URL}/matrixserver.gpg" | gpg --dearmor -o /etc/apt/keyrings/apt-64b.gpg
            echo "deb [signed-by=/etc/apt/keyrings/apt-64b.gpg] ${APT_URL} stable main" \
                > /etc/apt/sources.list.d/led-cube.list
            apt-get update -qq
            apt-get install -y -qq libcube-dev >/dev/null
        fi

        # Copy the source out of the read-only mount into a clean build tree.
        mkdir -p /build/apptemplate
        rsync -a --exclude=build/ --exclude=dist/ --exclude=.git/ /src/ /build/apptemplate/
        cd /build/apptemplate
        DEB_BUILD_OPTIONS="parallel=$(nproc)" dpkg-buildpackage -b -us -uc

        # dpkg-buildpackage writes artifacts to the parent directory.
        cp /build/*.deb /out/ 2>/dev/null || true
        echo "--- produced ---"
        ls -1 /out
    '

echo "==> Artifacts in ${OUT}:"
ls -l "${OUT}"

if [[ "${DEPLOY}" != 1 ]]; then
    exit 0
fi

# ── Deploy to the cube device ────────────────────────────────────────────────
APP_DEB="$(ls -1t "${OUT}"/cube-app-apptemplate_*_arm64.deb 2>/dev/null | head -1 || true)"
if [[ -z "${APP_DEB}" ]]; then
    echo "error: no cube-app-apptemplate .deb found in ${OUT}" >&2
    exit 1
fi

base="$(basename "${APP_DEB}")"
echo "==> Deploying to ${CUBE_HOST}: ${base}"
scp "${APP_DEB}" "${CUBE_HOST}:/tmp/${base}"

# dpkg -i reinstalls even the same version (so re-deploying while iterating
# works); apt-get -f resolves the libcube2 runtime dependency.
ssh "${CUBE_HOST}" "sudo dpkg -i /tmp/${base} || sudo apt-get install -f -y; rm -f /tmp/${base}"

echo "==> Installed on ${CUBE_HOST}:"
ssh "${CUBE_HOST}" "dpkg-query -W -f='  \${Package} \${Version} \${Architecture}\n' cube-app-apptemplate 2>/dev/null"

echo "==> Note: cubed only scans for NEW apps at startup/SIGHUP — after the first install run:"
echo "    ssh ${CUBE_HOST} 'sudo systemctl kill -s HUP cubed'"
echo "    then relaunch: ssh ${CUBE_HOST} 'cubectl launch apptemplate'"
