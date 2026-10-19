def check_usage(name, cpu_usage, memory_usage):

    if cpu_usage >= 90 and memory_usage >= 90:
        print(f"{name}, CPU and Memory usage are critical")

    elif cpu_usage >= 90:
        print(f"{name}, CPU usage is critical")

    elif memory_usage >= 90:
        print(f"{name}, Memory usage is critical")

    elif cpu_usage >= 80 and memory_usage >= 80:
        print(f"{name}, CPU and Memory usage are high")

    elif cpu_usage >= 80:
        print(f"{name}, CPU usage is high")

    elif memory_usage >= 80:
        print(f"{name}, Memory usage is high")

    else:
        print(f"{name}, CPU and Memory usage are normal")

name = input("What is your name ? ")
cpu_usage = int(input("Enter CPU usage: "))
memory_usage = int(input("Enter Memory usage: "))
check_usage(name, cpu_usage, memory_usage)

def check_cpu(cpu_usage):

    if cpu_usage >= 90:
        return "critical"

    elif cpu_usage >= 80:
        return "high"

    else:
        return "normal"

result = check_cpu(85)
print(result)

def check_services(service, status):

    if status == "healthy":
        return "No action needed"

    elif status == "unhealthy":
        return "Restart service"

    else:
        return "Manual investigation needed"


service = input("What is the service name? ")
service_stat = input("Is it healthy or unhealthy? ")

result = check_services(service, service_stat)

print(f"{service}: {result}")

services =[
    "redis",
    "rabbitmq",
    "ssh"
]

def show_services(services):
    for loop_ser in services:
        print (loop_ser)

        
service_status = {
    "redis": "healthy",
    "rabbitmq": "unhealthy",
    "ssh": "healthy"
}


def check_services(service_status):

    for ser, status in service_status.items():

        if status == "healthy":
            print(f"{ser}: No action is needed")

        elif status == "unhealthy":
            print(f"{ser}: Recovery needed - restart service")

        else:
            print(f"{ser}: Manual investigation needed")


check_services(service_status)

service_status = {
    "redis": "healthy",
    "rabbitmq": "unhealthy",
    "ssh": "healthy",
    "nginx": "unhealthy"
}


def build_recovery_plan(services):

    recovery_plan = {}

    for service, status in services.items():

        if status == "unhealthy":

            if service == "redis":
                recovery_plan[service] = "restart_redis"

            elif service == "rabbitmq":
                recovery_plan[service] = "restart_rabbitmq"

            else:
                recovery_plan[service] = "manual_investigation"

    return recovery_plan


plan = build_recovery_plan(service_status)

for service, action in plan.items():
    print(f"{service}: {action}")

    

service_status = {
    "redis": "healthy",
    "rabbitmq": "unhealthy",
    "ssh": "healthy",
    "nginx": "unhealthy"
}


def build_recovery_plan(service_status):

    recovery_plan = {}

    for service, status in service_status.items():

        if status == "healthy":
            continue

        elif service == "redis":
            recovery_plan[service] = "restart_redis"

        elif service == "rabbitmq":
            recovery_plan[service] = "restart_rabbitmq"

        else:
            recovery_plan[service] = "manual_investigation"

    return recovery_plan


plan = build_recovery_plan(service_status)

for service, action in plan.items():
    print(f"{service}: {action}")


products = {
    "keyboard": 45,
    "mouse": 25,
    "headset": 60,
    "monitor": 180
}

def calculate_expensive_items(prices):

    expensive_item = {}

    for item, price in prices.items():

        if price <= 50:
            expensive_item[item] = price
        
    return expensive_item

result = expensive_item(products)

for item , price in products.items():
    print(f"{item}: {price}")

statuses = ["running", "stopped", "running", "unknown", "stopped", "running"]


def count_status(item, target):
    counter = 0
    for status in item:
        if status == target:
            counter += 1
    return counter

def health_report(items):

    run = count_status(items, "running")
    stop = count_status(items, "stopped")
    unknowns = count_status(items, "unknown")

    return run, stop, unknowns

result = health_report(statuses)
print(result)

services = {
    "docker": "running",
    "redis": "stopped",
    "nginx": "running",
    "rabbitmq": "stopped"
}

for service, status in services.items():
    if status == "running":
        print(service)

services = {
    "docker": "running",
    "redis": "stopped",
    "nginx": "running",
    "rabbitmq": "stopped"
}

del services["nginx"]

else:
    print("rabbitmq not found")


service_name = "docker"

status = services.get(service_name, "not found")

if status == "not found":
    print(f"{service_name} is missing")
elif status == "stopped":
    print(f"{service_name} is stopped")
elif status == "running":
    print(f"{service_name} is running")
else:
    print(f"{service_name} has unexpected status: {status}")

#i is the position (0, 1, 2, 3).
#service is the name at that position.
#statuses[i] retrieves the status at the same position.
#.append(service) adds the stopped service to your new list.

services = ["redis", "docker", "nginx", "rabbitmq"]
statuses = ["running", "stopped", "running", "stopped"]

def find_stopped(services, statuses):
    stopped_services = []

    for i, service in enumerate(services):
        if statuses[i] == "stopped":
            stopped_services.append(service)

    return stopped_services

result = find_stopped(services, statuses)
print(result)



with open("services.txt", "r") as file:
    for i in file:
        service = i.strip()

print(service)


#Important difference:
#- "r" = read
#- "w" = write
#- "w" will create the file if it doesn’t exist
#- "w" will overwrite the file if it already exists

try:
    counter = 0

    with open("app.log", "r") as file:
        for line in file:
            clean_line = line.strip()

            if "ERROR" in clean_line:
                print(clean_line)
                counter += 1

    print(f"Counter: {counter}")

expect FileNotFoundError:
    print("File not found")

except PermissionError:
    print("Permission denied")

#else in try will run it succeeds
else:
    print("File read successfully")

# will always run 
finally:
    print("Check complete")

with open("errors.txt", "w") as file:
    file.write("Redis connection failed\nRabbitMQ unavailable")

#- "a" = append (add new content to the end without deleting what’s already there.)

with open("errors.txt", "a") as file:
    file.write("Port 5342\n")
    
        

try:
    counter = 0
    with open("app.log", "r") as log:
        with open("errors.txt", "w") as file:    
            for lines in log:
                clean_line = lines.strip()

                if "ERROR" in clean_line:
                    print(clean_line)
                    file.write(f"{clean_line}\n")
                    counter +=1
                    
    print(f"Total errors: {counter}")

except FileNotFoundError:
    print("Log file not found")
    

#.split() - splits the word individually

#Indexes start at 0:
#- parts[0] → "ERROR"
#- parts[1] → "redis"
#- parts[2] → "connection"
#- parts[3] → "failed"

log = "ERROR redis connection failed"
parts = log.split()

#clean_message becomes: error redis failed

message = "ERROR Redis Failed"
clean_message = message.lower()        


#.startswith() this would be true Because the string starts with "ERROR".

message = "ERROR Redis connection failed"
message.startswith("ERROR")

#.replace() Because .replace("ERROR", "WARNING") changes only "ERROR". It doesn’t lowercase the rest of the string.

message = "ERROR Redis failed"
new_message = message.replace("ERROR", "WARNING")

#The answer would be error

message = "ERROR Redis connection failed"
parts = message.lower().split()

print(parts[0])

#json.dump() → writes a Python object directly into a JSON file
#json.load() → reads JSON from a file and turns it into a Python object.
#json.dumps() → Python object to JSON string
#json.loads() → JSON string to Python object

#JSON object {} → Python dict
#JSON array [] → Python list
#JSON string → Python str
#JSON number → Python int / float
#JSON true/false → Python True/False
#JSON null → Python None

#path.exists()   # does it exist?
#path.is_file()  # is it a file?
#path.is_dir()   # is it a directory?

#Booleans: True and False represent whether a condition is true or not.
#and / or / not: and needs both conditions true, or needs one true, not flips True/False.
#Type conversion: int() makes whole numbers, float() makes decimals, str() makes text.
#range(): Generates numbers for loops; the stop value is not included, e.g. range(1, 4) gives 1, 2, 3.

#None: means “no value”; a function returns None automatically if there is no explicit return.
#input(): always returns a string unless you convert it with int(), float(), etc.
#Local vs global variables: variables inside a function are local; variables outside are global.
#NameError: Python cannot find the variable or name you tried to use.
#TypeError: you used an operation on incompatible data types.
#KeyError: you tried to access a dictionary key that does not exist.
#Nested data: lists and dictionaries can contain other lists/dictionaries, and you access deeper values by chaining keys/indexes.
#running, stopped_count, unknown, stopped_list = health_report() to unpack

    #PYTHON NOTES — HEALTH REPORT

    1. FUNCTION PARAMETERS

    def health_report(services):

    This means the function expects data to be passed into it.

    Call it like:

    health_report(services)


    2. COUNTERS GO BEFORE THE LOOP

    running_services = 0
    stopped_services = 0
    unknown_services = 0
    stopped = []

    Why?

    If they are inside the loop, they reset every time.


    3. LOOP THROUGH A DICTIONARY

    for service, status in services.items():

    .items() gives:

    service = dictionary key
    status = dictionary value

    Example:

    docker -> running
    redis -> stopped


    4. COUNTING

    running_services += 1

    Means:

    running_services = running_services + 1


    5. ADDING TO A LIST

    stopped.append(service)

    Example result:

    ["redis", "postgresql"]


    6. RETURNING MULTIPLE VALUES

    return running_services, stopped_services, unknown_services, stopped

    This returns 4 values together.

    Example:

    (2, 2, 1, ["redis", "postgresql"])


    7. STORE THE RESULT

    result = health_report(services)

    Then:

    result[0] = running count
    result[1] = stopped count
    result[2] = unknown count
    result[3] = stopped services list

    Remember:

    Python indexing starts at 0.


    8. UNPACKING

    Instead of:

    result[0]
    result[1]
    result[2]
    result[3]

    You can do:

    running, stopped_count, unknown, stopped_list = health_report(services)

    Then:

    print(running)
    print(stopped_count)
    print(unknown)
    print(stopped_list)


    9. MAIN FLOW

    data
    ↓
    function
    ↓
    loop
    ↓
    count/store
    ↓
    return
    ↓
    call function
    ↓
    store results
    ↓
    use results