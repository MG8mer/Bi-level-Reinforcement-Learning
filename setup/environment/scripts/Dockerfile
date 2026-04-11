# Dockerfile for reproducing the NeurIPS 2025 "Bi-level RL" Walker "Ours" run.
#
# Base: Ubuntu 20.04 linux/amd64. The repo targets Linux x86_64 and will not
# run natively on arm64 (see setup/environment/notes/apple_silicon_incompatibility.md).
#
# Build from the repo root:
#   docker build -f setup/environment/scripts/Dockerfile -t bilevel-rl:mrn .
#
# Run (CPU):
#   docker run --rm -it -v "$PWD":/workspace -w /workspace bilevel-rl:mrn bash
# Run (GPU):
#   docker run --rm -it --gpus all -v "$PWD":/workspace -w /workspace bilevel-rl:mrn bash
#
# Inside the container, a conda env named `mrn` is pre-built and auto-activated
# on bash login. The smoke test at setup/environment/scripts/smoke_test.py
# should pass out of the box.

FROM --platform=linux/amd64 ubuntu:20.04

ENV DEBIAN_FRONTEND=noninteractive \
    TZ=Etc/UTC \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    PATH=/opt/conda/bin:/opt/conda/envs/mrn/bin:$PATH

# ---------- System libraries ----------
# - build tools for the mujoco_py cython build
# - GL / OSMesa / GLFW for MuJoCo rendering
# - libGL.so symlink that mujoco_py expects at import time
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential gcc g++ make cmake git wget curl ca-certificates \
        unzip bzip2 xz-utils patchelf \
        libosmesa6-dev libgl1-mesa-glx libgl1-mesa-dev libglew-dev libglfw3 \
        libegl1 libopengl0 \
        libx11-6 libxrandr2 libxinerama1 libxcursor1 libxi6 libxext6 \
        libglib2.0-0 libsm6 libxrender1 \
    && ln -sf /usr/lib/x86_64-linux-gnu/libGL.so.1 /usr/lib/x86_64-linux-gnu/libGL.so \
    && rm -rf /var/lib/apt/lists/*

# ---------- Miniconda ----------
RUN wget -q https://repo.anaconda.com/miniconda/Miniconda3-py39_4.12.0-Linux-x86_64.sh \
        -O /tmp/miniconda.sh \
 && bash /tmp/miniconda.sh -b -p /opt/conda \
 && rm /tmp/miniconda.sh \
 && /opt/conda/bin/conda config --set always_yes yes --set changeps1 no \
 && /opt/conda/bin/conda clean -afy

# ---------- MuJoCo 2.0 + mjkey + MuJoCo 2.1 ----------
# Install both MuJoCo versions under /root/.mujoco. custom_dmcontrol needs 2.0,
# mujoco_py 2.1.2.14 (pulled by metaworld) needs 2.1.
RUN mkdir -p /root/.mujoco \
 && cd /root/.mujoco \
 && wget -q https://www.roboti.us/download/mujoco200_linux.zip \
 && unzip -q mujoco200_linux.zip && rm mujoco200_linux.zip \
 && wget -q https://www.roboti.us/file/mjkey.txt \
 && wget -q https://github.com/deepmind/mujoco/releases/download/2.1.0/mujoco210-linux-x86_64.tar.gz \
 && tar -xzf mujoco210-linux-x86_64.tar.gz && rm mujoco210-linux-x86_64.tar.gz

ENV MUJOCO_PY_MUJOCO_PATH=/root/.mujoco/mujoco210 \
    LD_LIBRARY_PATH=/root/.mujoco/mujoco210/bin:/root/.mujoco/mujoco200_linux/bin:/usr/lib/nvidia \
    MJLIB_PATH=/root/.mujoco/mujoco200_linux/bin/libmujoco200.so \
    MJKEY_PATH=/root/.mujoco/mjkey.txt

# ---------- Conda env ----------
COPY setup/environment/scripts/conda_env_mrn.yml /tmp/conda_env_mrn.yml
RUN conda env create -f /tmp/conda_env_mrn.yml \
 && conda clean -afy

# Make `conda activate mrn` happen automatically in interactive bash shells
RUN echo "source /opt/conda/etc/profile.d/conda.sh" >> /root/.bashrc \
 && echo "conda activate mrn" >> /root/.bashrc

# ---------- Repo-specific editable installs ----------
# We install these at image build time so the container is ready to run the
# smoke test without an extra setup pass. The repo itself is expected to be
# bind-mounted at /workspace at `docker run` time; the editable installs here
# target a *throwaway* copy of the source that gets overlaid by the bind mount.
# That is fine: the python packages installed below are resolved by name
# (dm_control, dmc2gym, stable_baselines3, metaworld) and use the bind-mounted
# source at runtime via the site-packages .egg-link file.
WORKDIR /build
COPY . /build
SHELL ["/bin/bash", "-lc"]
RUN source /opt/conda/etc/profile.d/conda.sh \
 && conda activate mrn \
 && pip install --no-cache-dir \
        "gym==0.21.0" "protobuf<3.20" "cloudpickle==1.6.0" "pandas" "psutil" \
 && pip install --no-cache-dir -e /build \
 && pip install --no-cache-dir -e /build/custom_dmcontrol \
 && pip install --no-cache-dir -e /build/custom_dmc2gym \
 && pip install --no-cache-dir \
        "git+https://github.com/rlworkgroup/metaworld.git@04be337a12305e393c0caf0cbf5ec7755c7c8feb" \
 && pip install --no-cache-dir pybullet termcolor

WORKDIR /workspace
CMD ["bash", "-l"]
