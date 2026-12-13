#!/bin/bash
export PATH=/usr/local/cuda/bin:$PATH CUDA_HOME=/usr/local/cuda TORCH_CUDA_ARCH_LIST="12.0" MAX_JOBS=32 PIP_CACHE_DIR=/workspace/pipcache
cd /workspace/Hunyuan3D-2.1
pip install "numpy==1.26.4" ninja pybind11 "transformers==4.46.0" "diffusers==0.30.0" "accelerate==1.1.1" "pytorch-lightning==1.9.5" \
  "huggingface-hub==0.30.2" safetensors scipy einops pandas "opencv-python==4.10.0.84" imageio scikit-image rembg onnxruntime-gpu \
  trimesh pymeshlab pygltflib xatlas open3d omegaconf pyyaml configargparse tqdm psutil cupy-cuda12x torchmetrics pydantic timm torchdiffeq 2>&1 | tail -4
pip install --no-build-isolation basicsr==1.4.2 realesrgan==0.3.0 2>&1 | tail -3
pip install "numpy==1.26.4" 2>&1 | tail -1
F=$(python -c "import basicsr, os; print(os.path.join(os.path.dirname(basicsr.__file__),'data','degradations.py'))"); sed -i 's/torchvision.transforms.functional_tensor/torchvision.transforms.functional/' "$F"
echo "=== mesh painter"
cd hy3dpaint/DifferentiableRenderer && cat compile_mesh_painter.sh && bash compile_mesh_painter.sh 2>&1 | tail -5; ls *.so 2>/dev/null; cd ../..
python -c "import numpy, torch, cupy, pymeshlab, open3d, xatlas, basicsr, realesrgan, custom_rasterizer; print('imports ok', numpy.__version__)" 2>&1 | tail -2
/workspace/blender/blender --version 2>&1 | head -1
echo SETUP2_DONE
