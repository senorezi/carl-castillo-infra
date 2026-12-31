# carl-castillo-infra

The code that will build the server behind [carlcastillo.dev](https://carlcastillo.dev) and its projects, using Ansible.

**It doesn't manage the server yet.** So far it has the server's base and Postgres, which are tested on GitHub's temporary machines. The server still runs on [the older setup scripts](https://github.com/senorezi/carl-castillo-portfolio/tree/main/server).

## Folders

| Folder | What |
|---|---|
| `ansible/` | `site.yml` lists the roles the server gets. `inventories/` says which machine to set up, and its settings. |
| `ansible/roles/base/` | What every server needs before any project |
| `ansible/roles/postgres/` | The database server that the projects share |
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

## How it's tested

On every push, GitHub Actions starts a temporary Ubuntu 26.04 machine and:

1. checks the playbook with `ansible-lint`;
2. runs the playbook;
3. runs it again. The second run must change nothing, which shows that it's safe to repeat;
4. logs in as `deploy` over SSH and uses `sudo`, then checks the SSH settings, the firewall and the swap file;
5. checks that Postgres runs, has no network port, and refuses an account that pretends to be another.

## Projects on the server

Each one has its own repository, with its own code and tests:

- [carl-castillo-portfolio](https://github.com/senorezi/carl-castillo-portfolio)
- [past-discounts](https://github.com/senorezi/past-discounts)
- [dividend-tracker](https://github.com/senorezi/dividend-tracker)
- [job-tracker](https://github.com/senorezi/job-tracker)

---

Copyright © 2026 Carl Castillo. All rights reserved. The code is public to read; it isn't licensed for reuse.
