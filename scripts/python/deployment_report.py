from pathlib import Path

def analyze_log(log_file):

    pass_count = 0
    warning_count = 0
    fail_count = 0

    failed_messages = []
    warning_messages = []
    passed_messages = []

    with open(log_file, "r") as file:

        for line in file:

            if "[PASS]" in line:
                pass_count += 1
                passed_messages.append(line.strip())

            elif "[FAIL]" in line:
                fail_count += 1
                failed_messages.append(line.strip())

            elif "[WARNING]" in line:
                warning_count += 1
                warning_messages.append(line.strip())


    if fail_count > 0:
        status = "FAILED"

    elif warning_count > 0:
        status = "WARNING"

    else:
        status = "PASSED"

    result = {
        "status": status,
        "pass": pass_count,
        "warning": warning_count,
        "fail": fail_count,
        "failed_messages": failed_messages,
        "warning_messages": warning_messages,
        "passed_messages": passed_messages,
        "total_check": pass_count + warning_count + fail_count
    }
    
    return result
    
servers = ["devops1", "devops2"]
for server in servers:
    server_pass = 0
    server_warning = 0
    server_fail = 0
    log_dir = Path(f"/home/ghost/ansible-devops-lab/collected_logs/{server}")
    log_files = log_dir.glob("*.log")

    for file in log_files:
        report = analyze_log(file)

        server_warning += report["warning"]
        server_fail += report["fail"]
        server_pass += report["pass"]

        print(f"File: {file.name}")
        print(f"Server: {server}")
        print(f"Status: {report['status']}")
        print(f"Pass: {report['pass']}")
        print(f"Warning: {report['warning']}")
        print(f"Fail: {report['fail']}")
        print(f"Total checks: {report['total_check']}")

        if report["fail"] > 0:
            for message in report["failed_messages"]:
                print(message)

        if report["warning_messages"]:
            for message in report["warning_messages"]:
                print(message)

        print("-" * 50)

    print(f"SERVER SUMMARY: {server}")
    print(f"Total Pass: {server_pass}")
    print(f"Total Warning: {server_warning}")
    print(f"Total Fail: {server_fail}")
    print("=" * 50)