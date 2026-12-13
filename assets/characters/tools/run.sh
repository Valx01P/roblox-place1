#!/bin/bash
# usage: run.sh <name> <Name> [seed]
n=$1; N=$2; seed=${3:-1234}
export HF_HOME=/workspace/hf
cd /workspace/Hunyuan3D-2.1
python gen.py /workspace/${n}_apose.png /workspace/out/${n}_s${seed} $seed 512 > /workspace/gen_${n}_s${seed}.log 2>&1
cd /workspace
NAME=$N ./blender/blender -b -P proc.py -- out/${n}_s${seed}/textured.obj out/${n}_s${seed}/final 19000 5.6 out/${n}_s${seed}/shape.glb > proc_${n}_s${seed}.log 2>&1
cd out/${n}_s${seed}/final && python -c "
from PIL import Image
ims=[Image.open(f'prev_{x}.png').convert('RGB') for x in ('front','side','q','back')]
face=Image.open('prev_face.png').convert('RGB').resize((640,640))
o=Image.new('RGB',(512*4+640,640),(40,40,40)); [o.paste(im,(512*i,0)) for i,im in enumerate(ims)]; o.paste(face,(2048,0)); o.save('all.jpg', quality=88)
"
echo RUN_DONE $n $seed
