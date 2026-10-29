services = {
    "redis": "running",
    "rabbitmq": "stopped",
    "nginx": "running"
}

failed_count = 0

for name, status in services.items():
    if status == "running":
        print(f"[PASS] {name} is running")
    else:
        print(f"[FAIL] {name} is {status}")
        failed_count += 1

print(f"Failed services: {failed_count}")

high_cpu = 0 

servers = {
    "devops1": 45,
    "devops2": 82,
    "devops3": 67
}

for name, usage in servers.items():
    if usage > 80:
        print(f"[WARNING] {name} CPU is high: {usage}%")
        high_cpu += 1
    else: 
        print(f"[PASS] {name} CPU is {usage}%")

print(f"High CPU servers: {high_cpu}")

def get_cpu_status(cpu):
    if cpu > 80:
        return "HIGH"
    else:
        return "NORMAL"
    
for name, usage in servers.items():
    status = get_cpu_status(usage)
    print(f"{name} - {usage} - {status}")

services = {
    "redis": 6379,
    "rabbitmq": 5672,
    "ssh": 22,
    "nginx": 443
}

privileged_services = []
non_privileged_services = []

def get_port_type(port):
   
    # Ports below 1024 are privileged (need root to bind)
    if port < 1024:
        return "Priviliged"
    else:
        return "Non-Priviliged"
        

for name, port in services.items():
    port_type = get_port_type(port)

    if port_type == "Priviliged":
        privileged_services.append(name)
    else:
        non_privileged_services.append(name)

    
print(f"Non-Privliliged: {non_privileged_services}")
print(f"Privliliged: {privileged_services}")
    
servers = {
    "devops1": 45,
    "devops2": 91,
    "devops3": 73
}

alert = []

for name, cpu_use in servers.items():
    if cpu_use > 80:
        alert.append(name)
    else:
        print(f"{name} CPU's is healthy")

print("Servers with alerts:")

for name in alert:
    print(name)

services = ["redis", "rabbitmq", "nginx"]

for i in range(len(services)):
    if services[i] == "rabbitmq":
        print(f"Found rabbitmq at index {i}")
    else: 
        print(f"{services[i]} is not rabbitmq")

ports = [22, 443, 6379, 5672]

for i in range(len(ports)):
    if ports[i] > 1024:
        print(f"Port: {ports[i]} is high")
    else:
        print(f"Port: {ports[i]} is low")

servers = ["devops1", "devops2", "devops3", "devops4"]

for i in range(len(servers)):
    print(f"Index {i} = {servers[i]}")


services = ["redis", "rabbitmq", "nginx", "ssh"]

for i in range(len(services) - 1):
    print(f"{services[i]} -> {services[i + 1]}")

statuses = ["running", "running", "stopped", "stopped"]

for i in range(1, len(statuses)):
    if statuses[i] == statuses[i - 1]:
        print(f"Index {i} matches previous")
    else:
        print(f"Index {i} is different from previous")