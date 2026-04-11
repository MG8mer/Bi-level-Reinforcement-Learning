# Walker "Ours" Validation Report

Date: 2026-04-11

## Paper to repo mapping

- Paper context used: arXiv 2503.17644, Appendix F.
- Appendix F states that the implemented method does **not** run the full inner-loop Algorithm 1 at training time. Instead, it optimizes a simplified upper objective `G(phi, lambda) + (1 / sigma) * V*(phi)` obtained by dropping the `-V(phi, lambda)` term from the penalty form.
- In this repo, that simplification maps to the `train_V.py` path, where reward-model training is the same as PEBBLE except that the critic is passed into reward learning and a value regularizer is added.
- Code path:
  - `train_V.py`: `learn_reward()` calls `self.reward_model.train_reward(self.agent.critic)` / `train_soft_reward(self.agent.critic)`.
  - `reward_model.py`: `lambda1 = 0.1`, and the reward loss is `preference_loss + lambda1 * Q1.sum(axis=1).mean()`.
- This matches `config/train_V.yaml`, whose experiment name is `Value_lambda_0.1`.

## Exact Walker "Ours" command

From `README.md`:

```bash
python train_V.py env=walker_walk seed=12345 agent.params.actor_lr=0.0005 agent.params.critic_lr=0.0005 num_unsup_steps=9000 num_train_steps=1000000 num_interact=20000 max_feedback=100 reward_batch=10 reward_update=50 feed_type=1
```

Expected Hydra output root from `config/train_V.yaml`:

```text
exp/walker_walk/H256_L3_lr0.0005/teacher_b-1_g1_m0_s0_e0/init1000_unsup9000_inter20000_seg50_acttanh_Rlr0.0003_Rupdate50_en3_sample1_large_batch10_schedule_0_label_smooth_0.0/Value_lambda_0.1_maxfeed100_Rbatch10_seed12345
```

## Existing local artifacts

- Searched for prior outputs: `exp/`, `outputs/`, `results/`, `wandb/`, `tb/`, `checkpoints/`, `train.csv`, `eval.csv`, `metadata.pkl`, `*.pt`, `*.pth`, `*.json`, `*.tfevents*`.
- Result: no preexisting Walker run artifacts were found anywhere in the workspace before this validation pass.
- Only preexisting result-like files were static figures in `figs/`, not runnable logs or checkpoints.

## Validation / reproduction status

- Status: **not reproduced on this machine**
- Local Walker "Ours" results available for validation: **none**
- Run attempted: **not launched**

Reason the run was not launched:

- The repository targets an older stack declared in `conda_env.yml`: Python 3.6, PyTorch 1.4.0, old Hydra, and `dm_control` pinned to a Python 3.6-era branch.
- The current machine is macOS arm64 with Python 3.12 only, no Conda, no MuJoCo install, and no existing compatible environment.
- Import checks failed before training:
  - `python` is not on `PATH`
  - `python3` exists, but `hydra` and `gym` are missing
  - `dm_control` and `mujoco_py` are missing
  - importing `torch` in the available Python 3.12 environment fails with an OpenMP shared-memory error
- The README installation instructions are Linux-specific and assume MuJoCo 2.0 plus system packages not present on this machine.

## Key output files from this validation pass

- `results/walker/ours/summaries/walker_validation_report.md`
- `results/walker/ours/raw_logs/environment_diagnostics.txt`

The following requested folders were created but remain empty because no run could be executed:

- `results/walker/ours/checkpoints/`
- `results/walker/ours/plots/`

## Consistency with paper / README

- The command in the README is consistent with the paper's Walker setup in Appendix F:
  - environment: `walker_walk`
  - method: `train_V.py` ("Ours")
  - feedback budget: `max_feedback=100`
  - disagreement sampling: `feed_type=1`
- The implementation is also consistent with Appendix F's stated simplification: it augments the preference reward loss with a critic-based value regularizer rather than implementing the full nested solver from Algorithm 1.
- Because no local run artifacts exist and the environment is currently incompatible, no empirical consistency check against the paper's Walker curve could be completed.

## Blockers / ambiguities

- Blocker: no compatible runtime environment exists locally.
- Blocker: no MuJoCo installation or license/key files were found.
- Blocker: the repo appears to expect an older Linux/Conda stack, while this machine is Apple Silicon macOS.
- Ambiguity: the local git remote is `MG8mer/Bi-level-Reinforcement-Learning`, while the requested repo in the task text was `Utsavz/Bi-level-Reinforcement-Learning`. The code in this workspace still matches the NeurIPS 2025 README and Appendix F "Ours" path, but the remote mismatch should be kept in mind if exact upstream provenance matters.

## Next recommendation

Provision a dedicated compatible environment first, ideally on Linux or in a container/VM that can match the repo's declared stack closely enough to run MuJoCo-based DMC tasks. After that, rerun the exact Walker command above into a fresh output root under `results/walker/ours/`.
