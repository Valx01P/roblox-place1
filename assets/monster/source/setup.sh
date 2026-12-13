#!/bin/bash
set -x
export PATH=/usr/local/cuda/bin:$PATH CUDA_HOME=/usr/local/cuda TORCH_CUDA_ARCH_LIST="12.0" MAX_JOBS=32
export HF_HOME=/workspace/hf PIP_CACHE_DIR=/workspace/pipcache
cd /workspace
[ -d Hunyuan3D-2.1 ] || git clone --depth 1 https://github.com/Tencent-Hunyuan/Hunyuan3D-2.1
cd Hunyuan3D-2.1
cat requirements.txt
grep -viE '^(torch|torchvision|torchaudio|bpy)([=<> ]|$)' requirements.txt > /workspace/req.txt
pip install -r /workspace/req.txt 2>&1 | tail -20
pip install "huggingface_hub[hf_transfer]" 2>&1 | tail -2
echo "=== rasterizer"
cd hy3dpaint/custom_rasterizer && pip install --no-build-isolation -e . 2>&1 | tail -8; cd ../..
echo "=== mesh painter"
cd hy3dpaint/DifferentiableRenderer && bash compile_mesh_painter.sh 2>&1 | tail -8; cd ../..
mkdir -p hy3dpaint/ckpt && wget -q -O hy3dpaint/ckpt/RealESRGAN_x4plus.pth https://github.com/xinntao/Real-ESRGAN/releases/download/v0.1.0/RealESRGAN_x4plus.pth; ls -la hy3dpaint/ckpt
echo "=== weights"
HF_HUB_ENABLE_HF_TRANSFER=1 python -c "
from huggingface_hub import snapshot_download
p=snapshot_download('tencent/Hunyuan3D-2.1'); print(p)
" 2>&1 | tail -3
python -c "from huggingface_hub import snapshot_download; print(snapshot_download('facebook/dinov2-giant'))" 2>&1 | tail -1
echo "=== blender"
cd /workspace && [ -d blender ] || (wget -q https://download.blender.org/release/Blender4.5/blender-4.5.3-linux-x64.tar.xz && tar xf blender-4.5.3-linux-x64.tar.xz && mv blender-4.5.3-linux-x64 blender && rm blender-4.5.3-linux-x64.tar.xz)
apt-get install -y -qq libxi6 libxkbcommon0 libsm6 libgl1 libxrender1 libxxf86vm1 libxfixes3 >/dev/null 2>&1
/workspace/blender/blender --version | head -1
du -sh /workspace/* 2>/dev/null
echo SETUP_DONE
