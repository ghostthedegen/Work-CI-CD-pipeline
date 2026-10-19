import json 
from pathlib import Path

server_file = Path("server.log")

if server_file.exists():
    print("Server log exist")
else:
    print("Server log does not exist")

log_lines = []

try:
    with open("server.log", "r") as file:
        for line in file:
            clean_line = line.strip()
            log_lines.append(clean_line)
        
except FileNotFoundError:
    print("File not found")

except PermissionError:
    print("Permission denied trying to access the file")

def analyse_log(log_lines):

    info_count = 0
    warning_count = 0
    error_count = 0 

    error_messages = []

    for arsenal in log_lines:

        if arsenal.startswith("INFO"):
            info_count += 1 
        elif arsenal.startswith("WARNING"):
            warning_count += 1
        elif arsenal.startswith("ERROR"):
            error_count += 1 
            error_messages.append(arsenal)

    return info_count, warning_count, error_count, error_messages

info_count, warning_count, error_count, error_messages = analyse_log(log_lines)

critical = error_count >= 3

print("LOG ANALYSIS REPORT")
print(f"Info: {info_count}")
print(f"Warning: {warning_count}")
print(f"Error: {error_count}")
print(f"Critical: {critical}")

if error_count == 0:
    print("No error detected")
else:
    print("Error message detected")
    for error in error_messages:
        print(error)

with open("log_report.txt", "w") as file:
    file.write(f"Info: {info_count}\n" f"Warning: {warning_count}\n" f"Error: {error_count}\n" f"Critical: {critical}\n")
    for errors_service in error_messages:
        file.write(f"Error_message: {errors_service}\n")

report = {
    "info" : info_count,
    "warning" : warning_count,
    "error" : error_count,
    "critical" : critical,
    "error_messages" : error_messages
}

with open("log_report.json", "w") as file:
    json.dump(report, file, indent=4)








