# Bi-level RL — Environment Reproduction Plan

Date: 2026-04-11
Target command (Walker "Ours"):

```bash
python train_V.py env=walker_walk seed=12345 \
  agent.params.actor_lr=0.0005 agent.params.critic_lr=0.0005 \
  num_unsup_steps=9000 num_train_steps=1000000 num_interact=20000 \
  max_feedback=100 reward_batch=10 reward_update=50 feed_type=1
```

## 1. Recommended strategy

**Primary: Docker image built on `ubuntu:20.04` (linux/amd64).**
Run on a real Linux x86_64 host (local workstation, lab server, or cloud VM
such as an AWS `g4dn.xlarge` / `g5.xlarge`, Lambda Cloud A10, or any
Ubuntu 20.04 / 22.04 host). An NVIDIA GPU is strongly recommended for the
full 1M-step Walker run but **not** required to bring the environment up —
the code falls back to CPU in `train_V.py:37`.

**Why Docker over bare-metal conda:**

- The stack is pinned to Python 3.6, PyTorch 1.4.0, Hydra 0.11, and a
  Python-3.6-EOL fork of `dm_control`. That combination no longer exists
  on any modern Linux distro's package manager, and Python 3.6 wheels
  are increasingly missing from PyPI. An image pins the whole chain
  (system libs, glibc, MuJoCo binaries, Python, and pip wheels) in one
  artifact.
- MuJoCo 2.0 is Linux-x86_64-only and requires `libGL`, `libosmesa6`,
  `libglfw3`, `patchelf`, and `libegl1` at system level. A container
  keeps those off the host.
- The repo vendors `custom_dmcontrol` and `custom_dmc2gym` and a specific
  `metaworld` commit, so any dependency drift breaks reproduction.
  Building in a clean container rules out contamination from system
  Python or existing conda envs.

**Secondary (if you already have a Linux x86_64 box with miniconda):**
Use `setup/environment/scripts/conda_env_mrn.yml` directly and follow the
bare-metal steps in §4.

**Do NOT run on Apple Silicon macOS.** See
`setup/environment/notes/apple_silicon_incompatibility.md` for why.
The short version: MuJoCo 2.0 has no arm64 macOS build, `mujoco_py`
2.1.2.x has no arm64 wheels for Python 3.6, PyTorch 1.4.0 has no
arm64 wheels at all, and running the container via Rosetta/QEMU
emulation is slow enough that a 1M-step Walker run becomes infeasible.

## 2. Target stack (what we are pinning to)

Derived from `conda_env.yml`, the repo's `README.md`, and the pip
freeze log at `=2.0` (an accidental `pip install mujoco_py>=2.0` output
from the original author's working environment, which reveals the
*actually installed* versions):

| Component          | Version / source                                                                 |
|--------------------|----------------------------------------------------------------------------------|
| OS                 | Ubuntu 20.04 LTS, x86_64 (18.04 also works)                                     |
| Python             | 3.6.13 (miniconda env `mrn`)                                                    |
| PyTorch            | 1.4.0 + cudatoolkit 10.1 (CPU-only variant is fine for smoke test)              |
| Hydra              | `facebookresearch/hydra@0.11_branch` (pre-1.0 hydra-core)                       |
| dm_control         | `deepmind/dm_control@python3.6_eol` (targets MuJoCo 2.0)                        |
| dmc2gym            | repo-vendored `custom_dmc2gym/`                                                 |
| custom dm_control  | repo-vendored `custom_dmcontrol/` (prebuilt mjbindings already in tree)         |
| MuJoCo (dm_control)| **2.0.0** at `~/.mujoco/mujoco200_linux/` + `~/.mujoco/mjkey.txt`               |
| mujoco_py          | 2.1.2.14 (pulled by metaworld)                                                  |
| MuJoCo (mujoco_py) | **2.1.0** at `~/.mujoco/mujoco210/` (no license key needed)                     |
| metaworld          | `rlworkgroup/metaworld@04be337a12305e393c0caf0cbf5ec7755c7c8feb`                 |
| gym                | whatever `dm_control@python3.6_eol` / metaworld pull (<=0.21.x)                 |
| numpy              | 1.19.2 (from the author's log)                                                  |
| cython             | 0.29.37 (required by mujoco_py 2.1.2.x)                                         |
| glfw (python)      | 1.11.2 (pinned in `conda_env.yml`)                                              |
| scikit-image       | latest compatible (imported by `utils.py`)                                      |
| imageio            | 2.15.0 (from the author's log)                                                  |
| termcolor          | any                                                                              |

### Two MuJoCo installs — why both are needed

- `custom_dmcontrol` hardcodes `~/.mujoco/mujoco200_linux/` in
  `dm_control/mujoco/wrapper/util.py:69` and loads `libmujoco200.so`
  at runtime. This is what `dmc2gym.make('walker', 'walk', ...)` drives.
- `utils.py:9` does `import metaworld`, which transitively imports
  `mujoco_py==2.1.2.14`. Even the Walker path goes through `utils.py`,
  so `import metaworld` must succeed before any training starts.
  `mujoco_py 2.1.2.x` expects MuJoCo 2.1 at `~/.mujoco/mujoco210/`.

Both live under `~/.mujoco/`. They do not conflict.

### The repo's vendored `custom_dmcontrol` does NOT need MuJoCo 2.0 headers

`custom_dmcontrol/setup.py` has a `BuildMJBindingsCommand` that would
normally require `~/.mujoco/mujoco200_linux/include/*.h`. That command
is only wired into `install`, not `develop`, so `pip install -e .`
skips it. The generated bindings are already checked into the repo at
`custom_dmcontrol/dm_control/mujoco/wrapper/mjbindings/{functions,types,
enums,constants,sizes,wrappers}.py`. Runtime therefore only needs the
MuJoCo 2.0 **binary** (`libmujoco200.so`) and license key, not headers.
This is a crucial subtlety — the README's `apt install` for header
packages is a remnant of a build path you do not need to take.

## 3. System packages (installed inside the Docker image or on the Linux host)

```
build-essential gcc g++ wget curl unzip git patchelf \
libosmesa6-dev libgl1-mesa-glx libgl1-mesa-dev libglew-dev libglfw3 \
libegl1 libopengl0 libx11-6 libxrandr2 libxinerama1 libxcursor1 \
libxi6 ca-certificates
```

Plus the symlink the README calls out (needed by `mujoco_py` at import
time on some distros):

```bash
ln -sf /usr/lib/x86_64-linux-gnu/libGL.so.1 /usr/lib/x86_64-linux-gnu/libGL.so
```

## 4. Exact provisioning steps

Two paths — pick one. Both land on the same smoke test (§5).

### 4a. Docker path (recommended)

From the repo root on any Linux x86_64 host with Docker installed:

```bash
# Build the image (takes a while — MuJoCo downloads, pytorch 1.4 wheel, etc.)
docker build -f setup/environment/scripts/Dockerfile \
             -t bilevel-rl:mrn .

# Run it interactively, mounting the repo at /workspace
docker run --rm -it \
  -v "$PWD":/workspace \
  -w /workspace \
  bilevel-rl:mrn bash

# Inside the container: activate the env and run the smoke test
conda activate mrn
bash setup/environment/scripts/smoke_test.sh
```

For GPU:

```bash
docker run --rm -it --gpus all \
  -v "$PWD":/workspace -w /workspace bilevel-rl:mrn bash
```

Note: on an Apple Silicon host you can still `docker build
--platform=linux/amd64 ...`, and Rosetta will emulate. This works for
import/smoke checks but is not viable for full training; use a real
x86_64 host for the actual 1M-step run.

### 4b. Bare-metal conda path (Linux x86_64, miniconda already installed)

From the repo root:

```bash
# 1. System libs
sudo apt update
sudo apt install -y build-essential gcc g++ wget curl unzip git patchelf \
  libosmesa6-dev libgl1-mesa-glx libgl1-mesa-dev libglew-dev libglfw3 \
  libegl1 libopengl0 libx11-6 libxrandr2 libxinerama1 libxcursor1 libxi6
sudo ln -sf /usr/lib/x86_64-linux-gnu/libGL.so.1 /usr/lib/x86_64-linux-gnu/libGL.so

# 2. MuJoCo 2.0 (for dm_control) + license key
bash setup/environment/scripts/install_mujoco.sh

# 3. Conda env
conda env create -f setup/environment/scripts/conda_env_mrn.yml
conda activate mrn

# 4. Repo and vendored packages (editable)
pip install -e .[docs,tests,extra]   # stable_baselines3 from the repo root
pip install -e custom_dmcontrol
pip install -e custom_dmc2gym
pip install git+https://github.com/rlworkgroup/metaworld.git@04be337a12305e393c0caf0cbf5ec7755c7c8feb
pip install pybullet termcolor

# 5. MuJoCo env vars (append to ~/.bashrc or source each session)
export MUJOCO_PY_MUJOCO_PATH=$HOME/.mujoco/mujoco210
export LD_LIBRARY_PATH=$HOME/.mujoco/mujoco210/bin:$HOME/.mujoco/mujoco200_linux/bin:$LD_LIBRARY_PATH
export MJLIB_PATH=$HOME/.mujoco/mujoco200_linux/bin/libmujoco200.so
export MJKEY_PATH=$HOME/.mujoco/mjkey.txt

# 6. Smoke test
bash setup/environment/scripts/smoke_test.sh
```

## 5. Smoke test

The single minimum command to confirm the environment is usable
(exercises torch + hydra + dm_control + dmc2gym + metaworld/mujoco_py
in the same process — i.e., every import `utils.py` would hit at the
top of a real run):

```bash
python setup/environment/scripts/smoke_test.py
```

Expected successful tail output:

```
[ok] torch 1.4.0
[ok] hydra 0.11.x
[ok] dm_control walker_walk reset, obs keys: ['orientations', 'height', 'velocity']
[ok] dmc2gym walker_walk reset, obs shape: (24,)   act shape: (6,)
[ok] metaworld import
SMOKE OK
```

If this prints `SMOKE OK`, the Walker "Ours" command in §0 is safe to
launch. If it fails, the failing line names the exact subsystem that
needs fixing, and you can iterate without touching the full training
loop.

## 6. Why the previous machine was unsuitable (summary)

The prior validation attempt ran on macOS arm64 (Darwin 24.1.0) with
only Python 3.12 installed, no miniconda, no MuJoCo, and no
compatibility shims. Every load-bearing dependency of the repo targets
Linux x86_64 with Python 3.6: PyTorch 1.4.0 has no arm64 wheels and no
Python 3.12 build, Hydra 0.11 is a pre-1.0 branch whose API was
replaced in Hydra 1.x and does not run on modern Python, the vendored
`custom_dmcontrol` ctypes-loads `libmujoco200.so` from
`~/.mujoco/mujoco200_linux/bin/` (a path MuJoCo never shipped for
macOS arm64), and `import metaworld` pulls in `mujoco_py 2.1.2.x`
which is known to be broken on Apple Silicon + Python 3.12.
Even the baseline `import torch` failed on that machine with an
OpenMP shared-memory error, which is a separate macOS-specific issue.
None of these are fixable by pip-installing something — the repo
needs a different OS, a different CPU architecture, and a different
Python interpreter than the machine that attempted the run.
