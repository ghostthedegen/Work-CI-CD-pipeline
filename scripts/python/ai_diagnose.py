import sys
import json
import urllib.request

if len(sys.argv) < 2:
    print("No problem provided")
    sys.exit()

problem = sys.argv[1]

print(f"Problem: {problem}")

payload = {
    "model": "qwen3:1.7b",
    "prompt": problem,
    "stream": False,
    "think": False
}

data = json.dumps(payload).encode("utf-8")

request = urllib.request.Request(
    "http://127.0.0.1:11434/api/generate",
    data=data,
    headers={"Content-Type": "application/json"}
)

with urllib.request.urlopen(request) as response:
    response_data = response.read().decode("utf-8")

print(response_data)