# ==========================================================
# 1. DICTIONARIES
# ==========================================================

# Dictionaries store data as key:value pairs.

servers = {
    "devops1": "192.168.56.111",
    "devops2": "192.168.56.112"
}

ports = {
    "SSH": 22,
    "Redis": 6379,
    "RabbitMQ": 5672
}


# ==========================================================
# 2. TYPE CONVERSION + TRY / EXCEPT
# ==========================================================

# int() converts something into a whole number.
# float() converts something into a decimal number.
# try/except lets us handle errors without crashing.

port_text = "6379"
cpu_text = "72.5"

try:
    port_number = int(port_text)
    print(f"Port: {port_number}")
    print(type(port_number))

except ValueError:
    print("Port must be a whole number")


try:
    cpu_usage = float(cpu_text)
    print(f"CPU: {cpu_usage}")
    print(type(cpu_usage))

except ValueError:
    print("CPU must be a number")


# ==========================================================
# 3. FILE HANDLING - WRITE
# ==========================================================

# "w" writes to a file.
# It creates the file if it doesn't exist.
# It overwrites the file if it already exists.

with open("status.txt", "w") as file:
    content = file.write("redis is cool")

# write() returns the number of characters written.
print(content)


# ==========================================================
# 4. FILE HANDLING - APPEND
# ==========================================================

# "a" adds text to the end without deleting existing content.
# \n creates a new line.

with open("devops.log", "a") as file:
    file.write("Redis healthy\n")


# ==========================================================
# 5. JSON - DUMPS
# ==========================================================

import json

# json.dumps()
# Python data -> JSON string

service_data = {
    "service": "redis",
    "port": 6379,
    "healthy": True
}

result = json.dumps(service_data)

print(result)


# ==========================================================
# 6. JSON - LOADS
# ==========================================================

# json.loads()
# JSON string -> Python data

data = '{"server": "devops1", "healthy": true}'

result = json.loads(data)

print(result)
print(result["server"])


# ==========================================================
# 7. JSON - LOAD FROM FILE
# ==========================================================

# json.load()
# Reads JSON from a file and turns it into Python data.

with open("redis.json", "r") as file:
    data = json.load(file)

print(data)


# ==========================================================
# 8. DICTIONARY .get()
# ==========================================================

# .get() safely gets a value from a dictionary.
# We can provide a default if the key doesn't exist.

redis_port = ports.get("Redis")
mongodb_port = ports.get("MongoDB", "Not found")

print(f"Redis port: {redis_port}")
print(f"MongoDB port: {mongodb_port}")


# ==========================================================
# 9. FUNCTIONS + RETURN
# ==========================================================

# Functions let us reuse code.
# return sends a value back from the function.

def get_category(service):
    if service == "SSH":
        return "remote access"

    elif service == "Redis":
        return "Database"

    elif service == "RabbitMQ":
        return "Message broker"


def get_port_type(port):
    if port < 1024:
        return "Privileged"
    else:
        return "Non Privileged"


# ==========================================================
# 10. COUNTERS AND LISTS
# ==========================================================

# These keep track of how many ports are privileged/non-privileged.

privileged_count = 0
non_privileged_count = 0

# This list stores non-privileged service names.

non_privileged_services = []


# ==========================================================
# 11. NESTED FOR LOOPS
# ==========================================================

# .items() gives us both the dictionary key and value.
#
# name = devops1
# ip = 192.168.56.111
#
# service = Redis
# port = 6379

for name, ip in servers.items():

    for service, port in ports.items():

        category = get_category(service)
        port_type = get_port_type(port)


        # ==================================================
        # 12. IF / ELSE + COUNTERS
        # ==================================================

        if port_type == "Privileged":
            privileged_count += 1

        else:
            non_privileged_count += 1
            non_privileged_services.append(service)


        # ==================================================
        # 13. BOOLEANS + RETRY LOOP
        # ==================================================

        # Start by assuming the connection failed.

        connected = False

        # range(1, 4) gives:
        # 1, 2, 3

        for attempts in range(1, 4):
            print(f"Attempting: {attempts}")

            # Simulate Redis/RabbitMQ connecting on attempt 2.

            if attempts == 2 and service in ["Redis", "RabbitMQ"]:
                connected = True

                # break stops the retry loop.
                break


        # ==================================================
        # 14. NOT
        # ==================================================

        # "not connected" is true when connected == False.

        if not connected:
            print("[FAIL] Connection failed")
        else:
            print("[PASS] Connected")


        print(
            f"{name} - {service} - {port} "
            f"- {category} - {port_type}"
        )


# ==========================================================
# 15. FINAL RESULTS
# ==========================================================

print()

print(f"Privileged: {privileged_count}")
print(f"Non Privileged: {non_privileged_count}")

print()
print("Non-privileged services:")

for service in non_privileged_services:
    print(service)