# Why this repo should NOT be run on Apple Silicon macOS

This repo targets a Linux x86_64 + Python 3.6 + MuJoCo 2.0/2.1 stack
from 2020–2022. Every load-bearing dependency has a specific
incompatibility with Apple Silicon (arm64) macOS:

1. **PyTorch 1.4.0** — no arm64 wheels exist on any index, and no
   Python 3.6 builds exist for arm64 either. Building from source
   against modern clang on macOS 14/15 fails (removed intrinsics,
   incompatible CUDA stubs). Upgrading to a newer torch would break
   the `SACAgent` / `DoubleQCritic` code in `agent/` in subtle ways
   (distribution, optimizer, and meta-optim APIs changed between
   1.4 and 2.x).

2. **MuJoCo 2.0** — Google/DeepMind never shipped an arm64 macOS
   build of MuJoCo 2.0. The `libmujoco200.dylib` that existed was
   x86_64-only. The vendored `custom_dmcontrol/dm_control/mujoco/
   wrapper/util.py` hard-codes `~/.mujoco/mujoco200_macos/bin/
   libmujoco200.dylib`, which cannot be populated on arm64 without
   emulating x86_64.

3. **mujoco_py 2.1.2.x** — required transitively by
   `import metaworld` in `utils.py`. It builds Cython extensions
   against MuJoCo 2.1 at install time. Its build has a long,
   documented history of failures on Apple Silicon (GL headers,
   `gcc` vs `clang`, `mjpro` linkage). Even on x86_64 macOS the
   install is fragile; on arm64 it effectively does not work.

4. **dm_control @ python3.6_eol** — pinned to a dead Python 3.6 EOL
   branch. Python 3.6 itself has no arm64 macOS installer from
   python.org; Homebrew dropped 3.6 years ago. pyenv-built 3.6 on
   Apple Silicon is possible with patches but is not supported and
   has SSL/OpenSSL quirks.

5. **Hydra 0.11 branch** — Facebook's pre-1.0 Hydra. The YAML
   parsing layer uses the old OmegaConf interpolation syntax; the
   configs in `config/` (e.g. `train_V.yaml`) use
   `${num_train_steps}` and `${env}` in ways that Hydra 1.x
   rejects. You cannot silently upgrade Hydra without rewriting
   every yaml in `config/`, and the agent instantiation path
   (`hydra.utils.instantiate(cfg.agent)` in `train_V.py:54`) relies
   on the 0.11-era `class:` key (Hydra 1.x uses `_target_:`).

6. **Empirical evidence from the prior validation pass** — even
   `import torch` failed on the existing Python 3.12 install on the
   machine with an OpenMP shared-memory error, which is a separate,
   unrelated Apple-Silicon-specific problem. The diagnostics are
   preserved at `results/walker/ours/raw_logs/
   environment_diagnostics.txt`.

## What about `docker build --platform=linux/amd64`?

Docker Desktop on Apple Silicon can emulate x86_64 via Rosetta 2 or
QEMU. For **bringing the image up and running the smoke test in
§5 of environment_repro.md**, this is acceptable: everything imports,
MuJoCo loads, and a single `env.reset()` will complete. However:

- CPU-only training on emulation is roughly 5–15x slower than native.
  A 1M-step Walker run (`num_train_steps=1000000`) that takes a few
  hours on a native Linux box with a GPU would take days under
  Rosetta on a laptop, with thermal throttling making the estimate
  worse.
- There is no GPU passthrough for NVIDIA CUDA on macOS. PyTorch on
  the container sees CPU only. `train_V.py:37` will silently fall
  back to `cpu`, matching the paper's configuration exactly but at
  a speed that makes reproduction impractical.
- MuJoCo rendering under emulation (for `save_video=true`) is
  unreliable — most runs disable it, but if you ever enable it
  you will hit GL driver failures specific to the emulation layer.

## Bottom line

Use a real Linux x86_64 host for this repo. Apple Silicon is fine for
editing the code, reading logs, plotting results, and driving the run
over SSH — but not for executing the training loop. If the only
available hardware is an Apple Silicon laptop, the realistic options
are:

- a cloud VM (AWS / GCP / Lambda / Paperspace, Ubuntu 20.04 x86_64,
  ideally with a T4/A10/A100 GPU);
- a university lab machine;
- a cheap used x86_64 workstation;
- the Docker image on Rosetta **for the smoke test only**, then
  move to one of the above for the actual training run.
