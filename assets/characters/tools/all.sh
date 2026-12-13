#!/bin/bash
cd /workspace
bash setup.sh > setup.log 2>&1
bash setup2.sh > setup2.log 2>&1
bash setup3.sh > setup3.log 2>&1
apt-get update -qq >/dev/null 2>&1; apt-get install -y -qq libopengl0 libglu1-mesa libegl1 libxi6 libxkbcommon0 libsm6 libgl1 libxrender1 libxxf86vm1 libxfixes3 >/dev/null 2>&1
cd /workspace/Hunyuan3D-2.1
python - <<'PY'
p="hy3dpaint/DifferentiableRenderer/mesh_utils.py"
s=open(p).read()
if "bpy = None" not in s:
    s=s.replace("import bpy\n","try:\n    import bpy\nexcept ImportError:\n    bpy = None\n",1); open(p,"w").write(s)
print("bpy patched")
PY
pip install -q fast_simplification 2>&1 | grep -v notice | tail -1
sed -i "s/courent = courent.simplify_quadric_decimation(target_count)/courent = courent.simplify_quadric_decimation(face_count=target_count)/" hy3dpaint/utils/simplify_mesh_utils.py
grep -c "face_count=target" hy3dpaint/utils/simplify_mesh_utils.py
cp /workspace/gen.py /workspace/Hunyuan3D-2.1/gen.py
python -c "
import sys; sys.path.insert(0,'hy3dpaint'); sys.path.insert(0,'hy3dshape')
from hy3dshape.pipelines import Hunyuan3DDiTFlowMatchingPipeline
from textureGenPipeline import Hunyuan3DPaintPipeline
import torch; print('imports ok', torch.cuda.is_available())
" 2>&1 | grep -v Warning | tail -4
/workspace/blender/blender --version 2>&1 | head -1
pip uninstall -y -q onnxruntime-gpu >/dev/null 2>&1; pip install -q "onnxruntime==1.22.1" >/dev/null 2>&1; python -c "import onnxruntime as o; print(\"ort\", o.__version__)"
echo ALL_DONE
