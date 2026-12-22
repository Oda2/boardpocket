# Release checklist

Run through this before tagging. The tag has **no `v` prefix**
(`0.3.1`, not `v0.3.1`) and must match `version:` in `pubspec.yaml`
exactly — the release workflow's verify job enforces it.

## Before the tag

- [ ] `main` is green: CI `test` + `build` and **Coveralls** confirmed
      (never declare green from Actions alone).
- [ ] Bump `version:` in `pubspec.yaml` (`x.y.z+build`, build always
      increases) in its own PR.
- [ ] `CHANGELOG.md` has the new version section. For Play notes per
      locale, add `### pt-BR` / `### en-US` / `### es-ES` subsections;
      without them en/es get a generic localized line
      (`tool/play_release_notes.py`, notes capped at 500 chars).
- [ ] Screenshots in the README table are current (collection,
      game detail, randomizer, wishlist, ranking, finger picker).
- [ ] Manual smoke test (below) on a real device and in Chrome.
- [ ] Workflow files (`.github/workflows/*`) are the intended ones —
      they are pasted manually, so diff them against the prepared
      copies before releasing.

## Tag and publish

- [ ] Create the tag/release on GitHub (`releases/new`, tag = version,
      no `v`). Creating tags is a manual step.
- [ ] Watch every release job: verify (tag × pubspec, format, analyze,
      tests + coverage gate 90), Android artifacts (APK/AAB), web
      bundle, GitHub Pages deploy, GitHub Release, Google Play
      (production, `publish_to_play` when dispatching manually).
- [ ] Confirm each destination: Pages shows the new version, the
      GitHub Release has APK/AAB attached, Play Console shows the
      release rolling out.
- [ ] If only the Play job failed, fix and re-dispatch
      Actions → Release → Run workflow with the same tag and
      `publish_to_play` — no new tag needed.

## Manual smoke test (minimum)

- [ ] Create/edit/delete a game and a play; close and reopen the app.
- [ ] Export a backup, wipe data, import it back; import invalid JSON
      and cancel — nothing changes.
- [ ] Add a game from the offline catalog (3653 games), including with
      network failure simulated; covers load large or fall back.
- [ ] Barcode scanner with a real camera; manual EAN entry on miss.
- [ ] Wishlist: current/target price, history, sorting, store links.
- [ ] Session timer: start, pause, finish, count / don't count;
      duration shows in play history.
- [ ] Share collection card on Android and Chrome (covers in the PNG).
- [ ] Finger picker highlights one winner; name draw and dice work.
- [ ] Light/dark theme and pt/en/es on a small screen (320 dp).
