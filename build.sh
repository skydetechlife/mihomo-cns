#!/usr/bin/env bash
# Build a CNS-enabled mihomo binary from upstream source + this patch.
# Env: GOOS GOARCH VERSION UPSTREAM_REF USE_DOCKER GO_IMAGE WORK OUT
set -euo pipefail

ROOT=$(cd "$(dirname "$0")" && pwd)
GOOS=${GOOS:-android}
GOARCH=${GOARCH:-arm64}
VERSION=${VERSION:-v1.19.35-cns}
UPSTREAM_REF=${UPSTREAM_REF:-v1.19.35}
USE_DOCKER=${USE_DOCKER:-1}
GO_IMAGE=${GO_IMAGE:-golang:1.27.1}
WORK=${WORK:-$ROOT/.build}
OUT=${OUT:-$ROOT/dist/mihomo-${GOOS}-${GOARCH}}

rm -rf "$WORK"
mkdir -p "$WORK" "$(dirname "$OUT")"
echo "==> fetching mihomo ${UPSTREAM_REF}"
curl -fsSL "https://codeload.github.com/MetaCubeX/mihomo/tar.gz/refs/tags/${UPSTREAM_REF}" | tar xz -C "$WORK"
SRC=$(find "$WORK" -mindepth 1 -maxdepth 1 -type d | head -1)

echo "==> applying CNS patch"
( cd "$SRC" && patch -p1 --batch < "$ROOT/patch/v1.19.35-cns.patch" )

echo "==> building ${GOOS}/${GOARCH}"
mkdir -p "$SRC/out"
if [ "$USE_DOCKER" = "1" ]; then
  docker run --rm -e GOOS -e GOARCH -e VERSION -e CGO_ENABLED=0 \
    -v "$SRC":/src -w /src "$GO_IMAGE" sh -c '
      go build -buildvcs=false -tags with_gvisor -trimpath \
        -ldflags "-s -w -X github.com/metacubex/mihomo/constant.Version=${VERSION} -X github.com/metacubex/mihomo/constant.BuildTime=$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
        -o out/mihomo .'
else
  ( cd "$SRC" && CGO_ENABLED=0 go build -buildvcs=false -tags with_gvisor -trimpath \
      -ldflags "-s -w -X github.com/metacubex/mihomo/constant.Version=${VERSION}" -o out/mihomo . )
fi
mv "$SRC/out/mihomo" "$OUT"
sha256sum "$OUT" > "$OUT.sha256"
ls -l "$OUT"
cat "$OUT.sha256"
echo "==> done: $OUT"
