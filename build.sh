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


if [ -z "$TARGET_USERNAME" ] || [ -z "$TARGET_IP" ] || [ -z "$TARGET_PASSWORD" ]; then
  logErrorMessage "Target Server credentials are missing"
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

  sshpass -p "$TARGET_PASSWORD" ssh \
  -o StrictHostKeyChecking=no \
  -o UserKnownHostsFile=/dev/null \
  -o ServerAliveInterval=30 \
  -o ServerAliveCountMax=5 \
  "$TARGET_USERNAME@$TARGET_IP" \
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
