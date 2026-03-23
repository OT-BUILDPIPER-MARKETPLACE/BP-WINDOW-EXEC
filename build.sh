#!/bin/bash

source /opt/buildpiper/shell-functions/functions.sh
source /opt/buildpiper/shell-functions/log-functions.sh
source /opt/buildpiper/shell-functions/git-functions.sh


if [ -z "$FERNET_KEY" ]; then
  logErrorMessage "FERNET_KEY is not set"
  exit 1
fi

TARGET_USERNAME=$(python3 - <<PY
import os, json
from cryptography.fernet import Fernet

data = json.loads(os.environ['CREDENTIAL_MANAGEMENT'])
fernet = Fernet(os.environ['FERNET_KEY'].encode())

val = data["integration_1"].get("CREDENTIAL_USERNAME")

if val:
    print(fernet.decrypt(val.encode()).decode())
else:
    print("")
PY
)

TARGET_PASSWORD=$(python3 - <<PY
import os, json
from cryptography.fernet import Fernet

data = json.loads(os.environ['CREDENTIAL_MANAGEMENT'])
fernet = Fernet(os.environ['FERNET_KEY'].encode())

val = data["integration_1"].get("CREDENTIAL_PASSWORD")

if val:
    print(fernet.decrypt(val.encode()).decode())
else:
    print("")
PY
)

TARGET_TOKEN=$(python3 - <<PY
import os, json
from cryptography.fernet import Fernet

data = json.loads(os.environ['CREDENTIAL_MANAGEMENT'])
fernet = Fernet(os.environ['FERNET_KEY'].encode())

val = data["integration_1"].get("CREDENTIAL_ACCESS_TOKEN_OR_KEY")

if val:
    print(fernet.decrypt(val.encode()).decode())
else:
    print("")
PY
)

TARGET_KEY_VALUE=$(python3 - <<PY
import os, json

data = json.loads(os.environ['CREDENTIAL_MANAGEMENT'])

val = data["integration_1"].get("CREDENTIAL_KEY_VALUE_PAIR")

print("" if val is None else val)
PY
)


export TARGET_USERNAME
export TARGET_PASSWORD
export TARGET_TOKEN
export TARGET_KEY_VALUE


if [ "$DEBUG" = true ]; then
  set -x
fi

TARGET_USERNAME="$TARGET_USERNAME"
TARGET_PASSWORD="$TARGET_PASSWORD"
TARGET_IP="$TARGET_IP"
REMOTE_COMMAND="${REMOTE_COMMAND}"

logInfoMessage "===== Starting Remote Execution ====="
logInfoMessage "Target Server IP: $TARGET_IP"

if [ -z "$TARGET_IP" ]; then
    add_event "FETCHING TARGET DETAILS" "Failed" "Target server IP is missing" "Target Server IP: $TARGET_IP"
  exit 1
else
    add_event "FETCHING TARGET DETAILS" "Successful" "Target server IP fetched successfully" "Target Server IP: $TARGET_IP"
fi


if [ -z "$TARGET_USERNAME" ] || [ -z "$TARGET_IP" ] || [ -z "$TARGET_PASSWORD" ]; then
  logErrorMessage "Target Server credentials are missing"
  exit 1
fi

if [ -n "$REMOTE_COMMAND" ]; then
    logInfoMessage "Remote command to execute: $REMOTE_COMMAND"
    add_event "ARTIFACT BUILD" "Successful" "Remote command provided for execution" "Command: $REMOTE_COMMAND"
    else
    logErrorMessage "REMOTE_COMMAND is not provided"
    add_event "ARTIFACT Build" "Failed" "Remote command is missing for execution" "REMOTE_COMMAND variable is empty"
    exit 1
fi

logInfoMessage "Executing remote command..."

ESCAPED_COMMAND=$(printf '%s\n' "$REMOTE_COMMAND" | sed 's/"/\\"/g')

MAX_RETRY=3
COUNT=1

while [ $COUNT -le $MAX_RETRY ]; do
  logInfoMessage "Attempt $COUNT to execute command..."
  add_event "REMOTE ATTEMPT" "Successful" "Attempting to execute remote command" "Attempt: $COUNT"

  sshpass -p "$TARGET_PASSWORD" ssh \
  -o StrictHostKeyChecking=no \
  -o UserKnownHostsFile=/dev/null \
  -o ServerAliveInterval=30 \
  -o ServerAliveCountMax=5 \
  "$TARGET_USERNAME@$TARGET_IP" \
  "powershell -NoProfile -ExecutionPolicy Bypass -Command \"$ESCAPED_COMMAND\"" && break

  logErrorMessage "Attempt $COUNT failed"
  add_event "REMOTE ATTEMPT" "Failed" "Attempt to execute remote command failed" "Attempt: $COUNT"

  COUNT=$((COUNT+1))
  sleep 5
done

if [ $COUNT -gt $MAX_RETRY ]; then
  logErrorMessage "All retries failed"
  add_event "ARTIFACT STATUS" "Failed" "All attempts to execute remote command failed" "Code deployment to target server failed after $MAX_RETRY attempts"
  TASK_STATUS=1
else
  logInfoMessage "Command executed successfully"
  add_event "ARTIFACT STATUS" "Successful" "Remote command executed successfully" "Code deployed successfully to target server"
  TASK_STATUS=0
fi

saveTaskStatus ${TASK_STATUS} ${ACTIVITY_SUB_TASK_CODE}
