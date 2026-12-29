# unagent

Run Claude Code and OpenCode in Docker on macOS, with HTTPS inspection through
mitmproxy. The agent container sees only the selected project directory and
its own persistent home volume; it does not mount the host home directory or
the Docker socket.

## Requirements

- Docker Desktop
- An Anthropic account or API access for Claude Code

## Build and start

From this directory:

```sh
docker compose build
docker compose run --rm agent
```

The shell opens in `/workspace`. Start either tool:

```sh
claude
opencode
```

Sign in to Claude Code on first run. In OpenCode, use `/connect` and select
Anthropic. Both tools keep their login state and local session/config data in
the Docker volume `agent_home`, not in the project directory.

Open the mitmproxy web UI at
[http://127.0.0.1:18081](http://127.0.0.1:18081). Override the host port with
`PROXY_UI_PORT` if needed.
The one-time access token is printed in the proxy logs:

```sh
docker compose logs proxy
```

The UI listens on host loopback only. Decrypted flows stay in memory while
mitmproxy runs and are also automatically saved as daily `.mitm` flow files
under `logs/`. The directory is excluded from Git and Docker build context,
and files are created with owner-only permissions. There is no automatic
retention cleanup, so the files accumulate until you remove them. Stop the
containers with `docker compose down`; named volumes and saved flow files are
preserved.

To follow proxy process logs:

```sh
docker compose logs -f proxy
```

These are separate from the captured HTTP(S) traffic shown in mitmweb and
saved under `logs/`.

To print a saved capture in detail (replace the date with the file you want):

```sh
docker compose exec proxy mitmdump -n \
  -r /logs/flows-YYYY-MM-DD.mitm \
  --set flow_detail=4
```

To work on another local project, pass its absolute path:

```sh
WORKSPACE="$HOME/path/to/project" docker compose run --rm agent
```

Docker Desktop must be allowed to share that path. The selected project is
mounted read-write, so either agent can modify its files.

## Traffic inspection

The agent joins only an internal Docker network and is configured to send
HTTP(S) through mitmproxy. The proxy alone also joins an outbound network, so
the agent cannot bypass it with direct external connections. A generated
mitmproxy CA is trusted inside the agent container to decrypt HTTPS. Its
private key remains in the proxy's Docker volume and is not mounted into the
agent.

This makes request and response contents visible, including prompts, source
code, authorization headers, cookies, and API tokens. Treat the mitmweb UI
and its access token as sensitive. The saved flow files contain the same
decrypted content, so protect and delete them deliberately. The CA is trusted
only inside this container, not installed on macOS.

Clients that ignore proxy environment variables will fail to reach external
services rather than bypass inspection. DNS lookups are handled by Docker and
are not shown as HTTP flows.

### Architecture

```mermaid
flowchart LR
  subgraph host["macOS host"]
    project["Project directory<br/>WORKSPACE bind mount"]
    ui["mitmweb UI<br/>127.0.0.1:18081"]
    captures["logs/*.mitm<br/>daily, owner-only"]
  end

  subgraph docker["Docker Compose"]
    subgraph isolated["Internal network — no direct egress"]
      agent["Agent container<br/>Claude Code + OpenCode<br/>non-root"]
      proxy["mitmproxy<br/>HTTP(S) + TLS inspection"]
    end
    outbound["Outbound network"]
    home[("agent_home<br/>auth, config, sessions")]
    ca_private[("mitm_proxy_state<br/>private CA key")]
    ca_public[("mitm_ca_public<br/>public CA cert")]
  end

  apis["Anthropic and other HTTPS APIs"]

  project -->|read/write mount| agent
  agent -->|HTTP_PROXY / HTTPS_PROXY| proxy
  agent --- home
  proxy --- ca_private
  proxy -->|exports public cert| ca_public
  ca_public -->|read-only mount| agent
  proxy --> outbound --> apis
  proxy -->|saved decrypted flows| captures
  proxy -->|loopback port| ui
```

## Prompt cache

On first container start, these project templates are copied into the
persistent home volume as global settings, so they apply even when `WORKSPACE`
points at a different project:

- `.claude/settings.json`
- `.opencode/opencode.json`

Cache warming is left off to avoid sending periodic requests. A one-hour TTL
can be configured when useful, but Anthropic bills cache writes at a higher
rate for that lifetime. Claude Code's `promptCacheTtl` setting requires
Claude Code v2.1.242 or later.

## Isolation notes

- The container runs as the unprivileged `node` user, drops Linux
  capabilities, and has `no-new-privileges`.
- Only the selected project and the container's named home volume are mounted.
- The proxy UI is published only on `127.0.0.1:18081`; the proxy port and
  Docker socket are not exposed to the host.
- Prompts and project context sent to Claude still leave the machine after
  passing through the local proxy.
- The default image build installs the latest CLI releases. For reproducible
  builds, pass package versions as build arguments:

  ```sh
  docker compose build \
    --build-arg CLAUDE_CODE_VERSION=VERSION \
    --build-arg OPENCODE_VERSION=VERSION
  ```

References:

- [Claude Code installation](https://code.claude.com/docs/en/setup)
- [Claude Code prompt caching](https://code.claude.com/docs/en/prompt-caching)
- [OpenCode Docker](https://opencode.ai/docs/cli/web)
- [OpenCode prompt caching](https://opencode.ai/docs/models)
- [mitmproxy certificates](https://docs.mitmproxy.org/stable/concepts/certificates/)
- [mitmproxy options](https://docs.mitmproxy.org/stable/concepts/options/)
- [Docker Compose internal networks](https://docs.docker.com/compose/how-tos/networking/)
