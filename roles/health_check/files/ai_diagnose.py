import sys
import json
import urllib.request
import urllib.error


if len(sys.argv) < 2:
    print("No problem provided")
    sys.exit(1)


problem = sys.argv[1]

allowed_actions = [
    "restart_redis",
    "restart_rabbitmq",
    "restart_ssh",
    "check_disk",
    "redeploy_redis",
    "redeploy_rabbitmq",
    "manual_investigation"
]


payload = {
    "model": "qwen3:1.7b",

    "system": """
You are a DevOps incident diagnostic assistant.

Analyse the provided incident.

Return ONLY JSON with exactly these fields:

cause
risk
action

risk must be one of:
low
medium
high

action must be one of:
restart_redis
restart_rabbitmq
restart_ssh
check_disk
redeploy_redis
redeploy_rabbitmq
manual_investigation
""",

    "prompt": problem,

    "format": "json",

    "stream": False,

    "think": False
}


request_data = json.dumps(payload).encode("utf-8")


request = urllib.request.Request(
    "http://127.0.0.1:11434/api/generate",
    data=request_data,
    headers={
        "Content-Type": "application/json"
    },
    method="POST"
)


try:
    with urllib.request.urlopen(request, timeout=120) as response:
        ollama_response = response.read().decode("utf-8")

except urllib.error.URLError as error:
    print(f"Failed to contact Ollama: {error}")
    sys.exit(1)


try:
    response_data = json.loads(ollama_response)

    ai_response = response_data["response"]

    diagnosis = json.loads(ai_response)

except (json.JSONDecodeError, KeyError):
    print("AI returned an invalid response")
    sys.exit(1)


cause = diagnosis.get("cause", "unknown")
risk = diagnosis.get("risk", "unknown")
action = diagnosis.get("action", "manual_investigation")


if action not in allowed_actions:
    action = "manual_investigation"


result = {
    "cause": cause,
    "risk": risk,
    "action": action
}


print(json.dumps(result))