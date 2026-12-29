terraform {
  required_providers {
    coder = {
      source  = "coder/coder"
      version = ">= 2.5"
    }
    docker = {
      source  = "kreuzwerker/docker"
      version = ">= 3.0"
    }
  }
}

provider "docker" {}

data "coder_provisioner" "me" {}
data "coder_workspace" "me" {}
data "coder_workspace_owner" "me" {}

variable "allow_nested_sandbox" {
  type        = bool
  default     = true
  description = <<-EOT
    Codex's Linux sandbox needs user namespaces, which Docker's default seccomp
    profile blocks. true turns that profile off for workspaces so the sandbox can
    start. Set false if you don't run sandboxed coding agents.
  EOT
}

# ---------- What the person picks when they create a workspace ----------

data "coder_parameter" "repo_url" {
  name         = "repo_url"
  display_name = "Git repo"
  description  = "Cloned and installed with uv when the workspace is first created. Leave empty to start with nothing."
  type         = "string"
  default      = ""
  mutable      = true
  order        = 0
}

data "coder_parameter" "repo_subdir" {
  name         = "repo_subdir"
  display_name = "Folder inside the repo"
  description  = "Where pyproject.toml and uv.lock are. Leave empty if they're at the top."
  type         = "string"
  default      = ""
  mutable      = true
  order        = 1
}

data "coder_parameter" "hardware" {
  name         = "hardware"
  display_name = "Hardware"
  description  = "Decides which PyTorch build sync-torch installs. GPU needs an NVIDIA host with the container toolkit."
  type         = "string"
  form_type    = "radio"
  default      = "cpu"
  mutable      = true
  order        = 2

  option {
    name  = "CPU"
    value = "cpu"
  }
  option {
    name  = "NVIDIA GPU"
    value = "gpu"
  }
}

data "coder_parameter" "memory_gb" {
  name         = "memory_gb"
  display_name = "Memory (GB)"
  description  = "Hard limit. Raise it for large repos."
  type         = "number"
  form_type    = "slider"
  default      = 4
  mutable      = true
  order        = 3

  validation {
    min = 2
    max = 64
  }
}

data "coder_parameter" "cache_budget_gb" {
  name         = "cache_budget_gb"
  display_name = "uv cache budget (GB)"
  description  = "Checked every hour. Over budget: prune first, then clean."
  type         = "number"
  default      = 10
  mutable      = true
  order        = 4

  validation {
    min = 1
    max = 500
  }
}

# ---------- Agent ----------

resource "coder_script" "start_project" {
  agent_id           = coder_agent.main.id
  display_name       = "Set up the project"
  icon               = "/icon/git.svg"
  run_on_start       = true
  start_blocks_login = true
  script             = "/usr/local/bin/start-project"
}

resource "coder_agent" "main" {
  arch = data.coder_provisioner.me.arch
  os   = "linux"
  dir  = "/home/coder/projects"

  env = {
    PROJECT_REPO_URL    = data.coder_parameter.repo_url.value
    PROJECT_REPO_SUBDIR = data.coder_parameter.repo_subdir.value
    WORKSPACE_HARDWARE  = data.coder_parameter.hardware.value
    UV_CACHE_BUDGET_MB  = tostring(tonumber(data.coder_parameter.cache_budget_gb.value) * 1024)
  }

  metadata {
    display_name = "RAM"
    key          = "ram"
    script       = "coder stat mem"
    interval     = 10
    timeout      = 1
  }

  metadata {
    display_name = "uv cache"
    key          = "uv_cache"
    script       = "du -sh /home/coder/.cache/uv 2>/dev/null | cut -f1"
    interval     = 300
    timeout      = 20
  }
}

resource "coder_script" "cache_budget" {
  agent_id     = coder_agent.main.id
  display_name = "uv cache budget"
  icon         = "/icon/widgets.svg"
  cron         = "0 0 * * * *" # every hour (the first field is seconds)
  script       = "/usr/local/bin/uv-cache-budget"
}

# A button on the workspace page: Ruff, then ty, then the tests.
resource "coder_app" "checks" {
  agent_id     = coder_agent.main.id
  slug         = "checks"
  display_name = "Run Ruff, ty and tests"
  icon         = "/icon/python.svg"
  command      = "sh -c 'check-project; exec bash'"
}

module "code-server" {
  count      = data.coder_workspace.me.start_count
  source     = "registry.coder.com/coder/code-server/coder"
  version    = "~> 1.0"
  agent_id   = coder_agent.main.id
  folder     = "/home/coder/projects"
  extensions = ["charliermarsh.ruff", "astral-sh.ty"]
}

# ---------- Infrastructure ----------

resource "docker_image" "workspace" {
  name = "uv-workspace:${substr(local.build_hash, 0, 12)}"
  build {
    context = "${path.module}/build"
  }
  triggers = {
    build = local.build_hash
  }
  keep_locally = true
}

locals {
  build_hash = sha1(join("", [
    for f in sort(fileset("${path.module}/build", "**")) : filesha1("${path.module}/build/${f}")
  ]))
}

# ONE volume for the uv cache, managed Pythons, venvs and code.
# It survives stop, start and image updates.
resource "docker_volume" "home" {
  name = "coder-${data.coder_workspace.me.id}-home"
  lifecycle {
    ignore_changes = all
  }
}

resource "docker_container" "workspace" {
  count    = data.coder_workspace.me.start_count
  image    = docker_image.workspace.image_id
  name     = "coder-${data.coder_workspace_owner.me.name}-${lower(data.coder_workspace.me.name)}"
  hostname = data.coder_workspace.me.name

  entrypoint = ["sh", "-c", replace(coder_agent.main.init_script, "/localhost|127\\.0\\.0\\.1/", "host.docker.internal")]
  env        = ["CODER_AGENT_TOKEN=${coder_agent.main.token}"]

  memory      = tonumber(data.coder_parameter.memory_gb.value) * 1024
  memory_swap = tonumber(data.coder_parameter.memory_gb.value) * 1024

  gpus          = data.coder_parameter.hardware.value == "gpu" ? "all" : null
  security_opts = var.allow_nested_sandbox ? ["seccomp=unconfined"] : []

  host {
    host = "host.docker.internal"
    ip   = "host-gateway"
  }

  volumes {
    container_path = "/home/coder"
    volume_name    = docker_volume.home.name
  }
}

