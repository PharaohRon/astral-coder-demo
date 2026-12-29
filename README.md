# uv, Ruff and ty on Coder

Three tools from [Astral](https://astral.sh), used together for everyday Python work, in a [Coder](https://coder.com) workspace that comes with them set up.

| Tool | What it does here |
|---|---|
| [**uv**](https://github.com/astral-sh/uv) | Installs Python and the project's packages, including Ruff and ty, at the versions in `uv.lock`. Runs every command |
| [**Ruff**](https://github.com/astral-sh/ruff) | Formats the code, fixes small problems and flags risky patterns. In demo 1 it finds a bug that shows one customer's order to another |
| [**ty**](https://github.com/astral-sh/ty) | Checks types. In demo 1 it finds a bug that crashes the service when someone mistypes a discount code |
| **Coder** | Gives every engineer and coding agent the same setup, and keeps it between restarts |

This is a community demo. It isn't affiliated with or endorsed by Astral.

## The demos

| # | The job | Without this setup | With it |
|---|---|---|---|
| 1 | **Check a teammate's change before it ships** | All 4 tests pass, but the change has two bugs that customers would hit | Ruff finds one and ty finds the other. After the fix, Ruff, ty and 6 tests pass |
| 2 | **Let a coding agent check its own work** ([uv#16820](https://github.com/astral-sh/uv/issues/16820)) | In Codex's sandbox, uv can't write to its cache, so every `uv run` command fails, including Ruff, ty and the tests | The agent runs all three and sees both bugs. It still can't write elsewhere in your home folder or reach the network |
| 3 | **Start on a real project, and pick it up again tomorrow** ([uv#8737](https://github.com/astral-sh/uv/issues/8737)) | After a restart, uv downloads Python and rebuilds the venv. With no network, `uv run` fails, so the checks can't run | uv sets the project up once. The next day Ruff, ty and the full test suite pass with the network off |

Demos 1 and 2 use [demos/shop-api](demos/shop-api), a small order service with two bugs planted in it. Demo 3 uses [Typer](https://github.com/fastapi/typer) 0.31.0. Its maintainers run uv, Ruff and ty [before each commit](https://github.com/fastapi/typer/blob/0.31.0/.pre-commit-config.yaml), so this isn't a made-up workflow.

## Try the demos

You need Linux on x86_64, Bash, Docker 26 or newer, about 10 GB of free disk and 5 GB of free memory. You don't need Coder, a GPU or any API key for this part.

```bash
git clone https://github.com/PharaohRon/astral-coder-demo.git
cd astral-coder-demo
./demo.sh          # all three
./demo.sh 1        # start here if you only have a minute
./demo.sh extras   # five more problems, see below
./demo.sh clean    # remove the demo image and volumes
```

Every demo checks both halves. It fails if the problem doesn't show up, or if the setup doesn't solve it.

## Use it in Coder

You need a [Coder deployment](https://coder.com/docs/install) (the free open source version works) whose provisioner can reach Docker.

```bash
cd template
coder templates push python-workspace -d . --yes
coder create shop -t python-workspace \
  --parameter repo_url=https://github.com/PharaohRon/astral-coder-demo.git \
  --parameter repo_subdir=demos/shop-api
```

That opens the project from demo 1, bugs included. In the workspace:

1. Click **Run Ruff, ty and tests**, or run `check-project` in the project folder. Ruff and ty report the problems.
2. Run `check-project --fix` to let Ruff format the code and fix what it safely can.
3. Fix the two bugs that are left, then run `check-project` again.

The browser editor comes with the Ruff and ty extensions, so the same problems are underlined as you type.

To use your own project, change `repo_url`, and leave `repo_subdir` empty if `uv.lock` is at the top of the repo. `check-project` only runs the tools that are in your `uv.lock`. To add them, run `uv add --dev ruff ty pytest`. ty checks the whole project unless you [choose folders](https://docs.astral.sh/ty/reference/configuration/) in `pyproject.toml`. For private repos, add [external authentication](https://coder.com/docs/admin/external-auth) to the template so Git can sign in.

To check the workspace itself, run `workspace-doctor`.

## How it works

| Part | What it does |
|---|---|
| [`start-project`](template/build/bin/start-project) | Clones the repo and runs `uv sync --locked` the first time the workspace starts |
| [`check-project`](template/build/bin/check-project) | Runs `ruff check`, `ruff format --check`, `ty check` and `pytest` through `uv run --locked` |
| [`AGENTS.md`](demos/shop-api/AGENTS.md) | Tells coding agents to run `check-project` before they say they're done |
| [`codex.toml`](template/build/config/codex.toml) | Adds uv's cache to the folders Codex may write to |
| One persistent volume | Keeps the code, venvs, Python and uv's cache together, so they survive a restart |

Most of this works without Coder too. What Coder adds is that a whole team gets the same setup from one template.

## Extras

These problems are real, but most engineers won't meet them often. The template has a workaround for each uv one. They aren't fixes to uv or ty.

- **uv: one project, CPU and GPU builds of PyTorch** ([uv#12994](https://github.com/astral-sh/uv/issues/12994)). [`sync-torch`](template/build/bin/sync-torch) installs the build that matches the workspace.
- **uv: the cache fills a shared machine** ([uv#5731](https://github.com/astral-sh/uv/issues/5731)). Six versions of Ruff take 201 MB, and `uv cache prune` frees almost nothing. [`uv-cache-budget`](template/build/bin/uv-cache-budget) runs every hour and cleans the cache if it's over the budget you set.
- **uv: hardlinks fail across bind mounts** ([uv#17962](https://github.com/astral-sh/uv/issues/17962)). numpy takes 119 MB instead of 61 MB. Using one volume avoids this.
- **uv: editing an installed package changes it in other projects** ([uv#22979](https://github.com/astral-sh/uv/issues/22979)). Separate workspaces keep the damage in one place.
- **ty: runs out of memory on gigabytes of notebooks** ([ty#4571](https://github.com/astral-sh/ty/issues/4571)). The demo generates 1.9 GB of them. On a real public repo with 1,525 notebooks (130 MB), ty peaked at only 394 MB.

## Good to know

- **Ruff and ty don't replace tests.** They read the code without running it, so they find different mistakes.
- **The cache budget isn't a hard limit.** The cache can go over it between hourly runs. Local Docker volumes have no size cap, so for a hard limit use a sized disk, such as a Kubernetes volume or a cloud disk.
- **Packages must already be installed or cached for the agent.** The Codex sandbox blocks network access unless you turn it on.
- **The Codex sandbox needs user namespaces, which Docker blocks by default.** The template turns off Docker's seccomp filter for workspaces to allow it, which removes a layer of protection. If you don't use sandboxed agents, set `allow_nested_sandbox = false`.
- **Config files are copied once.** Docker fills a new volume from the image the first time it's used. Later image changes don't update files in existing homes.

## Tested, and not tested

Tested on 2026-12-29 on Linux x86_64 with uv 0.14.0, Ruff 0.17.8, ty 1.5.0, Codex CLI 0.180.0 and Coder 2.39.9. Demo 3 uses the versions Typer locks: Ruff 0.17.6 and ty 1.0.0. Tool versions for the workspace are pinned in the [Dockerfile](template/build/Dockerfile).

Not tested: a real GPU. The CUDA build of PyTorch installs and imports, but only on a machine without a GPU. The sandbox was tested with the `codex sandbox` command, not a full agent session, and a saved patch stands in for the agent's edit. macOS, Windows and ARM haven't been tested either.

## Contributing to uv, Ruff or ty?

Read Astral's [AI policy](https://github.com/astral-sh/.github/blob/main/AI_POLICY.md) first. It doesn't allow contributions from autonomous agents, and it asks people to write their own comments. Nothing in this repo opens issues or pull requests.

## License

[Apache-2.0](LICENSE). uv, Ruff, ty, Codex, Flask, Typer and PyTorch are downloaded from their own projects and keep their own licenses.

