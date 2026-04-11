#!/usr/bin/env bash
#
# End-to-end bare-metal provisioning script for a blank Ubuntu 20.04 / 22.04
# x86_64 host with miniconda already installed. Runs the full path described
# in setup/environment/notes/environment_repro.md §4b.
#
# Usage (from the repo root):
#
#   bash setup/environment/scripts/provision_linux.sh
#
# Idempotent: re-running is safe.

set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "${HERE}/../../.." && pwd)"
cd "${REPO_ROOT}"

echo "==> 1. System packages"
if command -v apt-get >/dev/null 2>&1; then
  sudo apt-get update
  sudo apt-get install -y --no-install-recommends \
      build-essential gcc g++ make cmake git wget curl ca-certificates \
      unzip bzip2 xz-utils patchelf \
      libosmesa6-dev libgl1-mesa-glx libgl1-mesa-dev libglew-dev libglfw3 \
      libegl1 libopengl0 \
      libx11-6 libxrandr2 libxinerama1 libxcursor1 libxi6 libxext6 \
      libglib2.0-0 libsm6 libxrender1
  sudo ln -sf /usr/lib/x86_64-linux-gnu/libGL.so.1 /usr/lib/x86_64-linux-gnu/libGL.so
else
  echo "WARNING: apt-get not found — install the equivalent libs for your distro by hand."
fi

echo "==> 2. MuJoCo 2.0 and 2.1"
bash "${HERE}/install_mujoco.sh"

echo "==> 3. Conda env 'mrn'"
if ! command -v conda >/dev/null 2>&1; then
  echo "ERROR: conda not on PATH. Install miniconda first."
  exit 1
fi
# shellcheck disable=SC1091
source "$(conda info --base)/etc/profile.d/conda.sh"
if conda env list | awk '{print $1}' | grep -qx mrn; then
  echo "    env 'mrn' already exists — skipping create"
else
  conda env create -f "${HERE}/conda_env_mrn.yml"
fi
conda activate mrn

echo "==> 4. Editable / pinned pip installs"
pip install --no-cache-dir \
    "gym==0.21.0" "protobuf<3.20" "cloudpickle==1.6.0" "pandas" "psutil"
pip install --no-cache-dir -e "${REPO_ROOT}"
pip install --no-cache-dir -e "${REPO_ROOT}/custom_dmcontrol"
pip install --no-cache-dir -e "${REPO_ROOT}/custom_dmc2gym"
pip install --no-cache-dir \
    "git+https://github.com/rlworkgroup/metaworld.git@04be337a12305e393c0caf0cbf5ec7755c7c8feb"
pip install --no-cache-dir pybullet termcolor

echo "==> 5. Env vars (add to ~/.bashrc if you want them persistent)"
cat <<'EOF'

  export MUJOCO_PY_MUJOCO_PATH=$HOME/.mujoco/mujoco210
  export LD_LIBRARY_PATH=$HOME/.mujoco/mujoco210/bin:$HOME/.mujoco/mujoco200_linux/bin:$LD_LIBRARY_PATH
  export MJLIB_PATH=$HOME/.mujoco/mujoco200_linux/bin/libmujoco200.so
  export MJKEY_PATH=$HOME/.mujoco/mjkey.txt

EOF

echo "==> 6. Smoke test"
bash "${HERE}/smoke_test.sh"
