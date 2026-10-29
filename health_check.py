import json
from pathlib import Path

critical = 80
warning = 60

server_file = Path("server_usage.txt")

if server_file.exists():
    print("server file exist")
else:
    print("file server does not exist")

try:
    with open(server_file, "r") as file:
        for lines in file:
            clean_line = lines.strip()
            if not clean_line:
                continue

            usage = int(clean_line)

            if usage >= critical:
                print("CPU usage is high\n")
                print(f"{clean_line}")

            elif usage >= warning:
                print("CPU usage is getting higher\n")
                print(f"{clean_line}")
            else:
                print("CPU is at a stable stage")

except FileNotFoundError:
    print("file not found")

except PermissionError:
    print("unable to get the right permission for the file")

               
            