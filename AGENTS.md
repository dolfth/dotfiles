# AGENTS

- For README changes, give me the facts. I write the README. Use this order: manual, reference tables, problems.
- The manual covers bootstrap, ssh, daily use, the fleet, and services. The tables cover config layout, files, sandbox, and tasks. Put each fact in its subject section.
- Keep comments and commit messages short. Comments explain non-obvious how, not what or history. Git owns history. Commit messages say what changed and why. Do not write a work log.
- Use ASD-STE100 English in comments, commit messages, and status reports. Give one fact per status sentence. Use short sentences and plain words. Avoid nested clauses. Do not use a dash to join clauses. Use a table only when the reader compares real options.
- Check mise release notes when a repo needs a new feature. Set the newest checked version as min_version in mise.toml. Record the check here. Upgrade every host before committing the minimum. Older mise refuses all commands. CI installs and tests the minimum. Last check: mise 2026.12.15.
- Use fish for shell commands you give me. Do not give the bash version.

This project uses mise for its tools, environment variables and tasks. Run `mise status` before adding a version manager, an `.envrc`, or a Makefile target.
