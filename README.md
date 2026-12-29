# uv on Coder: four jobs from an engineer's week

[uv](https://github.com/astral-sh/uv) is a fast installer for Python and its packages. How well it works day to day also depends on the machine: where the cache lives, what gets wiped on restart, what a coding agent is allowed to touch.

This repo has a [Coder](https://coder.com) template that sets those things up, and four demos that show why they matter. Each demo starts with an open issue from uv users, reproduces the problem, then does the same job in the template's setup.

**These are workarounds, not fixes to uv.** This is a community demo. It isn't affiliated with or endorsed by Astral.

## The four jobs

| # | The job | Who does it | Without the template | With it |
|---|---|---|---|---|
| 1 | Start on a project, and pick it up again tomorrow ([uv#8737](https://github.com/astral-sh/uv/issues/8737)) | Any Python engineer | After a restart, uv downloads Python and rebuilds the venv. With no network, the tests can't run | The repo is cloned and installed for you. After a restart, all 490 tests pass with the network off |
| 2 | Let a coding agent run your tests ([uv#16820](https://github.com/astral-sh/uv/issues/16820)) | Anyone using Codex | uv fails in the sandbox because it can't write to its cache | All 490 tests pass. The agent still can't write elsewhere in your home folder or reach the network |
| 3 | Write a model on a CPU, train it on a GPU ([uv#12994](https://github.com/astral-sh/uv/issues/12994)) | ML engineers | Plain `uv sync` installs no PyTorch, so training can't start | One command installs the build that matches the workspace |
| 4 | Stop uv's cache from filling a shared machine ([uv#5731](https://github.com/astral-sh/uv/issues/5731)) | Platform and DevOps teams | Six versions of one tool take 201 MB, and `uv cache prune` frees almost nothing | An hourly job brings the cache back under a budget you set |

Demos 1 and 2 use [Flask](https://github.com/pallets/flask) 3.1.3 and its own test suite. Demo 3 uses a small sample project in [demos/ml-project](demos/ml-project).

## Try the demos

You need Linux on x86_64, Bash, Docker 26 or newer, about 10 GB of free disk and 5 GB of free memory. You don't need Coder, a GPU or any API key for this part.

```bash
git clone https://github.com/PharaohRon/astral-coder-demo.git
cd astral-coder-demo
./demo.sh          # all four
./demo.sh 1 2      # or only the ones you want
./demo.sh extras   # three less common problems, see below
./demo.sh clean    # remove the demo image and volumes
```

Every demo checks both halves. It fails if the problem doesn't show up, or if the workaround doesn't work.

## Use it for your own project

You need a [Coder deployment](https://coder.com/docs/install) (the free open source version works) whose provisioner can reach Docker.

```bash
cd template
coder templates push uv-workspace -d . --yes
coder create my-project -t uv-workspace --parameter repo_url=https://github.com/pallets/flask.git
```

Coder asks for anything you leave out: the repo, the hardware, the memory limit and the cache budget. When the workspace is ready, the repo is in `~/projects` with its packages installed:

```bash
coder ssh my-project
cd ~/projects/flask
uv run pytest
```

The automatic install needs a `uv.lock` at the top of the repo. For private repos, add [external authentication](https://coder.com/docs/admin/external-auth) to the template so Git can sign in.

To check a workspace, run `workspace-doctor` in it.

## How it works

| Job | What the template does |
|---|---|
| 1 | Keeps the code, venvs, managed Pythons and cache on **one persistent volume** at `/home/coder`. [`start-project`](template/build/bin/start-project) clones and installs the repo the first time |
| 2 | Adds uv's cache to [the folders Codex may write to](template/build/config/codex.toml) |
| 3 | Asks for CPU or GPU when you create the workspace. [`sync-torch`](template/build/bin/sync-torch) reads the answer. It expects `cpu` and `gpu` extras, as in the [sample project](demos/ml-project/pyproject.toml) |
| 4 | Runs [`uv-cache-budget`](template/build/bin/uv-cache-budget) every hour. It prunes first, then cleans if the cache is still over budget |

Most of this works without Coder too. What Coder adds is that a whole team gets the same setup from one template.

## Extras

These problems are real, but most engineers won't meet them often.

- **Hardlinks fail across bind mounts** ([uv#17962](https://github.com/astral-sh/uv/issues/17962)). With the cache and project in separate mounts, numpy takes 119 MB instead of 61 MB. The single volume in job 1 also avoids this.
- **Editing an installed package changes it in other projects** ([uv#22979](https://github.com/astral-sh/uv/issues/22979)). This happens when venvs share files with the cache through hardlinks. Separate workspaces keep the damage in one place.
- **ty runs out of memory on gigabytes of notebooks** ([ty#4571](https://github.com/astral-sh/ty/issues/4571)). The demo generates 1.9 GB of them. On a real public repo with 1,525 notebooks (130 MB), ty peaked at only 394 MB, so you need a lot of saved output before this matters.

## Good to know

- **The cache budget isn't a hard limit.** The cache can go over it between hourly runs. Local Docker volumes have no size cap, so for a hard limit use a sized disk, such as a Kubernetes volume or a cloud disk.
- **Packages must already be installed or cached for the agent.** The Codex sandbox blocks network access unless you turn it on.
- **The Codex sandbox needs user namespaces, which Docker blocks by default.** The template turns off Docker's seccomp filter for workspaces to allow it, which removes a layer of protection. If you don't use sandboxed agents, set `allow_nested_sandbox = false`.
- **Config files are copied once.** Docker fills a new volume from the image the first time it's used. Later image changes don't update files in existing homes.

## Tested, and not tested

Tested on 2026-12-29 on Linux x86_64 with uv 0.14.0, ty 1.5.0, Codex CLI 0.180.0 and Coder 2.39.9: all the demos, creating a workspace from the Flask repo, running its tests directly and in the Codex sandbox, restarting it, and the scheduled cache job. Tool versions are pinned in the [Dockerfile](template/build/Dockerfile).

Not tested: a real GPU. The CUDA build of PyTorch installs and imports, but only on a machine without a GPU. The sandbox was tested with the `codex sandbox` command, not a full agent session. macOS, Windows and ARM haven't been tested either.

## Contributing to uv or ty?

Read Astral's [AI policy](https://github.com/astral-sh/.github/blob/main/AI_POLICY.md) first. It doesn't allow contributions from autonomous agents, and it asks people to write their own comments. Nothing in this repo opens issues or pull requests.

## License

[Apache-2.0](LICENSE). uv, ty, Codex, Flask and PyTorch are downloaded from their own projects and keep their own licenses.
