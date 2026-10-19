import json

diagnosis = {
    "service": "rabbitmq",
    "status": "unhealthy",
    "action": "restart"
}

json_result = json.dumps(diagnosis)

print(json_result)

json_text = '{"service": "rabbitmq", "status": "unhealthy", "action": "restart"}'

data = json.loads(json_text)

print(data)
print(data["action"])

service = "redis"
status = "healthy"

if status == "healthy":
    print("Redis is healthy")
elif status == "unhealthy":
    print("Redis need recovery")
else:
    print("Redis status unknown")

service_status = {
    "redis": "healthy",
    "rabbitmq": "unhealthy",
    "ssh": "healthy"
}

if service_status["rabbitmq"] == "healthy":
    print ("rabbitmq is healthy")
elif service_status["rabbitmq"] == "unhealthy":
    print ("rabbitmq is unhealthy")
else: 
    print ("unknown")

def check_service(service, status):

    if status == "healthy":
        print (f"{service} is healthy")
    elif status == "unhealthy":
        print (f"{service} needs recovery")
    else:
        print (f"{service} status unknown")

check_service("redis", "healthy")
check_service("rabbitmq", "unhealthy")
check_service("ssh", "unknown")

def get_status(service, status):

    if status == "healthy":
        return "ok"
    elif status == "unhealthy":
        return "RECOVERY_NEEDED"
    else:
        return "UNKNOWN"

result = get_status("redis", "healthy")
print(result)

def diagnose_service(service, status):

    if status == "healthy":
        return {
            "service": service,
            "status": "healthy",
            "action": "none"
        }

    elif status == "unhealthy":
        return {
            "service": service,
            "status": "unhealthy",
            "action": "restart"
        }


redis_result = diagnose_service("redis", "healthy")
rabbitmq_result = diagnose_service("rabbitmq", "unhealthy")

rabbitmq_action = rabbitmq_result["action"]

print(rabbitmq_action)
print(redis_result)
print(rabbitmq_result)

allowed_actions = [
    "restart_redis",
    "restart_rabbitmq",
    "restart_ssh",
    "check_disk"
]

allowed_actions.append("restart_nginx")
allowed_actions.append("restart_docker")

action = "restart_rabbitmq"

if action in allowed_actions:
    print("Action allowed")
else:
    print("Action blocked")

print(allowed_actions)

services= [
    "redis",
    "rabbitmq",
    "ssh"
]

for loop in services:
    print(loop)

service_status = {
    "redis": "healthy",
    "rabbitmq": "unhealthy",
    "ssh": "healthy"
}

unhealthy_services = []

for service, status in service_status.items():
    if status == "unhealthy":
        print(f"{service} needs recovery")
        unhealthy_services.append(service)

print(unhealthy_services)

try:
    number = int("hello")
    print(number)

except:
    print("Something went wrong")

