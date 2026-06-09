#!/usr/bin/env bash
set -euo pipefail

# Build the cube-app-apptemplate Debian package (.deb) inside a Debian-trixie
# container, mirroring how libcube and cube-example-apps build, and optionally
# deploy it to the cube device.
#
#   ./scripts/build-deb.sh                       # build arm64 (the cube device)
#   ./scripts/build-deb.sh amd64                 # fast local sanity build
#   ./scripts/build-deb.sh arm64 --deploy        # build + install on the cube
#   ./scripts/build-deb.sh --deploy --host cube@10.0.0.5
#   CUBE_HOST=cube@10.0.0.5 ./scripts/build-deb.sh --deploy
#
# arm64 builds run under QEMU emulation (requires binfmt/qemu-user-static on the
# host). Artifacts land in dist/<arch>/.
#
# Prerequisite: the matching libcube2 + libcube-dev .debs must already exist in
# ../libcube/dist/<arch>/ (run libcube/scripts/build-deb.sh first). They are
# installed into the build container so this package can link against libcube.

CUBE_HOST="${CUBE_HOST:-cube@192.168.188.154}"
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

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LIBCUBE_ROOT="$(cd "${REPO_ROOT}/../libcube" && pwd)"
DOCKER_DIR="$(cd "${REPO_ROOT}/../docker" && pwd)"
IMAGE="cube-build:latest"
OUT="${REPO_ROOT}/dist/${TAG}"
mkdir -p "${OUT}"

# Verify the prerequisite libcube dependency packages exist.
LIBCUBE_DEV_DEB="$(ls -1t "${LIBCUBE_ROOT}/dist/${TAG}"/libcube-dev_*_"${TAG}".deb 2>/dev/null | head -1 || true)"
LIBCUBE_RUNTIME_DEB="$(ls -1t "${LIBCUBE_ROOT}/dist/${TAG}"/libcube2_*_"${TAG}".deb 2>/dev/null | head -1 || true)"
if [[ -z "${LIBCUBE_DEV_DEB}" || -z "${LIBCUBE_RUNTIME_DEB}" ]]; then
    echo "error: prerequisite libcube packages not found in ${LIBCUBE_ROOT}/dist/${TAG}/" >&2
    echo "Build libcube first for ${TAG}: (cd ${LIBCUBE_ROOT} && ./scripts/build-deb.sh ${TAG})" >&2
    exit 1
fi

echo "==> Building toolchain image (native host)"
docker build -t "${IMAGE}" "${DOCKER_DIR}"

# Ensure persistent ccache directory exists on the host
mkdir -p "${REPO_ROOT}/.ccache"

echo "==> Building .deb in container"
docker run --rm \
    -v "${REPO_ROOT}:/src:ro" \
    -v "${REPO_ROOT}/.ccache:/ccache" \
    -v "${LIBCUBE_ROOT}:/libcube:ro" \
    -v "${OUT}:/out" \
    "${IMAGE}" bash -euo pipefail -c '
        export CCACHE_DIR=/ccache
        export CCACHE_MAXSIZE=10G

        # Copy the source out of the read-only mount into a clean build tree.
        rsync -a \
            --exclude=build/ --exclude=dist/ --exclude=.git/ \
            --exclude=.claude/ --exclude=.antigravitycli/ \
            --exclude=.ccache/ \
            /src/ /build/apptemplate/

        # Install the pre-built libcube packages (build artifacts, not in image).
        dpkg -i /libcube/dist/'"${TAG}"'/libcube2_*_'"${TAG}"'.deb \
                /libcube/dist/'"${TAG}"'/libcube-dev_*_'"${TAG}"'.deb

        cd /build/apptemplate
        if [[ "'"${TAG}"'" == "arm64" ]]; then
            DEB_BUILD_OPTIONS="parallel=$(nproc)" dpkg-buildpackage -aarm64 -b -us -uc
        else
            DEB_BUILD_OPTIONS="parallel=$(nproc)" dpkg-buildpackage -b -us -uc
        fi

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

echo "==> Note: relaunch the app to pick up the new binary:"
echo "    ssh ${CUBE_HOST} 'cubectl stop apptemplate; cubectl launch apptemplate'"
