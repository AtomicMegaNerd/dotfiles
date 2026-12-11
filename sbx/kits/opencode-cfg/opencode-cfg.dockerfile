# syntax=docker/dockerfile:1
FROM scratch
COPY --chown=1000:1000 opencode.json /home/agent/.config/opencode/opencode.json
COPY --chown=1000:1000 cli.json /home/agent/.config/opencode/cli.json
COPY --chown=1000:1000 agents/ /home/agent/.config/opencode/agents/
ENV USER=agent
