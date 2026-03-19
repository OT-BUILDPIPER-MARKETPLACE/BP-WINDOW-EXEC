#!/bin/bash

source /opt/buildpiper/shell-functions/functions.sh
source /opt/buildpiper/shell-functions/log-functions.sh

[ "$DEBUG" = true ] && set -x
set -e

sleep $SLEEP_DURATION


WINDOWS_USER="${WINDOWS_USER}"
WINDOWS_IP="${WINDOWS_IP}"
WINDOWS_PASSWORD="${WINDOWS_PASSWORD}"
REMOTE_COMMAND="${REMOTE_COMMAND}"

logInfoMessage "===== Starting Remote Execution ====="
logInfoMessage "Windows Host: $WINDOWS_IP"


if [ -z "$WINDOWS_USER" ] || [ -z "$WINDOWS_IP" ] || [ -z "$WINDOWS_PASSWORD" ]; then
  logErrorMessage "Windows credentials are missing"
  exit 1
fi

if [ -z "$REMOTE_COMMAND" ]; then
  logErrorMessage "REMOTE_COMMAND is not provided"
  exit 1
fi

logInfoMessage "Executing remote command..."

ESCAPED_COMMAND=$(printf '%s\n' "$REMOTE_COMMAND" | sed 's/"/\\"/g')

MAX_RETRY=3
COUNT=1

while [ $COUNT -le $MAX_RETRY ]; do
  logInfoMessage "Attempt $COUNT to execute command..."

  sshpass -p "$WINDOWS_PASSWORD" ssh \
  -o StrictHostKeyChecking=no \
  -o UserKnownHostsFile=/dev/null \
  -o ServerAliveInterval=30 \
  -o ServerAliveCountMax=5 \
  "$WINDOWS_USER@$WINDOWS_IP" \
  "powershell -NoProfile -ExecutionPolicy Bypass -Command \"$ESCAPED_COMMAND\"" && break

  logErrorMessage "Attempt $COUNT failed"
  COUNT=$((COUNT+1))
  sleep 5
done

if [ $COUNT -gt $MAX_RETRY ]; then
  logErrorMessage "All retries failed"
  TASK_STATUS=1
else
  logInfoMessage "Command executed successfully"
  TASK_STATUS=0
fi

saveTaskStatus ${TASK_STATUS} ${ACTIVITY_SUB_TASK_CODE}
