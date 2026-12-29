# uv and ty on Coder: seven setup problems, before and after

Several open issues in [uv](https://github.com/astral-sh/uv) and [ty](https://github.com/astral-sh/ty) come from how a machine is set up: where the cache lives, what gets wiped on restart, how much memory there is.

This repo shows seven of them. Each demo reproduces the problem in a container, then runs the same steps in a [Coder](https://coder.com) workspace setup that avoids it. The setup is one Coder template that you can use or copy from.

**These are workarounds, not fixes to uv or ty.** This is a community demo. It isn't affiliated with or endorsed by Astral.

## Try it

You need Linux on x86_64, Bash, Docker 26 or newer, about 10 GB of free disk and 5 GB of free memory. You don't need Coder, a GPU or any API key for this part.

```bash
git clone https://github.com/PharaohRon/astral-coder-demo.git
cd astral-coder-demo
./demo.sh        # all seven
./demo.sh 1 6    # or only the ones you want
./demo.sh clean  # remove the demo image and volumes
```

Every demo checks both halves. It fails if the problem doesn't show up, or if the workaround doesn't work.

## What each demo shows

| # | Issue | Before | After |
|---|---|---|---|
| 1 | No official dev container, and venvs break on restart ([uv#8737](https://github.com/astral-sh/uv/issues/8737)) | The venv points to a Python that was wiped, so uv downloads Python and rebuilds | The same venv works right after a restart, with the network off |
| 2 | The cache has no size limit ([uv#5731](https://github.com/astral-sh/uv/issues/5731)) | Six ruff versions take 201 MB, and `uv cache prune` frees almost nothing | An hourly job brings the cache back under your budget |
| 3 | Hardlinks fail across bind mounts ([uv#17962](https://github.com/astral-sh/uv/issues/17962)) | numpy uses 119 MB because every file is copied | 61 MB, because the cache and venv share files |
| 4 | Editing a file in one venv changes the others ([uv#22979](https://github.com/astral-sh/uv/issues/22979)) | A debug edit in one project breaks a second one, and a brand new third one | Each project has its own workspace and cache, so the second project keeps working |
| 5 | uv fails in the Codex sandbox ([uv#16820](https://github.com/astral-sh/uv/issues/16820)) | uv can't write to its cache | uv works, and the sandbox still blocks writes elsewhere in home |
| 6 | ty uses a lot of memory on big repos ([ty#4571](https://github.com/astral-sh/ty/issues/4571)) | `ty check` is killed at 1 GB. The language server peaks at about 2 GB | `ty check` passes at 1 GB. The language server peaks at 36 MB |
| 7 | Choosing a CPU or GPU PyTorch build ([uv#12994](https://github.com/astral-sh/uv/issues/12994)) | Plain `uv sync` installs neither build | `sync-torch` picks the build that matches the workspace |

Measured on 2026-12-29 with uv 0.14.0, ty 1.5.0 and Codex CLI 0.180.0, on 13 vCPUs and 17 GB of memory. The versions are pinned in the [Dockerfile](template/build/Dockerfile).

## How it works

| Problem | What the template does |
|---|---|
| 1, 3 | Puts the cache, managed Pythons, venvs and code on **one persistent volume**, mounted at `/home/coder` |
| 2 | Runs [`uv-cache-budget`](template/build/bin/uv-cache-budget) every hour. It prunes first, then cleans if the cache is still over budget |
| 4 | Gives every workspace its own volume, so workspaces never share a cache |
| 5 | Adds uv's cache to [Codex's writable folders](template/build/config/codex.toml) |
| 6 | Adds a [user-level ty config](template/build/config/ty.toml) that skips notebooks, and lets you choose the memory limit |
| 7 | Asks for CPU or GPU when you create the workspace. [`sync-torch`](template/build/bin/sync-torch) reads the answer |

Most of this works without Coder too. What Coder adds is that everyone on a team gets the same setup from one template, without editing their own machine.

## Use the Coder template

You need a [Coder deployment](https://coder.com/docs/install) (the free open source version works) whose provisioner can reach Docker.

```bash
cd template
coder templates push uv-workspace -d . --yes
coder create my-uv -t uv-workspace
```

Coder asks for the hardware, the memory limit and the cache budget. Then check the workspace:

```bash
coder ssh my-uv -- workspace-doctor
```

```text
ok    home is a persistent mount
ok    cache and projects can share hardlinks
ok    managed Python lives in home
ok    a new venv uses that Python
ok    Codex may write to uv's cache
ok    ty skips notebooks by default
ok    hardware is declared (cpu)
ok    cache is within budget
info  memory limit: 4096 MB
all checks passed
```

## Good to know

- **The cache budget isn't a hard limit.** The cache can go over it between hourly runs. Local Docker volumes have no size cap, so for a hard limit use a sized disk, such as a Kubernetes volume or a cloud disk. Demo 2 shows what that looks like with a 60 MB disk.
- **Separate workspaces don't help inside one workspace.** Two projects in the same workspace still share a cache. Set `UV_LINK_MODE=copy` if you often edit installed packages.
- **Repairing an edited package takes a full `uv cache clean`.** On uv 0.14.0, `uv cache clean requests` left the edited file in the cache, and reinstalling brought it back.
- **Skipping notebooks means ty won't report problems in them.** To include them, delete `~/.config/ty/ty.toml` and give the workspace more memory. In demo 6, the notebooks add up to 1.9 GB and ty needs about 2 GB.
- **The Codex sandbox needs user namespaces, which Docker blocks by default.** The template turns off Docker's seccomp filter for workspaces to allow it. If you don't use sandboxed agents, set `allow_nested_sandbox = false`.
- **Packages must already be cached for demo 5.** The Codex sandbox blocks network access unless you turn it on.
- **Config files are copied once.** Docker fills a new volume from the image the first time it's used. Later image changes don't update files in existing homes.

## Tested, and not tested

Tested on Linux x86_64: all seven demos, and the template on Coder 2.39.9 (create, checks, restart, scheduled cache job).

Not tested: a real GPU. The CUDA build of PyTorch (2.16.0+cu132) installs and imports, but only on a machine without a GPU. macOS, Windows and ARM haven't been tested either.

## Contributing to uv or ty?

Read Astral's [AI policy](https://github.com/astral-sh/.github/blob/main/AI_POLICY.md) first. It doesn't allow contributions from autonomous agents, and it asks people to write their own comments. Nothing in this repo opens issues or pull requests.

## License

[Apache-2.0](LICENSE). uv, ty, Codex and PyTorch are downloaded from their own projects and keep their own licenses.
