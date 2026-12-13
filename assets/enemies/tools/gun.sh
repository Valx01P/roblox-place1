#!/bin/bash
# gun.sh <Name> <image base> <tris> : a prop from a white-backdrop photo (no slab passes, no face fix).
# Waits for the pod's current v2.sh run first.
cd /workspace; export HF_HOME=/workspace/hf; NAME=$1; IMG=$2; TRIS=$3; out=/workspace/out/$NAME
while pgrep -f "^bash v2.sh" > /dev/null; do sleep 10; done
P=/workspace/Hunyuan3D-2.1
(cd $P && python /workspace/whitecut.py /workspace/in/$IMG.png /workspace/in/${IMG}_cut.png) >> status.txt 2>&1
(cd $P && NODESLAB=1 PRE_RGBA=1 python gen.py /workspace/in/${IMG}_cut.png $out 1234 512 > /workspace/gen_$NAME.log 2>&1)
if grep -q "^textured" gen_$NAME.log; then echo "GUN_GEN_DONE $NAME $(date +%T)" >> status.txt; else echo "GUN_GEN_FAIL $NAME $(date +%T)" >> status.txt; exit 1; fi
NOSLAB=1 NAME=$NAME ./blender/blender -b -P proc.py -- $out/textured.obj $out/final $TRIS 5.6 $out/shape.glb > proc_$NAME.log 2>&1
echo "GUN_DONE $NAME $(ls $out/final/*.glb 2>/dev/null | wc -l) $(date +%T)" >> status.txt
