FROM node:22-bookworm-slim

ARG CLAUDE_CODE_VERSION=latest
ARG OPENCODE_VERSION=latest

RUN apt-get update \
    && apt-get install --yes --no-install-recommends \
        ca-certificates \
        git \
    && rm -rf /var/lib/apt/lists/*

RUN npm install --global \
    "@anthropic-ai/claude-code@${CLAUDE_CODE_VERSION}" \
    "@opencode/cli@${OPENCODE_VERSION}"

COPY .claude/settings.json /etc/unagent/claude-settings.json
COPY .opencode/opencode.json /etc/unagent/opencode.json
COPY docker/agent-entrypoint.sh /usr/local/bin/unagent-agent-entrypoint.sh
RUN chmod 0555 /usr/local/bin/unagent-agent-entrypoint.sh

WORKDIR /workspace
USER node

ENTRYPOINT ["/usr/local/bin/unagent-agent-entrypoint.sh"]
CMD ["bash"]
