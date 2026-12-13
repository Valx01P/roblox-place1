#!/bin/bash
# usage: postproc.sh <Name> <tris> <face|bat|rat|none> [skipproc]
# Re-runs the Blender pass (slab removal etc.), then fixes the face (humanoids) or cuts the creature
# into pieces (bat/rat). Results: out/<Name>/fixed/<name>.glb or out/<Name>/split/<name>.glb.
cd /workspace; NAME=$1; TRIS=$2; MODE=$3; out=/workspace/out/$NAME
lower=$(echo $NAME | tr 'A-Z' 'a-z')
if [ "$4" != skipproc ]; then
  NAME=$NAME ./blender/blender -b -P proc.py -- $out/textured.obj $out/final $TRIS 5.6 $out/shape.glb > proc_$NAME.log 2>&1
fi
case $MODE in
  face) ./blender/blender -b -P facefix.py -- $out/final/$lower.glb $out/input_rgba.png $out/fixed $NAME > facefix_$NAME.log 2>&1 ;;
  bat|rat) mkdir -p $out/split; ./blender/blender -b -P split.py -- $out/final/$lower.glb $out/split/$lower.glb $MODE > split_$NAME.log 2>&1 ;;
esac
echo "POST_DONE $NAME $MODE $(ls $out/fixed/*.glb $out/split/*.glb 2>/dev/null | wc -l) $(date +%T)" >> status.txt
