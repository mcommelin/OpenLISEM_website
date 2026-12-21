# OpenLISEM website — TODO

Pending tasks and ideas collected during the redesign work.
Last updated: 2026-12-21.

## Quick fixes

- [ ] **Duplicate permalinks in `_docs/examples/`**: 8 files (vectors.md, tables.md,
  web.md, rigidbody.md, photogrammetry.md, slopestability.md, hyperspectral.md,
  linearalgebra.md) all declare `permalink: /lisem/webdata/`, so only one of them
  is reachable on the live site. Give each example page its own permalink and
  update the `_data/docs.yml` navigation accordingly. (The search index already
  deduplicates by URL, so search results are not affected.)

## Commit pending work (branch `redesign`)

- [x] Committed: full-text Lunr search (`assets/search.json`,
  `assets/js/main.js`, new `assets/js/lunr.min.js`), search dropdown styling
  (`_sass/_typeahead.scss`, `assets/css/main.scss`), cache-busting of JS/CSS
  (`_includes/head.html`, `_includes/js_files.html`), ReadTheDocs search form
  (`_pages/docs.md`), navbar search box (`_includes/topnav.html`).

## Planned design work

- [ ] New bottom bar with the GitHub button (use `git_address` from `_config.yml`);
  optionally a YouTube link (`youtube_address` is currently commented out in
  `_config.yml`).
- [ ] Continue the main page redesign.

## Documentation architecture — later stage (skip for now)

- [ ] Apply the following OpenLISEM website and docs architecture in a later stage.

Note for Vibe Code: OpenLISEM website + docs architecture

Context: OpenLISEM website is being redesigned. Dev version:
https://mcommelin.github.io/OpenLISEM_website/. Final hosting: lisemmodel.com.
Documentation is on Read the Docs (MkDocs-based), currently embedded in an iframe
on the old site; this will be dropped.

Target architecture:

- Main site at https://lisemmodel.com/ (redesigned site, currently on GitHub Pages dev).
- Docs served directly (no iframe) at https://docs.lisemmodel.com/ via the Read the
  Docs custom domain feature: RTD project → Settings → Domains → add
  `docs.lisemmodel.com`, mark as Canonical.
- Add the DNS records RTD shows (CNAME + validation record) for the docs subdomain
  of lisemmodel.com.
- RTD auto-provisions SSL via Cloudflare; old `openlisem.readthedocs.io` URLs will
  redirect to the custom domain.

Note: RTD cannot serve at a subpath (`lisemmodel.com/docs/`); subdomain is the only
supported option (short of self-hosting the build output).

Navigation (two-way, seamless):

- Main site: add a "Documentation" tab in the nav linking to
  https://docs.lisemmodel.com/.
- Docs: make the top-left logo/header link back to https://lisemmodel.com/. If
  Material for MkDocs: set `theme.logo`, add `custom_dir: overrides`, and override
  `overrides/partials/logo.html` wrapping the logo image in
  `<a href="https://lisemmodel.com/">`.
- For other themes: override the equivalent logo/site-name template block.
- Use absolute URLs so links work across all docs versions.
- Brand the docs theme (colors, logo) to match the redesigned site.

Do not: keep the iframe embed; RTD content was not designed for it (breaks URL
state, search, versioning).

## Search — optional improvements

- [ ] **Split search between OpenLISEM and the LISEM parts (later stage)**:
  separate the search functionality so OpenLISEM content and the different
  LISEM parts of the website (e.g. the LISEM / LISEM Hazard docs under `/lisem/`)
  each search their own area — e.g. per-section search boxes or scoped indexes
  instead of one shared index.
- [ ] Lazy-load `search.json` on first focus/click in the search box (currently
  ~100 KB is loaded on every page).
- [ ] `assets/js/typeahead.bundle.min.js` still bundles Bloodhound, which
  `main.js` no longer uses — could be slimmed down.

## Site config

- [ ] Consider uncommenting `url: "https://lisemmodel.com"` in `_config.yml` so
  JSON-LD / canonical / sitemap URLs become absolute (they are relative while
  `url` is empty).
- [ ] `.github/workflows/` exists on `main` but not on `redesign` — check the CI
  workflow before merging `redesign` back into `main`.

## Done (for reference)

- [x] Logo filename case mismatch fixed — `_config.yml` `logo:` now points to the
  lowercase `openLisem.png`, matching the file on disk and the other references
- [x] Favicon and logo rebrand to the openLISEM icon (commit `cfe54db`)
- [x] Full-text search over all collections with Lunr.js (title-boosted, prefix matching)
- [x] ReadTheDocs search link-out form on the `/docs/` page
- [x] Search dropdown styling (previously unstyled/transparent) + automatic
  cache-busting of JS/CSS via build-timestamped URLs
