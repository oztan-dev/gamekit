# Contributing

Start with a synthetic scenario that fails before your fix. Use Godot 4.8 and Python 3.10+.
Run `python3 tests/verify.py` from the project root. The restart harness terminates only its own child processes. Keep generated .gd.uid files alongside scripts. Keep personal data, third-party assets and game checkouts outside this repository.

Describe the first failing step, expected state and corrected behavior in the pull request.
Keep the runner independent of editor UI and network services. Document changes to report format or CLI exit status. For a release, update plugin.cfg and CHANGELOG.md, verify a clean checkout and push the matching vX.Y.Z tag from the reviewed commit.

Alternatively, a main branch commit with the entire message `Release GameKit vX.Y.Z` creates the matching tag and release after tests pass. Choose one release method per version.
