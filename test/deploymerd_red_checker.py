servers = {
    "devops1": 45,
    "devops2": 92,
    "devops3": 67
}

services = {
    "devops1": "running",
    "devops2": "running",
    "devops3": "stopped"
}

blocked = []
ready = []

for name, cpu in servers.items():
    status = services[name]

    if cpu <= 80 and status == "running":
        ready.append(name)
        print(f"[READY] {name} - CPU: {cpu}% - Service: {status}")
    else:
        blocked.append(name)
        print(f"[BLOCKED] {name} - CPU: {cpu}% - Service: {status}")

print("===== DEPLOYMENT SUMMARY =====")

print(f"Total servers: {len(servers)}")
print(f"Ready servers: {len(ready)}")
print(f"Blocked servers: {len(blocked)}")


print("Ready server list:")

for name in ready:
    print(f"{name}")

print("Blocked server list:")

for name in blocked:
    print(f"{name}")


logs = [
    "[INFO] Redis started successfully",
    "[ERROR] RabbitMQ connection failed",
    "[INFO] Nginx is running",
    "[WARNING] CPU usage is high",
    "[ERROR] Database connection timeout",
    "[INFO] Backup completed"
]

errors = []
warning_count = 0

for i in range(len(logs)):
    if "[ERROR]" in logs[i]:
        errors.append(logs[i])
    elif "[WARNING]" in logs[i]:
        warning_count += 1 

print(f"Total errors: {len(errors)}")
print(f"Total warnings: {warning_count}")

backups = {
    "devops1": 2,
    "devops2": 10,
    "devops3": 5,
    "devops4": 14
}

expired_backups = []

def check_backup_age(age):
    if age > 7:
        return "EXPIRED"
    else:
        return "VALID"


for name, age in backups.items():
    status = check_backup_age(age)

    if status == "VALID":
        print(f"[VALID] {name} - backup age: {age}")
    else:
        print(f"[EXPIRED] {name} - backup age: {age}")
        expired_backups.append(name)


print(f"Total expired: {len(expired_backups)}")

for name in expired_backups:
    print(name)