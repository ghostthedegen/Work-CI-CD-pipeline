import json
from pathlib import Path

service_file = Path("services.txt")

if service_file.exists():
    print("Service file exist")
else:
    print("Service file does not exist")

services = {}

try:
    with open("services.txt", "r") as file:
        for line in file:
            clean_line = line.strip()
            if not clean_line:
                continue
            # services.txt is space separated: "<service> <status>"
            parts = clean_line.split()
            service = parts[0]
            status = parts[1]
            services[service] = status

except FileNotFoundError:
    print("Service.txt is not found")
except PermissionError:
    print("Permission denied when reading services.txt")

def health_report(services):

    running_container = 0
    stopped_container = 0 
    unknown_container = 0
    stopped_container_list = []

    for service, status in services.items():
        if status == "running":
            running_container += 1 
        elif status == "stopped":
            stopped_container += 1
            stopped_container_list.append(service)
        else: 
            unknown_container += 1
    return running_container, stopped_container, unknown_container, stopped_container_list

running, stopped_count, unknown, stopped_list = health_report(services)

healthy = stopped_count == 0 and unknown == 0

print("SERVICE HEALTH REPORT")
print(f"Running: {running}")
print(f"Stopped: {stopped_count}")
print(f"Unknown: {unknown}")
print(f"System health: {healthy}")

for service in stopped_list:
    print(f"{service}")

with open("health_report.txt", "w") as file:
    
    file.write(f"Running: {running}\n" f"Stopped: {stopped_count}\n" f"Unknown: {unknown}\n" f"System health: {healthy}\n")

    for service in stopped_list:
        file.write(f"{service}\n")

report = {
    "running": running,
    "stopped": stopped_count,
    "unknown": unknown,
    "stopped_services": stopped_list,
    "healthy": healthy
}

with open("health_report.json", "w") as file:
    json.dump(report, file, indent=4)



    
        
    

   