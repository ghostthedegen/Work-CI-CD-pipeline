services = ["docker", "redis", "nginx", "rabbitmq", "postgresql"]

statuses = ["running", "stopped", "running", "unknown", "stopped"]

print(len(services))

running_services = []
stopped_services = []
unknown_services = []

for i, service in enumerate(services):
    if statuses[i] == "running":
        print(f"{service} {statuses[i]}")
        running_services.append(service)
    elif statuses[i] == "stopped":
        print(f"{service} {statuses[i]}")
        stopped_services.append(service)
    else:
        print(f"{service} {statuses[i]}")
        unknown_services.append(service)

print(running_services)
print(stopped_services)
print(unknown_services)

def count_status(item, target):
    counter = 0 

    for status in item:
        if status == target:
            counter += 1
    return counter

def service_report(items):
    running = count_status(items, "running")
    stopped = count_status(items, "stopped")
    unknown = count_status(items, "unknown")

    return running, stopped, unknown 

result = service_report(statuses)

print(result)

service_statuses = {
    "docker": "running",
    "redis": "stopped",
    "nginx": "running",
    "rabbitmq": "unknown",
    "postgresql": "stopped"
}

service_statuses["mongodb"] = "running"

service_statuses["redis"] = "running"

del service_statuses["rabbitmq"]

if "docker" in service_statuses:
    print("docker exist")

elasticsearch_status = service_statuses.get("elasticserach", "not found")

if elasticsearch_status == "not found":
    print("elasticsearch is missing")

for service, status in service_statuses.items():
    if status == "running":
        print(f"{service} {status}")

service_name = "postgresql"

postgresql_status = service_statuses.get(service_name, "not found")

if postgresql_status == "not found":
    print(f"{service_name} is missing")
elif postgresql_status == "running":
    print(f"{service_name} is running")
elif postgresql_status == "stopped":
    print(f"{service_name} is stopped")
else:
    print(f"{service_name} unexpected status")

ERROR = 0
INFO = 0
WARNING = 0

error_messages = []


try:
    with open("server.log", "r") as log:
        for line in log:
            clean_line = line.strip()

            if "ERROR" in clean_line:
                print(clean_line)
                ERROR += 1 
                error_messages.append(clean_line)

            elif "WARNING" in clean_line:
                WARNING += 1 

            elif "INFO" in clean_line:
                INFO += 1

    print(f"Errors: {ERROR}")
    print(f"Warnings: {WARNING}")
    print(f"Info: {INFO}")

    with open("error_report.txt", "w") as file:
        for error in error_messages:
            file.write(f"{error}\n")

    with open("error_report.txt", "a") as file:
        file.write(f"Total errors: {ERROR}\n")

except FileNotFoundError:
    print("File not found")

except PermissionError:
    print("permission denied")

else:
    print("Sucessfully Processed logs")

finally: 
    print("Script finished")

