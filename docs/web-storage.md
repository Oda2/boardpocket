# Web storage: SharedPreferences vs IndexedDB (P3-10 evaluation)

## Current state

The web build (`WebDatabase`) stores each collection
(`games`, `wishlist`, `players`, `play_records`, `settings`) as one JSON
string in `SharedPreferences`, which on web is `localStorage`.
Writes are serialized, identical payloads are skipped, only the changed
collection is rewritten, corrupt JSON falls back to empty with a log,
and import is validated and atomic (P0-02/P1-11).

## Limits that matter

- `localStorage` quota is roughly **5 MB per origin** in most browsers
  (some allow more, none guarantee it). A game row with a catalog
  description/rules snapshot is a few KB; covers stored as data URIs
  are the real weight (a single picked photo can be hundreds of KB
  base64). A large collection with many local covers can hit the quota,
  and `setString` failure now surfaces as an error instead of silently
  losing data — but the user still cannot save.
- Every write rewrites the whole collection JSON. With thousands of
  play records this is still small (tens of KB), so write cost is not
  the bottleneck today; quota is.
- `localStorage` is synchronous and string-only; IndexedDB is async,
  structured, and quotas are typically hundreds of MB to a share of
  free disk.

## Options

1. **Stay on SharedPreferences** — zero migration risk, works today.
   Acceptable while typical collections stay well under quota; remote
   covers (URLs, not data URIs) keep the common case tiny.
2. **IndexedDB via a package** (e.g. `idb_shim` or Drift's web
   backend) — removes the quota ceiling and the whole-JSON rewrite,
   but adds a dependency, an async storage layer behind
   `DatabaseInterface`, and a one-time migration of existing
   `localStorage` data that must not lose anyone's collection.
3. **Hybrid** — keep collections in SharedPreferences, move only cover
   data URIs to IndexedDB. Smaller change, removes the main quota
   consumer, but two storage systems to keep consistent on
   backup/import/delete.

## Decision

**Stay on SharedPreferences for now (option 1), revisit when either
trigger fires:** a real user hits the quota error, or local cover data
URIs become common (e.g. camera capture on web). The migration path
when it happens is option 3 first (covers only), then option 2 if
collection JSON itself grows. Any migration must: read old keys,
write new store, verify counts, only then delete old keys — and ship
with tests using a pre-filled old-format fixture.

Until then, the mitigations already in place are the contract:
surface write failures, never silently drop data, keep remote covers
as URLs, and keep backup export/import as the escape hatch.
