# carl-castillo-infra

The code that will build the server behind [carlcastillo.dev](https://carlcastillo.dev) and its projects, using Ansible.

**It doesn't manage the server yet.** So far it has one small playbook, which is tested on GitHub's temporary machines.

## Folders

| Folder | What |
|---|---|
| `ansible/` | `site.yml` says what the server should have. `inventories/` says which machine to set up. |
| `.github/workflows/` | The checks that run on every push |

## How it's tested

On every push, GitHub Actions starts an empty Ubuntu machine and:

1. checks the playbook with `ansible-lint`;
2. runs the playbook;
3. runs it again. The second run must change nothing, which shows that it's safe to repeat.

## Projects on the server

Each one has its own repository, with its own code and tests:

- [carl-castillo-portfolio](https://github.com/senorezi/carl-castillo-portfolio)
- [past-discounts](https://github.com/senorezi/past-discounts)
- [dividend-tracker](https://github.com/senorezi/dividend-tracker)
- [job-tracker](https://github.com/senorezi/job-tracker)

---

Copyright © 2026 Carl Castillo. All rights reserved. The code is public to read; it isn't licensed for reuse.
