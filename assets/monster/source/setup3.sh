#!/bin/bash
export PATH=/usr/local/cuda/bin:$PATH CUDA_HOME=/usr/local/cuda PIP_CACHE_DIR=/workspace/pipcache
cd /workspace/Hunyuan3D-2.1
pip install --ignore-installed blinker 2>&1 | tail -1
pip install "numpy==1.26.4" "scipy==1.14.1" "opencv-python==4.10.0.84" "scikit-image==0.24.0" "pandas==2.2.2" ninja pybind11 \
  "transformers==4.46.0" "diffusers==0.30.0" "accelerate==1.1.1" "pytorch-lightning==1.9.5" "huggingface-hub==0.30.2" safetensors einops \
  imageio rembg onnxruntime-gpu trimesh pymeshlab pygltflib xatlas open3d omegaconf pyyaml configargparse tqdm psutil cupy-cuda12x \
  torchmetrics pydantic timm torchdiffeq 2>&1 | grep -iE "^error|Successfully installed|conflict" | cut -c1-400
python -c "import numpy, scipy, cv2; print('np', numpy.__version__, 'scipy', scipy.__version__, 'cv2', cv2.__version__)"
F=$(python -c "import importlib.util,os; s=importlib.util.find_spec('basicsr'); print(os.path.join(os.path.dirname(s.origin),'data','degradations.py'))"); sed -i 's/torchvision.transforms.functional_tensor/torchvision.transforms.functional/' "$F"; grep -n "functional" "$F" | head -2
cd hy3dpaint/DifferentiableRenderer
c++ -O3 -Wall -shared -std=c++11 -fPIC $(python -m pybind11 --includes) mesh_inpaint_processor.cpp -o mesh_inpaint_processor$(python -c "import sysconfig; print(sysconfig.get_config_var('EXT_SUFFIX'))") 2>&1 | tail -3
ls *.so; cd ../..
python -c "import numpy, torch, cupy, pymeshlab, open3d, xatlas, basicsr, realesrgan, custom_rasterizer, rembg; print('imports ok')" 2>&1 | tail -2
echo SETUP3_DONE
