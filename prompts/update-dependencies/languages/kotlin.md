# Kotlin

Read a URL only with `curl --fail --location --show-error --silent <URL>`: these options, in this
order. After each change of a version, if the project has `gradle.lockfile` files, run
`./gradlew lockDependencies --write-locks`, then the check, and commit the lock files with it.

1. Gradle. Read `https://services.gradle.org/versions/current`. If its `version` is newer than the
   one in `gradle/wrapper/gradle-wrapper.properties`, read the checksum at its `checksumUrl`. Then
   run two times `./gradlew wrapper --gradle-distribution-sha256-sum=<checksum>
   --gradle-version=<version>`: the second run updates the wrapper jar. The message is
   `build(deps): gradle <version>`.
2. The Gradle plugins and the libraries of the build files. The latest version is the newest of the
   `<versions>` of `maven-metadata.xml` without a pre-release suffix (`-RC`, `-Beta`, `-M1`,
   `-alpha`): its `<release>` can be a pre-release. The file is in:
   - a Gradle plugin: `https://plugins.gradle.org/m2/<group as a path>/<artifact>/`;
   - a library: `https://repo.maven.apache.org/maven2/<group as a path>/<artifact>/`.

   Do them one at a time, the minor and patch versions first, then the major ones. Change the
   version, then run the check until it passes. The message is `build(deps): <artifact> <version>`,
   and a body that tells what changed in the code.
3. An IntelliJ plugin: its `platformVersion` in `gradle.properties`. Read the `version` of
   `"https://data.services.jetbrains.com/products/releases?code=IIU&latest=true&type=release"`. If
   it is newer, change `platformVersion`, then run the check until it passes. Do not change
   `sinceBuild`. The message is `build(deps): intellij idea <version>`.
