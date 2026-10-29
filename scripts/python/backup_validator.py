from pathlib import Path
import time
import sys

MAXIMUM_AGE = 60
failed_checks = 0

backup_root = Path("/home/ghost/ansible-devops-lab/backups")

servers = ["devops1", "devops2"]

services = ["redis", "rabbitmq"]

for server in servers:
    for service in services:
        directory = backup_root / server / service
        
        backup_files = list(directory.glob("*.tar.gz"))
        
        if not backup_files:
            print(f"[FAIL] No backup files found in {directory}")
            failed_checks += 1
            continue

        newest_backup = max(
            backup_files,
            key=lambda file: file.stat().st_mtime
        )

        print(f"{server} - {service} - {newest_backup.name}")

        size = newest_backup.stat().st_size

        if size == 0:
            print("[FAIL] Backup is empty")
            failed_checks += 1
        else:
            print("[PASS] Backup is not empty")

        current_time = time.time()
        backup_time = newest_backup.stat().st_mtime
        age_seconds = current_time - backup_time
        age_minutes = age_seconds / 60

        print(f"Backup age: {age_minutes:.1f} minutes")

        
        if age_minutes > MAXIMUM_AGE:
            print("[FAIL] The file is too old")
            failed_checks += 1
        else:
            print("[PASS] The file is recent")

print(f"Total fails: {failed_checks}")

if failed_checks > 0:
    print("One or more backup checks failed")
    sys.exit(1)
else:
    print("All backup checks passed")
    sys.exit(0)
