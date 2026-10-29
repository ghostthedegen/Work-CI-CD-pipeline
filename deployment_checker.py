import shutil
from pathlib import Path

def check_command(command):

    if shutil.which(command) is not None:
        return True
    else:
        return False

docker = check_command("docker")
ansible = check_command("ansible")
git = check_command("git")

print(f"docker: {docker}")
print(f"ansible: {ansible}")
print(f"git: {git}")

def check_file(filepath):

    path = Path(filepath)
    
    if path.exists():
        return True
    else:
        return False

ansible_file = check_file("ansible.cfg")
inventory_file = check_file("inventory")
site = check_file("playbooks/site.yml")

print(f"ansible.cfg: {ansible_file}")
print(f"inventory: {inventory_file}")
print(f"site.yml: {site}")

result = {
    "docker": docker,
    "ansible": ansible,
    "git": git,
    "ansible.cfg": ansible_file,
    "inventory": inventory_file,
    "site.yml": site
}

deployment_ready = all(result.values())

if deployment_ready == True:
    print("DEPLOYMENT IS READY")
else:
    print("DEPLOYMENT IS NOT READY")

for name, status in result.items():
    if status == False:
        print(name)
