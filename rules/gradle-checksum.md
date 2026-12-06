---
id: gradle-checksum
level: SECURITY
languages: [repository]
paths: ["**/gradle/wrapper/gradle-wrapper.properties"]
check: [repository:gradle-checksum]
---

# Gradle checksum

Each `gradle-wrapper.properties` has a `distributionSha256Sum`. The value is
the official checksum of the distribution in `distributionUrl`.

## Reason

Without the checksum, the wrapper runs any file that the server sends. A
changed distribution runs code on each computer and in the CI.

## Fix

Run `mise run hardening:fix`. It gets the official checksum from
`<distributionUrl>.sha256` and writes it.

## Exceptions

None. To turn the check off, write `gradle-checksum` in `HARDENING_SKIP`, in
the `[env]` of `mise.toml`, with a reason on the line above.

## When in doubt

Ask the user before you change the version of Gradle.
