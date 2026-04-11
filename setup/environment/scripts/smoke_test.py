"""
Minimum smoke test for the Bi-level RL "mrn" environment.

Exercises every subsystem the Walker "Ours" run touches before `train_V.py`
hands control to the training loop:

    torch  ->  hydra  ->  dm_control (via custom_dmcontrol)
           ->  dmc2gym (via custom_dmc2gym)
           ->  metaworld  ->  mujoco_py

If this script prints `SMOKE OK` the env is ready for

    python train_V.py env=walker_walk seed=12345 \
        agent.params.actor_lr=0.0005 agent.params.critic_lr=0.0005 \
        num_unsup_steps=9000 num_train_steps=1000000 num_interact=20000 \
        max_feedback=100 reward_batch=10 reward_update=50 feed_type=1

Any failing line points directly at the broken layer.
"""

from __future__ import print_function
import sys
import traceback


def step(msg):
    print("[..] " + msg, flush=True)


def ok(msg):
    print("[ok] " + msg, flush=True)


def fail(msg, exc):
    print("[FAIL] " + msg, flush=True)
    traceback.print_exc()
    sys.exit(1)


# ---------- torch ----------
try:
    step("import torch")
    import torch
    ok("torch " + torch.__version__ + "  cuda=" + str(torch.cuda.is_available()))
except Exception as e:
    fail("torch import", e)

# ---------- hydra (0.11 branch) ----------
try:
    step("import hydra (0.11 branch)")
    import hydra  # noqa: F401
    ver = getattr(hydra, "__version__", "unknown")
    ok("hydra " + str(ver))
except Exception as e:
    fail("hydra import", e)

# ---------- dm_control (vendored custom_dmcontrol) ----------
try:
    step("import dm_control and load walker_walk")
    from dm_control import suite
    env = suite.load(domain_name="walker", task_name="walk")
    ts = env.reset()
    ok("dm_control walker_walk reset, obs keys: " + str(list(ts.observation.keys())))
except Exception as e:
    fail("dm_control walker load", e)

# ---------- dmc2gym (vendored custom_dmc2gym) ----------
try:
    step("import dmc2gym and wrap walker_walk")
    import dmc2gym
    g = dmc2gym.make(
        domain_name="walker",
        task_name="walk",
        seed=0,
        visualize_reward=False,
    )
    obs = g.reset()
    ok(
        "dmc2gym walker_walk reset, obs shape: "
        + str(getattr(obs, "shape", None))
        + "   act shape: "
        + str(g.action_space.shape)
    )
    # One step, to confirm physics actually runs
    a = g.action_space.sample()
    out = g.step(a)
    ok("dmc2gym walker_walk 1-step ok (reward=" + str(out[1]) + ")")
except Exception as e:
    fail("dmc2gym walker load", e)

# ---------- metaworld (and therefore mujoco_py) ----------
# utils.py imports metaworld at module level, even for Walker runs.
try:
    step("import metaworld (transitively loads mujoco_py)")
    import metaworld  # noqa: F401
    import metaworld.envs.mujoco.env_dict as _env_dict  # noqa: F401
    ok("metaworld import")
except Exception as e:
    fail("metaworld import (this is the mujoco_py path)", e)

# ---------- repo-level utils.py (the real integration point) ----------
try:
    step("import repo utils (make_env path)")
    import os
    import sys as _sys
    _sys.path.insert(0, os.getcwd())
    import utils  # noqa: F401
    class _Cfg(object):
        env = "walker_walk"
        seed = 0
    env2 = utils.make_env(_Cfg())
    ok(
        "utils.make_env(walker_walk) obs="
        + str(env2.observation_space.shape)
        + " act="
        + str(env2.action_space.shape)
    )
except Exception as e:
    fail("repo utils.make_env", e)

print("SMOKE OK")
