# syntax=docker/dockerfile:1
FROM scratch
COPY --chown=1000:1000 settings.json /home/agent/.pi/agent/settings.json
COPY --chown=1000:1000 themes/ /home/agent/.pi/agent/themes/
ENV USER=agent
