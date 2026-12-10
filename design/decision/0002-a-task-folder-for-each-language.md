# 0002. A task folder for each language
- Date: 2026-12-10
- Status: accepted

## Context

Before this decision:

- All the tasks of Hardening were in one folder, `tasks/`. Each project
  included this folder.
- `hardening:check` and `hardening:fix` declared `java` and `ktlint` in
  their `#MISE tools=` header. mise installs all the tools of a task before
  the task runs, also the tools that the task does not use.
- `mise lock` locks the tools of each task in an included folder, also of a
  task that never runs. Thus the lock of a Rust project had a JDK. In a gh aw
  workflow, the firewall had to let mise read the list of the Java versions.
- `languages()` found the languages from the files. A Flutter app has Kotlin
  and Gradle files in `android/`, so Hardening checked them with Java and
  Gradle. The `flutter` tool does not update these files, and a project
  does not want to change them by hand.

## Decision

### The folders

| Folder | Tasks | Tools |
|---|---|---|
| `tasks/` | `hardening:check`, `hardening:fix`, `hardening:update`, `hardening:uninstall`, `hardening:audit` | shellcheck, shfmt, yq, zizmor |
| `tasks-dart/` | `hardening:dart:check`, `hardening:dart:fix` | the Dart or Flutter of the project |
| `tasks-kotlin/` | `hardening:kotlin:check`, `hardening:kotlin:fix` | java, ktlint |
| `tasks-rust/` | `hardening:rust:check` | yq, the Rust of the project |

### The languages of a project

- A project includes `tools/hardening/tasks` and the folder of each language
  that Hardening must check, in `[task_config] includes` of its `mise.toml`.
- `languages()` reads these includes. It does not look at the files.
- `hardening:check` checks the managed files and the repository, then runs
  the check task of each included language. `hardening:fix` does the same with
  the fix tasks. Each task of a language also runs alone.
- `hardening:update` writes the managed files of the included languages only.

## Other options

- One task for each language in `tasks/`: `mise lock` locks the tools of all
  the tasks of an included folder, so Java stays in the lock of each project.
  We tested it with mise 2026.12.6.
- `HARDENING_LANGUAGES` in the `[env]` of `mise.toml`: the tools of the
  Kotlin tasks stay in the lock of each project.
- The project gives Java, not Hardening: the version of Java then depends on
  each project, and a project without Java cannot run the Kotlin check.

## Consequences

- A project without Kotlin has no Java in its lock, and its gh aw workflow
  needs no Java host and no Gradle folder.
- `HARDENING_LANGUAGES` does not exist anymore. A project that set it changes
  its includes.
- A new language is a new folder `tasks-<language>/`, with the tools of its
  tasks in their headers. No tool of a language goes in the header of a task
  of `tasks/`: a test of `mise run test-tasks` checks it for Java and ktlint.
