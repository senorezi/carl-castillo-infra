# carl-castillo-infra

The code that will build the server behind [carlcastillo.dev](https://carlcastillo.dev) and its projects, using Ansible.

**It doesn't manage the server yet.** So far it has the server's base, Postgres, Caddy, k3s, Flux and what the first project needs, Dividend Tracker. All of it is tested on GitHub's temporary machines. The server still runs on [the older setup scripts](https://github.com/senorezi/carl-castillo-portfolio/tree/main/server).

## Folders

| Folder | What |
|---|---|
| `ansible/` | `site.yml` lists the roles and the projects the server gets. `inventories/` says which machine to set up, and its settings. |
| `ansible/roles/base/` | What every server needs before any project |
| `ansible/roles/postgres/` | The database server that the projects share |
| `ansible/roles/caddy/` | The web server that passes visitors to each site |
| `ansible/roles/k3s/` | Kubernetes, which runs the projects' containers |
| `ansible/roles/flux/` | Flux, which deploys the projects' new versions |
| `ansible/roles/project/` | The steps that prepare the server for a project, the same for each |
| `ansible/projects/` | One folder per project, with its own values for those steps. So far `dividend_tracker/` |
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

Postgres 18, from Ubuntu's own packages. It has no network port and no passwords: a program on the server connects through a local socket, and Postgres recognizes the account that runs it. Each project's databases and accounts come from its folder in `ansible/projects/`.

## Caddy

Visitors reach Cloudflare, Cloudflare reaches Caddy over HTTPS, and Caddy passes each one to the right site.

- The firewall opens ports 80 and 443 only to Cloudflare's addresses, so nobody can go around it. A script refreshes the list every week.
- Every site gets the same security headers and daily visitor logs, which are deleted after 7 days.
- If new settings are wrong, the playbook stops before Caddy reloads, and the sites keep running.
- Certificates aren't in this repository. They're copied by hand to `/etc/caddy/certs/` on the server, once: `carlcastillo.dev.pem` and `carlcastillo.dev-key.pem`. Without them the playbook stops before it changes anything.
- Caddy comes from its own package repository, so the daily security updates don't include it.

Each site's file is in its project's folder.

## k3s

[k3s](https://k3s.io) is a small version of Kubernetes that fits on one server. It will run each project's containers.

- **Caddy stays in front.** k3s's own web entry is turned off. A website in k3s gets a port that answers only on the server itself, where Caddy is.
- **The control port is closed to the internet.** Only containers can reach it.
- **Postgres stays outside k3s,** because containers are replaced on every deploy and the data must not be. A container gets the folder with Postgres's socket and runs with the number of its account on the server, so Postgres recognizes it as it would any other program. No passwords.
- **Each project may only use its own account numbers.** Postgres knows who connects by account number, and a project's own files choose the number, so Kubernetes refuses a pod with another project's. A project's namespace lists its numbers. The rule is `ansible/roles/k3s/files/project-accounts.yaml`; it also refuses root, extra rights, and every folder of the server except the one with Postgres's socket.
- **The version is fixed** in `ansible/roles/k3s/defaults/main.yml`, with the installer's checksum. Updating it is a pull request.

No project runs in it yet.

## Flux

[Flux](https://fluxcd.io) runs in k3s and deploys the projects. Every minute it looks at the branch `live` of each project's repository, and makes k3s match the files in its `deploy/k8s/` folder.

- **GitHub has no key to the server.** The server fetches its changes, and the repositories are public, so it needs no key either.
- **To go back to an older version,** revert the commit on `live`.
- **A version that doesn't work** gets no visitors: the old one keeps running until the next commit fixes it.
- **Changes made by hand in k3s are undone** within 10 minutes.
- **A project's files can change only what's inside its own space:** its websites, scheduled jobs, ports and settings files. They can't change the list of its account numbers, or anything of another project or of Flux.
- **The version is fixed** in `ansible/roles/flux/defaults/main.yml`, with the download's checksum. Only the two parts we use are installed.

To see what it does, on the server: `sudo KUBECONFIG=/etc/rancher/k3s/k3s.yaml flux get all --all-namespaces`

## Projects

The steps are written once, in `ansible/roles/project/`. Each project has a folder in `ansible/projects/` with only what's its own:

| File | Holds |
|---|---|
| `project.yml` | Its name, repository, account numbers, backup time, and which secrets it needs |
| `database.sql` | Its database, and what each account may do |
| `NAME.caddy` | Its web address |

To add a project, make its folder and add it to the list in `ansible/site.yml`. In k3s, its website must be a Deployment called `website`, and gets its secrets from the Secret `website-settings`.

## Dividend Tracker

The first project. Its folder prepares the server. What runs in k3s, the website and its daily price fetch, is in [its own repository](https://github.com/senorezi/dividend-tracker/tree/main/deploy/k8s), and the checks here try it out.

| Part | What it does |
|---|---|
| Accounts | One for the website, one that owns the tables, one for the backup |
| Database | `dividends`, empty. The website's image makes the tables. No other project's account can open it |
| Backup | Every night at 3:40 AM Eastern, newest 7 kept, on the same server. The website can't open them |
| Web address | Caddy sends `dividends.carlcastillo.dev` to port 30011, and refuses visitors who try to start the daily price fetch |
| Space in k3s | The namespace `dividend-tracker`, which may use the account numbers 3011 and 3012 |
| Secrets | Copied from the server's files into k3s, where the website gets them. A changed one restarts the website |

**The secrets are never in this repository.** They're in two files on the server that only root can read, in the same format as on the current server, and without quotes around the values:

| File in `/etc/dividend-tracker/` | Must have | May have |
|---|---|---|
| `web.env` | `MASSIVE_API_KEY`, `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET`, `AUTH_ALLOWED_EMAIL`, `SESSION_SECRET` | The site's other settings |
| `refresh.env` | `DIVIDENDS_REFRESH_SECRET` | `HEALTHCHECK_REFRESH_URL` |
| `backup.env` | | `HEALTHCHECK_BACKUP_URL` |

Without the ones it must have, the playbook stops before it changes anything. To change a secret, edit the file and run the playbook.

## Account numbers

An account's number can't change once it's in use, because files and Kubernetes know the account only by its number.

| Number | Account | Project |
|---|---|---|
| 3001–3010 | Kept for its accounts. The tests use 3001 and 3002 | Past Discounts |
| 3011 | `dividends`, the website | Dividend Tracker |
| 3012 | `dividends-owner`, which owns the tables | Dividend Tracker |
| 3013 | `dividends-backup`, which isn't allowed in k3s | Dividend Tracker |

## How it's tested

On every push, GitHub Actions starts a temporary Ubuntu 26.04 machine and:

1. checks the playbook with `ansible-lint`;
2. runs the playbook, which must stop at once without a certificate or the secrets, and work with made-up ones;
3. runs it again. The second run must change nothing, which shows that it's safe to repeat;
4. logs in as `deploy` over SSH and uses `sudo`, then checks the SSH settings, the firewall and the swap file;
5. checks that Postgres runs, has no network port, and refuses an account that pretends to be another;
6. visits a small test site through Caddy over HTTPS, and checks that only Cloudflare's addresses can reach the web ports;
7. runs a website in k3s, and checks that it answers on the server itself but not from outside;
8. runs Past Discounts' scraper and website in k3s with Postgres and no passwords. The website must be able to read the public database, and must not be able to open the private one, pretend to be the scraper, or change anything;
9. tries 12 pods that break the rule on account numbers. Each must be refused, for the right reason;
10. lets Flux deploy Dividend Tracker from a copy of its branch `live`, visits it through Caddy, and tries what each of its accounts can do in Postgres. It keeps visiting while a new version is pushed, then a broken one, then a rollback, and every visit must be answered;
11. pushes files that give the project another one's account number, which must be refused;
12. changes a secret and runs the playbook again: the website must restart with the new one, and the daily price fetch, started while the website is off, must wait for it and be accepted;
13. makes a backup of Dividend Tracker's database and restores it.

## Projects on the server

Each one has its own repository, with its own code and tests:

- [carl-castillo-portfolio](https://github.com/senorezi/carl-castillo-portfolio)
- [past-discounts](https://github.com/senorezi/past-discounts)
- [dividend-tracker](https://github.com/senorezi/dividend-tracker)
- [job-tracker](https://github.com/senorezi/job-tracker)

---

Copyright © 2026 Carl Castillo. All rights reserved. The code is public to read; it isn't licensed for reuse.
