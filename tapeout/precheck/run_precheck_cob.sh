#!/bin/bash

: "${PDK_DIR:?Set PDK_DIR to the required PDK directory}"
PDK_DIR=$(realpath -e "$PDK_DIR") || exit 1
test -d "$PDK_DIR/gf180mcuD" || exit 1

cd "$(dirname "$0")" || exit 1

podman run --rm --network=none --pull=never \
    -v "$PWD:/data:rw" \
    -v "$PDK_DIR:/pdk:ro" \
    -e PDK_ROOT=/pdk \
    -e PDK=gf180mcuD \
    "ghcr.io/wafer-space/gf180mcu-precheck:1.8.3" \
    python3 precheck.py \
    --input /data/filled.gds \
    --top chip_top \
    --dir /data \
    --slot 0p5x1 \
    --threads 8 \
    --workers 2 --cob

rc=$?

echo "$rc" > exit_code.txt

echo "PRECHECK EXIT CODE: $rc"

exit "$rc"
