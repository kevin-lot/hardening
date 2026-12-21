# Dart

A pub workspace has one `pubspec.lock`, at the root: run the `flutter pub` commands there.

1. Run `flutter pub upgrade`. If `pubspec.lock` changes, run `dart run build_runner build
   --delete-conflicting-outputs --workspace` when a package uses `build_runner`, then the check. The
   message is `build(deps): update the dependencies to their compatible versions`.
2. Run `flutter pub outdated`. A direct dependency whose "Latest" is above its "Resolvable" is a
   major update. Do them one at a time, the packages of one family together, for example `drift` and
   `drift_dev`:
   - change the constraint in each `pubspec.yaml` that uses the package, then run `flutter pub get`;
   - read the changes of the package in its source, under `~/.pub-cache/hosted`;
   - run `build_runner` again when the package generates code, then the check until it passes;
   - commit with the message `build(deps): <package> <version>`, and a body that tells what changed
     in the code.
