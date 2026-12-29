# unagent

Run **Claude Code** or **OpenCode** in Docker on macOS, with their HTTPS
traffic routed through a local mitmproxy you can inspect.

> **Before you start:** the proxy decrypts HTTPS. Prompts, source code, cookies,
> authorization headers, and API tokens may appear in the mitmweb UI and saved
> capture files. Use this only if you are comfortable inspecting and storing
> that data locally.

## What you get

- An isolated agent container with Claude Code and OpenCode installed.
- A read-write mount of the project you choose; your host home directory and
  Docker socket are **not** mounted.
- A local web UI for inspecting HTTP(S) flows.
- Persistent Docker volumes for agent sign-ins, settings, and sessions.

```mermaid
flowchart LR
  subgraph host["Your Mac"]
    project["Selected project"]
    browser["Your browser"]
    logs["./logs/*.mitm"]
  end
  subgraph docker["Docker Compose"]
    subgraph isolated["Internal network"]
      agent["Agent container<br/>Claude Code · OpenCode"]
      proxy["mitmproxy"]
      ui["mitmweb UI"]
    end
    home[("agent_home<br/>sign-ins · settings · sessions")]
  end
  api["Anthropic and other APIs"]
  project <-->|"read / write"| agent
  agent -->|"HTTP(S)"| proxy
  proxy -->|"outbound"| api
  proxy -->|"decrypted flows"| logs
  proxy --- ui
  browser -->|"127.0.0.1:18081"| ui
  home --- agent
```

## Quick start

You need [Docker Desktop](https://www.docker.com/products/docker-desktop/) and
an Anthropic account or API access for Claude Code.

From this directory, build the images and start the agent:

```sh
docker compose build
docker compose run --rm agent
```

The shell opens in `/workspace`. Start either tool:

```sh
claude
```

or:

```sh
opencode
```

On first use, sign in to Claude Code. In OpenCode, run `/connect` and choose
Anthropic. Sign-in state and local settings are saved in the `agent_home`
Docker volume, not in your project.

## Inspect HTTPS traffic

Open [http://127.0.0.1:18081](http://127.0.0.1:18081). The UI password is
printed when the proxy starts; retrieve it with:

```sh
docker compose logs proxy
```

The UI is bound to host loopback. The agent can reach external services only
through mitmproxy; clients that ignore proxy settings cannot bypass it. The
proxy CA is trusted inside the container, not installed on macOS.

### Sensitive data and captures

The proxy can show decrypted request and response contents, including prompts,
project context, source code, cookies, authorization headers, and API tokens.
Treat the UI password and `logs/` as sensitive. Captures are saved as daily
`.mitm` files, created with owner-only permissions, and are excluded from Git
and the Docker build context. They are **not** automatically deleted.

See the captured flows in mitmweb, or print a saved capture in detail (replace
the date with the file you want):

```sh
docker compose exec proxy mitmdump -n \
  -r /logs/flows-YYYY-MM-DD.mitm \
  --set flow_detail=4
```

Proxy process logs are separate from captured traffic:

```sh
docker compose logs -f proxy
```

## Use a different project

Pass the project's absolute path. Docker Desktop must be allowed to share it.
The selected directory is mounted read-write, so either agent can change its
files.

```sh
WORKSPACE="$HOME/path/to/project" docker compose run --rm agent
```

## Stop and retain data

Stop the containers with:

```sh
docker compose down
```

This preserves named Docker volumes and saved files under `logs/`. Captures
remain until you remove them deliberately.

## Isolation at a glance

| Area | Behavior |
| --- | --- |
| Agent network | Internal Docker network; outbound HTTP(S) goes through mitmproxy |
| Project files | Only the selected project is mounted, read-write |
| Host files | Host home directory and Docker socket are not mounted |
| Agent user | Unprivileged `node` user; Linux capabilities dropped; `no-new-privileges` enabled |
| Proxy UI | Published on `127.0.0.1:18081` by default; change the host port with `PROXY_UI_PORT` |
| Captures | Decrypted flows saved in `logs/`; no automatic retention cleanup |

This setup limits the agent container's access to the host, but it does not
keep prompts or project context on your machine: those still go to the
services you use, through the local proxy. DNS lookups are handled by Docker
and do not appear as HTTP flows.

## Settings and reproducible builds

On first start, project templates are copied into the persistent home volume
as global Claude Code and OpenCode settings. They apply even when `WORKSPACE`
points to another project. The templates set a five-minute prompt-cache TTL;
cache warming is not enabled. Claude Code's
`promptCacheTtl` setting requires Claude Code v2.1.242 or later.

The default image build installs the latest CLI releases. To pin versions for
a more reproducible build, pass package versions as build arguments:

```sh
docker compose build \
  --build-arg CLAUDE_CODE_VERSION=VERSION \
  --build-arg OPENCODE_VERSION=VERSION
```

## References

- [Claude Code installation](https://code.claude.com/docs/en/setup)
- [Claude Code prompt caching](https://code.claude.com/docs/en/prompt-caching)
- [OpenCode Docker](https://opencode.ai/docs/cli/web)
- [OpenCode prompt caching](https://opencode.ai/docs/models)
- [mitmproxy certificates](https://docs.mitmproxy.org/stable/concepts/certificates/)
- [mitmproxy options](https://docs.mitmproxy.org/stable/concepts/options/)
- [Docker Compose internal networks](https://docs.docker.com/compose/how-tos/networking/)
