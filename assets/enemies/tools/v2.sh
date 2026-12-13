#!/bin/bash
# v2.sh <Name> <image base> <tris> : regenerate a humanoid from a clean white-backdrop cut-out.
cd /workspace; export HF_HOME=/workspace/hf; NAME=$1; IMG=$2; TRIS=$3
P=/workspace/Hunyuan3D-2.1
[ -d out/${NAME}_v1 ] || cp -r out/$NAME out/${NAME}_v1
(cd $P && python /workspace/alphacut.py /workspace/in/$IMG.png /workspace/in/${IMG}_cut.png) >> status.txt 2>&1
rm -f out/$NAME/POST_OK out/$NAME/shape.glb out/$NAME/shape_raw.glb
(cd $P && PRE_RGBA=1 python gen.py /workspace/in/${IMG}_cut.png /workspace/out/$NAME 1234 512 > /workspace/gen_${NAME}_v2.log 2>&1)
if grep -q "^textured" gen_${NAME}_v2.log; then echo "V2_GEN_DONE $NAME $(date +%T)" >> status.txt; else echo "V2_GEN_FAIL $NAME $(date +%T)" >> status.txt; exit 1; fi
bash postproc.sh $NAME $TRIS face
echo "V2_DONE $NAME $(date +%T)" >> status.txt
