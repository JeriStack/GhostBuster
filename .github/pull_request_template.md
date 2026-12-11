## Summary

<!-- Briefly describe what this PR changes and why. -->

## Type of Change

- [ ] Bug fix (`fix`)
- [ ] New feature (`feat`)
- [ ] Refactor / cleanup (`refactor` / `chore`)
- [ ] Documentation (`docs`)
- [ ] Tests / CI (`test` / `ci`)

## Verification

- [ ] `dart format --output=none --set-exit-if-changed lib test` (from `frontend-client/`)
- [ ] `flutter analyze` (from `frontend-client/`)
- [ ] `flutter test` (from `frontend-client/`)
- [ ] `flutter build apk --debug` (if Android/native/dependencies changed)
- [ ] `python -m unittest discover -s tests -v` (if `backend-tools/` changed)

## Privacy, Assets & Safety

- [ ] No secrets, `.env` files, raw voice samples, model weights, or build logs committed
- [ ] Any new media/font assets are licensed or explicitly authorized and documented
- [ ] Relevant documentation under `docs/` or `README.md` updated
