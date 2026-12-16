#!/bin/bash
# usage: finalize.sh <job>
set -euo pipefail
JOB=$1; IMG=localhost/wafer-space-precheck:1.8.2-verified
D=$HOME/rv32e_ws/precheck_182/final_$JOB
mkdir -p "$(dirname "$D")"
mkdir "$D"
cd "$D"
if [ "$JOB" = "rv32e_oldnet_newlib_hm20" ]; then
    scp "${PNR_SOURCE:?Set PNR_SOURCE}/sc-dc-padring-osu1/work/iofix_write_gds/outputs/chip_top.gds.gz" .
    echo "5016275c18f19f25f6b347334d41aadb21a09a3cbd51ae57e3189ac5549def18  chip_top.gds.gz" | sha256sum -c -
else
    scp ${PNR_SOURCE:?Set PNR_SOURCE}/sc-dc-padring-osu1/build/chip_top/$JOB/write.gds/0/outputs/chip_top.gds.gz .
fi
sha256sum chip_top.gds.gz | tee raw.sha256
podman run --rm --network=none -v $D:/w:rw $IMG sh -c '
set -e; T=$PDK_ROOT/$PDK/libs.tech/klayout/tech
python3 $T/scripts/sealring.py --input /w/chip_top.gds.gz --output /w/sealed.gds --die-width 3932 --die-height 5122
klayout -b -zz -r $T/scripts/fill_all.rb -rd input=/w/sealed.gds -rd output=/w/filled.gds -rd Metal2_ignore_active=true -rd threads=8 > /w/fill.log 2>&1
klayout -b -zz -r $T/drc/gf180mcu.drc -rd input=/w/filled.gds -rd topcell=chip_top -rd report=/w/density.lyrdb -rd decks=density -rd variant=gf180mcuD -rd thr=8 > /w/density.log 2>&1'
grep -E "ratio:|DRC RESULT" density.log | sed 's/^.*) : //'
sha256sum filled.gds | tee filled.sha256
