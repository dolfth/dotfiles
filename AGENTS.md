# AGENTS

- Give the user the facts for README changes. The user writes the README.
- Use this order in the README: first the manual, then the reference tables, then the problems.
- The manual covers bootstrap, ssh, daily use, the fleet, and services. The reference tables cover the config layout, files, the sandbox, and tasks.
- Put each new fact in the section about its subject.
- Keep comments and commit messages short. Say what you changed and why you changed it. Do not write what you did while you worked.
- Use ASD-STE100 English in comments, commit messages, and status reports.
- Make every sentence in a status report give one fact. Use short sentences and plain words. Do not put a clause inside another clause. Do not use a dash to connect two parts of a sentence. Use a table only when the reader compares real options.
- Look at the mise release notes sometimes. When this repo needs a new mise feature, set that mise version as the minimum in mise.toml. Write the newest mise version that you checked in this file. Last check: mise 2026.12.10.
- mise.toml is the global config file. Every host must run the minimum version or a newer version. An older mise refuses every command on that host. Upgrade mise on every host first, then commit the new minimum version. CI installs the minimum version, so the new minimum also changes what CI tests.
- The user uses fish as shell. When giving shell commands for the user to type, use the fish version. Do not give the bash version. 
