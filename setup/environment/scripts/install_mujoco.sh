#!/usr/bin/env bash
#
# Install both MuJoCo builds the repo needs:
#   1. MuJoCo 2.0 at ~/.mujoco/mujoco200_linux/  (used by custom_dmcontrol)
#   2. MuJoCo 2.1 at ~/.mujoco/mujoco210/        (used by mujoco_py 2.1.2.14,
#                                                  pulled in transitively by
#                                                  `import metaworld` in utils.py)
#
# Plus the legacy license key at ~/.mujoco/mjkey.txt. The roboti.us license
# was released as free-for-all by DeepMind in 2021; mjkey.txt is still
# required by libmujoco200 at load time.
#
# Runs on Linux x86_64. Idempotent: will skip any step that is already done.

set -euo pipefail

MUJOCO_DIR="${HOME}/.mujoco"
mkdir -p "${MUJOCO_DIR}"
cd "${MUJOCO_DIR}"

# ---------- MuJoCo 2.0 ----------
if [[ ! -f "${MUJOCO_DIR}/mujoco200_linux/bin/libmujoco200.so" ]]; then
  echo "[install_mujoco] fetching MuJoCo 2.0 linux x86_64"
  # Primary: roboti.us mirror (still alive as of 2026-04). If this URL
  # rotates, a known-good mirror is the OpenAI mujoco-py release tarball.
  wget -q https://www.roboti.us/download/mujoco200_linux.zip -O /tmp/mujoco200_linux.zip
  unzip -q /tmp/mujoco200_linux.zip -d "${MUJOCO_DIR}"
  rm /tmp/mujoco200_linux.zip
else
  echo "[install_mujoco] MuJoCo 2.0 already present at ${MUJOCO_DIR}/mujoco200_linux"
fi

# ---------- MuJoCo 2.0 license key ----------
if [[ ! -f "${MUJOCO_DIR}/mjkey.txt" ]]; then
  echo "[install_mujoco] fetching mjkey.txt (free license since 2021)"
  wget -q https://www.roboti.us/file/mjkey.txt -O "${MUJOCO_DIR}/mjkey.txt"
else
  echo "[install_mujoco] mjkey.txt already present"
fi

# ---------- MuJoCo 2.1 ----------
if [[ ! -f "${MUJOCO_DIR}/mujoco210/bin/libmujoco210.so" ]]; then
  echo "[install_mujoco] fetching MuJoCo 2.1 linux x86_64 (DeepMind release)"
  wget -q https://github.com/deepmind/mujoco/releases/download/2.1.0/mujoco210-linux-x86_64.tar.gz \
       -O /tmp/mujoco210.tar.gz
  tar -xzf /tmp/mujoco210.tar.gz -C "${MUJOCO_DIR}"
  rm /tmp/mujoco210.tar.gz
else
  echo "[install_mujoco] MuJoCo 2.1 already present at ${MUJOCO_DIR}/mujoco210"
fi

# ---------- Verify ----------
echo
echo "[install_mujoco] layout:"
ls -1 "${MUJOCO_DIR}"
echo
echo "[install_mujoco] done. Remember to export:"
cat <<'EOF'

  export MUJOCO_PY_MUJOCO_PATH=$HOME/.mujoco/mujoco210
  export LD_LIBRARY_PATH=$HOME/.mujoco/mujoco210/bin:$HOME/.mujoco/mujoco200_linux/bin:$LD_LIBRARY_PATH
  export MJLIB_PATH=$HOME/.mujoco/mujoco200_linux/bin/libmujoco200.so
  export MJKEY_PATH=$HOME/.mujoco/mjkey.txt

EOF
