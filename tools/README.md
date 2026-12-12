# Repeatable app builds

Create the persistent release key with `python3 tools/android-signing.py --directory PRIVATE_DIRECTORY --keytool KEYTOOL`. Keep that directory outside the repository and back it up securely. Only public certificate metadata is printed.

Build locally with `python3 tools/build-android.py --app . --signing PRIVATE_DIRECTORY --flutter FLUTTER`. Credentials pass directly into the child process environment; the script prints the APK checksum without uploading it. Never use a debug key for a release.

Release publication creates and verifies a lightweight tag before creating the draft. GitHub does not create draft tags automatically. Existing tags must match the tested commit and are never moved; API failures stop publication.
