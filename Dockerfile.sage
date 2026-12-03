# PyTorch's versions and Sage Attention, compiled once from thu-ml's own source (no third-party wheels).
# The build workflow makes this image only when this file changes (tag sage-<hash of this file>), and the main
# Dockerfile copies /wheels from it: torch.txt (the exact torch, torchvision, torchaudio) and the Sage wheel.
#
# To move to a newer PyTorch or Sage: change TORCH or SAGE_REF below and push; the next build compiles again.
# GPUs: A100 (8.0), A40/3090 (8.6), L40S/4090 (8.9), H100/H200 (9.0), B200 (10.0), RTX 5090/PRO 6000 (12.0).
FROM nvidia/cuda:13.0.1-devel-ubuntu24.04 AS build
ARG TORCH=2.14.1
ARG SAGE_REF=cd00653
ENV DEBIAN_FRONTEND=noninteractive PIP_NO_CACHE_DIR=1 PATH=/opt/venv/bin:$PATH
RUN apt-get update && apt-get install -y --no-install-recommends python3 python3-venv python3-dev git \
    && rm -rf /var/lib/apt/lists/* \
    && python3 -m venv /opt/venv && pip install --upgrade pip wheel setuptools ninja packaging \
    && pip install "torch==${TORCH}" torchvision torchaudio --index-url https://download.pytorch.org/whl/cu130 \
    && mkdir -p /wheels && pip freeze | grep -iE "^(torch|torchvision|torchaudio)==" > /wheels/torch.txt \
    && cat /wheels/torch.txt
# PyTorch's headers now need C++20; Sage's setup still asks for C++17. One compile at a time: GitHub's runner has
# 7 GB of memory, and the Hopper kernels alone need most of it.
RUN git clone https://github.com/thu-ml/SageAttention.git /tmp/sage && cd /tmp/sage && git checkout ${SAGE_REF} \
    && sed -i 's/-std=c++17/-std=c++20/g' setup.py \
    && TORCH_CUDA_ARCH_LIST="8.0;8.6;8.9;9.0;10.0;12.0" MAX_JOBS=1 NVCC_THREADS=1 \
       pip wheel . --no-build-isolation --no-deps -w /wheels \
    && ls -la /wheels

FROM scratch
COPY --from=build /wheels /wheels
