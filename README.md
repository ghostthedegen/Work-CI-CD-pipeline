# Ansible DevOps Lab

A practical DevOps lab for learning and practising Git, Ansible, Docker, Docker Compose, Linux administration, health checks, fail guards, handlers, and Molecule.

The project uses a main Ansible playbook to deploy and manage services across multiple Ubuntu servers.

## Architecture

The Ansible control node manages two Ubuntu servers:

- devops1
- devops2

The main playbook imports individual roles for each service.

```text
site.yml
├── docker_install
├── redis
├── rabbitmq
├── uptime_kuma
├── nginx
└── fail2ban
```

## Roles

### Docker

Installs Docker and ensures the Docker service is running and enabled.

### Redis

Deploys Redis using Docker Compose.

Features include:

- Persistent Redis data
- AOF persistence
- Memory limits
- Docker prerequisite guards
- Container state verification
- Redis PING health check

### RabbitMQ

Deploys RabbitMQ using Docker Compose.

Features include:

- Persistent RabbitMQ data
- AMQP port
- Management UI port
- Docker prerequisite guards
- Container state verification
- RabbitMQ diagnostics health check

### Uptime Kuma

Deploys Uptime Kuma using Docker Compose.

Features include:

- Persistent application data
- Container verification
- HTTP health check
- Retry logic while the application starts

### Nginx

Deploys an Nginx container with a custom Jinja2-generated webpage.

Features include:

- Custom HTML template
- Docker Compose deployment
- Container verification
- HTTP health check

### Fail2ban

Installs and configures Fail2ban directly on the Ubuntu hosts.

Features include:

- SSH protection
- Jinja2-generated jail configuration
- Handler-based service restart
- Fail2ban service health check
- SSH jail verification

## Project Structure

```text
ansible-devops-lab/
├── ansible.cfg
├── inventory/
├── playbooks/
│   └── site.yml
├── roles/
│   ├── docker_install/
│   ├── redis/
│   ├── rabbitmq/
│   ├── uptime_kuma/
│   ├── nginx/
│   └── fail2ban/
└── README.md
```

## How to Run

From the project root, check that Ansible can see the inventory:

```bash
ansible-inventory --graph
```

Test connectivity to the managed servers:

```bash
ansible devops_servers -m ping
```

Run a syntax check:

```bash
ansible-playbook playbooks/site.yml --syntax-check
```

Deploy the full environment:

```bash
ansible-playbook playbooks/site.yml
```

Run the playbook a second time to verify idempotency.

A successful second run should ideally show:

```text
changed=0
failed=0
unreachable=0
```

## Prerequisites

The Ansible control node requires:

- Ansible
- Python 3
- SSH access to the managed Ubuntu servers
- An SSH private key configured in `ansible.cfg`
- `community.docker` Ansible collection

The managed servers require:

- Ubuntu
- Python 3
- sudo access for the Ansible user

Docker itself is installed and managed by the `docker_install` role.

## Concepts Practised

This project includes practical use of:

- Ansible inventories
- Roles
- Defaults and variables
- Jinja2 templates
- Docker and Docker Compose
- `register`
- `when`
- `changed_when`
- `failed_when`
- `ansible.builtin.fail`
- Handlers and `notify`
- `flush_handlers`
- Container health checks
- HTTP health checks
- Retry and `until` logic
- Persistent Docker volumes
- Linux services with systemd
- Git feature branches and merges
- Idempotent infrastructure automation

## Version 1

Version 1 deploys and verifies:

- Docker
- Redis
- RabbitMQ
- Uptime Kuma
- Nginx
- Fail2ban

Future versions will focus on a more production-style Ansible structure, testing, tags, service-specific configuration, and orchestration.