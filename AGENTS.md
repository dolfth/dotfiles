# AGENTS

- For README changes, use this order: manual, reference tables, problems. Edit the README when I ask. Otherwise, give me the facts and I write it.
- The manual covers bootstrap, ssh, daily use, the fleet, and services. The tables cover config layout, files, sandbox, and tasks. Put each fact in its subject section.
- Keep comments and commit messages short. Comments explain non-obvious how, not what or history. Git owns history. Commit messages say what changed and why. Do not write a work log.
- The human signs commits and tags with the Secure Enclave handle in `~/.ssh/id_ecdsa_sk`. Do not sign for the human. macOS may ask for Touch ID. `git push` publishes them; it does not sign them.
- Use ASD-STE100 English in comments, commit messages, and status reports. Give one fact per status sentence. Use short sentences and plain words. Avoid nested clauses. Do not use a dash to join clauses. Use tables for short reference records or real comparisons. Use prose or bullets for paragraphs.
- Check mise release notes when a repo needs a new feature. Set the newest checked version as min_version in mise.toml. Record the check here. Upgrade every host before committing the minimum. Older mise refuses all commands. CI installs and tests the minimum. Last check: mise 2026.12.15.
- Use fish for shell commands you give me. Do not give the bash version.

This project uses mise for its tools, environment variables and tasks. Run `mise status` before adding a version manager, an `.envrc`, or a Makefile target.
