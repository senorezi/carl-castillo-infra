# carl-castillo-infra

The code that will build the server behind [carlcastillo.dev](https://carlcastillo.dev) and its projects, using Ansible.

**It doesn't manage the server yet.** So far it has the server's base, Postgres, Caddy and k3s, which are tested on GitHub's temporary machines. The server still runs on [the older setup scripts](https://github.com/senorezi/carl-castillo-portfolio/tree/main/server).

## Folders

| Folder | What |
|---|---|
| `ansible/` | `site.yml` lists the roles the server gets. `inventories/` says which machine to set up, and its settings. |
| `ansible/roles/base/` | What every server needs before any project |
| `ansible/roles/postgres/` | The database server that the projects share |
| `ansible/roles/caddy/` | The web server that passes visitors to each site |
| `ansible/roles/k3s/` | Kubernetes, which runs the projects' containers |
| `ansible/tests/` | What the checks run in k3s |
| `.github/workflows/` | The checks that run on every push |

## The base

| Part | What it does |
|---|---|
| Account | `deploy`, which logs in with an SSH key and can use `sudo` |
| SSH | Keys only. No passwords, and root can't log in. `fail2ban` blocks addresses that keep failing |
| Firewall | Only SSH is open |
| Updates | Security updates are installed every day. It doesn't restart the server by itself |
| Logs | Service logs are deleted after 14 days |
| Swap | A 2 GB file, used only when memory is short |

`base_deploy_keys` must hold at least one public SSH key. Without it the playbook stops before it changes anything, because turning off passwords would lock everyone out.

## Postgres

Postgres 18, from Ubuntu's own packages. It has no network port and no passwords: a program on the server connects through a local socket, and Postgres recognizes the account that runs it. Each project's databases and accounts aren't here yet.

## Caddy

Visitors reach Cloudflare, Cloudflare reaches Caddy over HTTPS, and Caddy passes each one to the right site.

- The firewall opens ports 80 and 443 only to Cloudflare's addresses, so nobody can go around it. A script refreshes the list every week.
- Every site gets the same security headers and daily visitor logs, which are deleted after 7 days.
- If new settings are wrong, the playbook stops before Caddy reloads, and the sites keep running.
- Certificates aren't in this repository. They go in `/etc/caddy/certs/` on the server.
- Caddy comes from its own package repository, so the daily security updates don't include it.

There are no sites here yet. Each comes with its project.

## k3s

[k3s](https://k3s.io) is a small version of Kubernetes that fits on one server. It will run each project's containers.

- **Caddy stays in front.** k3s's own web entry is turned off. A website in k3s gets a port that answers only on the server itself, where Caddy is.
- **The control port is closed to the internet.** Only containers can reach it.
- **Postgres stays outside k3s,** because containers are replaced on every deploy and the data must not be. A container gets the folder with Postgres's socket and runs with the number of its account on the server, so Postgres recognizes it as it would any other program. No passwords.
- **Each project may only use its own account numbers.** Postgres knows who connects by account number, and a project's own files choose the number, so Kubernetes refuses a pod with another project's. A project's namespace lists its numbers. The rule is `ansible/roles/k3s/files/project-accounts.yaml`; it also refuses root, extra rights, and every folder of the server except the one with Postgres's socket.
- **The version is fixed** in `ansible/roles/k3s/defaults/main.yml`, with the installer's checksum. Updating it is a pull request.

No project runs in it yet.

## How it's tested

On every push, GitHub Actions starts a temporary Ubuntu 26.04 machine and:

1. checks the playbook with `ansible-lint`;
2. runs the playbook;
3. runs it again. The second run must change nothing, which shows that it's safe to repeat;
4. logs in as `deploy` over SSH and uses `sudo`, then checks the SSH settings, the firewall and the swap file;
5. checks that Postgres runs, has no network port, and refuses an account that pretends to be another;
6. visits a small test site through Caddy over HTTPS, and checks that only Cloudflare's addresses can reach the web ports;
7. runs a website in k3s, and checks that it answers on the server itself but not from outside;
8. runs Past Discounts' scraper and website in k3s with Postgres and no passwords. The website must be able to read the public database, and must not be able to open the private one, pretend to be the scraper, or change anything;
9. tries 12 pods that break the rule on account numbers. Each must be refused, for the right reason.

## Projects on the server

Each one has its own repository, with its own code and tests:

- [carl-castillo-portfolio](https://github.com/senorezi/carl-castillo-portfolio)
- [past-discounts](https://github.com/senorezi/past-discounts)
- [dividend-tracker](https://github.com/senorezi/dividend-tracker)
- [job-tracker](https://github.com/senorezi/job-tracker)

---

Copyright © 2026 Carl Castillo. All rights reserved. The code is public to read; it isn't licensed for reuse.
