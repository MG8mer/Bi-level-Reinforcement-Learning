#!/usr/bin/env bash
#
# Wrapper that runs the python smoke test with the correct MuJoCo env vars
# and from the repo root (so `import utils` finds the repo's utils.py).

set -euo pipefail

# Resolve repo root (two levels up from this script)
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "${HERE}/../../.." && pwd)"
cd "${REPO_ROOT}"

# MuJoCo env vars (idempotent; override anything inherited)
export MUJOCO_PY_MUJOCO_PATH="${MUJOCO_PY_MUJOCO_PATH:-$HOME/.mujoco/mujoco210}"
export LD_LIBRARY_PATH="$HOME/.mujoco/mujoco210/bin:$HOME/.mujoco/mujoco200_linux/bin:${LD_LIBRARY_PATH:-}"
export MJLIB_PATH="${MJLIB_PATH:-$HOME/.mujoco/mujoco200_linux/bin/libmujoco200.so}"
export MJKEY_PATH="${MJKEY_PATH:-$HOME/.mujoco/mjkey.txt}"

python setup/environment/scripts/smoke_test.py
