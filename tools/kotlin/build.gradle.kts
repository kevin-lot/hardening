// The Hardening rule set for ktlint: a jar that `ktlint --ruleset` loads.
plugins { id("org.jetbrains.kotlin.jvm") version "2.4.20" }

repositories { mavenCentral() }

// The ktlint of mise.toml: its rule API can change between versions.
val ktlint = "1.8.0"

dependencies {
    // The ktlint CLI gives these classes when it loads the jar.
    compileOnly("com.pinterest.ktlint:ktlint-cli-ruleset-core:$ktlint")
    compileOnly("com.pinterest.ktlint:ktlint-rule-engine-core:$ktlint")
    // The standard rules that some Hardening rules wrap (indent, chain-wrapping…).
    compileOnly("com.pinterest.ktlint:ktlint-ruleset-standard:$ktlint")
    testImplementation("com.pinterest.ktlint:ktlint-cli-ruleset-core:$ktlint")
    testImplementation("com.pinterest.ktlint:ktlint-rule-engine:$ktlint")
    // All the rules together, as `ktlint --format` runs them.
    testImplementation("com.pinterest.ktlint:ktlint-ruleset-standard:$ktlint")
    testImplementation("com.pinterest.ktlint:ktlint-test:$ktlint")
    testImplementation("org.junit.jupiter:junit-jupiter:5.11.4")
    testRuntimeOnly("org.junit.platform:junit-platform-launcher")
    // ktlint logs with slf4j and lets its host choose the binding.
    testRuntimeOnly("org.slf4j:slf4j-simple:2.0.16")
}

// Each resolved dependency is pinned: `./gradlew dependencies --write-locks` after a version change.
dependencyLocking { lockAllConfigurations() }

kotlin { jvmToolchain(25) }

// One name for all versions: `ktlint --ruleset=tools/kotlin/build/libs/hardening-ktlint.jar`.
tasks.jar { archiveFileName = "hardening-ktlint.jar" }

// The tests read the .editorconfig of Hardening: a change of it runs them again.
tasks.test {
    inputs.file("../../.editorconfig")
    useJUnitPlatform()
}
