#!/bin/bash

cd "$(dirname "$0")" || exit 1

podman run --rm --network=none --pull=never \
    -v "$PWD:/data:rw" \
    -v "$HOME/rv32e_ws/pdk_354ca965/ciel/gf180mcu/versions/354ca965b3ea7bc881dc849e27f00d1e1d7a2376:/pdk:ro" \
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
