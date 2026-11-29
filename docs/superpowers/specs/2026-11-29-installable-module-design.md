# boxlang-ssg: installable module and polish — design

Date: 2026-11-29
Status: awaiting approval (reviewed once by a builder-check pass; URL scheme decided by owner)

## Intent

boxlang-ssg should work the way Hugo and Jekyll do: install the tool once, then run it against any folder that holds a site. Today the engine (`ssg.bx`) and a demo site share one folder, so using it on a second site means copying files, and the build no longer runs on the current BoxLang release.

The owner's words: "It should work similar to Hugo/jekyll etc." Decisions the owner made: package it as a BoxLang module on ForgeBox, and keep the name `boxlang-ssg`.

## Goals

1. Install once with `install-bx-module boxlang-ssg`, run from any site folder.
2. A site folder contains only content, templates, data, assets and `ssg-config.json`. No engine files.
3. `init` creates a working starter site in an empty folder.
4. Every defect listed under "Defects to fix" is fixed and covered by a test.
5. A failed build always exits non-zero and names the file that failed.
6. Tests run locally with one command and on GitHub Actions.

## Non-goals

- Hugo/Jekyll template compatibility (Liquid, Go templates). Templates stay `.md` and `.bxm`.
- Themes, plugins, i18n, image processing, taxonomies beyond tags.
- Incremental builds. Every build is a full build.
- Supporting BoxLang older than the version the tests run on (1.19 at time of writing).

## Anti-goals

- Changing the site-authoring contract without need. Existing front matter keys, `prc`, `collections`, `_includes/`, `_data/`, `applicationHelper.bxm` and `ssg-config.json` keep working as documented in the current README, apart from the fixes listed below.
- Installing or changing global modules as a side effect of a build.

## Constraints (verified on BoxLang 1.19.0)

- `boxlang module:<moduleName> <args>` runs `main( args )` in the module's `ModuleConfig.bx`. Verified with a throwaway local module; `args` arrive as an array.
- `include` with an absolute filesystem path fails ("template path could not be found"). This is why the current build is broken.
- Inside a module class, `include "/_includes/x.bxm"` resolves against the working directory, and `bx:application name="..." mappings={ "/x": absPath }` followed by `include "/x/..."` also resolves. Both verified.
- `boxRuntime.getConfiguration().registerMapping()` called from `main()` does **not** affect includes. Do not use it.
- A module that fails to compile can exit 0 with no output under `module:` execution. Tests must assert on output, not only on exit code.
- `error()` and `print.greyline()` do not exist in BoxLang (CommandBox leftovers).
- `boxlang-miniserver` is a separate binary that ships with BoxLang installs; it may be absent.

## Approaches considered

1. **BoxLang module on ForgeBox (chosen by owner).** Native install and `module:` execution, dependencies declared in `box.json`. Cost: templates live outside the engine folder, so includes must go through a mapping.
2. **Standalone script plus shell wrapper.** Least restructuring and shortest command, but needs a home-made installer/updater and keeps `setup.bx`.
3. **CommandBox command.** Clean `box ssg build`, but reintroduces the CommandBox dependency this project left behind.

## Design

### Repository layout

```
ModuleConfig.bx        entry point: main( args ) -> Cli
box.json               slug boxlang-ssg, boxlang.moduleName "ssg", dependencies
models/
  Cli.bx               argument parsing, command dispatch, exit codes
  Config.bx            defaults + ssg-config.json merge + validation
  Discovery.bx         finds renderable documents, applies ignores
  FrontMatter.bx       splits front matter from body, parses YAML
  Site.bx              builds prc for each document, collections, permalinks
  Paginator.bx         expands paginated templates into pages
  Renderer.bx          view/layout rendering, the only place that includes site templates
  Builder.bx           orchestrates a build, writes files, copies passthru
  Server.bx            serve + watch
starter/               the site `init` copies (today's demo, refreshed)
tests/
  specs/               TestBox specs
  fixtures/            small sites, one per behaviour
docs/
README.md  LICENSE  .github/workflows/tests.yml
```

Removed from the repo root: `ssg.bx`, `setup.bx`, `requirements.txt`, and the demo site files (moved under `starter/`).

Run command (builder's call, flagged for the owner): the ForgeBox slug and repo stay `boxlang-ssg`; `boxlang.moduleName` is `ssg`, so the command is `boxlang module:ssg build`. Installed modules on this machine show hyphens are dropped from module names (`bx-jsoup` → `bxjsoup`), so the slug cannot be the run name verbatim.

### How site templates are included

`Renderer` is the single place that includes site files. The site root is the working directory unless `--source <dir>` is given. The renderer declares an application mapping `/__ssg_site` → site root and includes `/__ssg_site/<relative path>`. Partials inside site templates keep using relative includes (`<bx:include template="sidebar.bxm">`), which already work.

Templates see the same names as today: `prc`, `collections`, `renderedHtml` (in layouts), and any function defined in `applicationHelper.bxm`. The builder must confirm helper functions and `collections` are visible from an include executed inside `Renderer` and choose the mechanism (for example, including the helper in the renderer instance) — this is the first thing to prove, before the rest of the split.

### Commands

| Command | Behaviour |
|---|---|
| `init [dir]` | Copies `starter/` into `dir` (default `.`). Refuses if the target has an `ssg-config.json`. |
| `build` | Full build into `outputDir`. |
| `serve` | Build, serve `outputDir` with `boxlang-miniserver`, poll the source for changes and rebuild. If the miniserver binary is missing, say so and exit non-zero. |
| `list` | Print discovered documents, relative to the site root. |
| `clean` | Delete `outputDir`. |
| `help`, no args | Usage; `help` exits 0, no args exits 1. |

Flags: `--source <dir>`, `--verbose`, `--drafts` (include `published: false` and future-dated items), `--port <n>` for serve.

Exit codes: 0 success, 1 usage error, 2 build failure.

### Configuration

`ssg-config.json` is merged over defaults, so any key may be omitted:

```json
{ "outputDir": "_site", "passthru": [], "ignore": [], "minify": false, "tidyHtml": false }
```

Invalid JSON or a wrong type for a known key is a build failure with a message naming the key. `outputDir` must resolve inside the site root and must not be the site root itself, because it is deleted on every build.

`bx-jsoup` is only needed when `tidyHtml` is true. It stays a declared dependency (simplest), not a lazy one.

### Defects to fix

Each item gets a fixture and a spec.

1. **Includes** — absolute-path includes replaced by the mapping above.
2. **Error handling** — no swallowed exceptions. A page that fails to render is not written; the build reports `file: message` for every failure, then exits 2. Remove `error()`, `print.greyline()`, `dump(prc)`, `abort`.
3. **Pagination first page** — `permalink: /jokes/page/{{page}}/index.html` currently writes page 1 to `/jokes/page/index.html/index.html`. Rule: with a `{{page}}`/`{{pageNumber}}` placeholder every page, including page 1, substitutes its number. Without a placeholder and `size > 1`, page 1 is the bare permalink and later pages are `<permalink>page/<n>/`. `paginationInfo.href.*` must point at files that exist. The duplicated first-page logic collapses into one function.
4. **Pagination collections** — paginated pages respect `excludeFromCollections` for type collections as well as `all`; type keys are lower-cased consistently.
5. **Discovery** — match by file extension (`.md`, `.bxm`), not substring. Always skip `_includes/`, `_data/`, the output dir, any dot-directory at any depth, `boxlang_modules/`, `node_modules/`, plus configured `ignore`. Only the root `README.md` is skipped by default.
6. **Front matter** — missing closing marker is a build failure naming the file. Empty `tags` must not throw. In `.md` files, YAML between `---` markers that fails to parse is a build failure naming the file. In `.bxm` files a leading `<!--- --->` block is front matter only if it parses to a struct; if it parses to a scalar or fails to parse, it is an ordinary comment, stays in the body, and the build prints a one-line warning naming the file (design author's call: a prose comment must never fail a build).
7. **Dates** — `date` is the sort key. If absent, fall back to `publishDate`, then file modified time. Posts sort newest first without throwing when dates are missing. Future-dating applies to `type: post` only (design author's call): a post whose resolved date is after the build time is treated exactly like `published: false` — not written and not in any collection — unless `--drafts`. Other document types are never skipped by date.
8. **Tag URLs** — the value substituted into a permalink for a tag is the slugified tag, and the starter links to the same URL the file is written to, with or without a router.
9. **Page metadata** — the starter layout uses `prc.title` and `prc.description` when present, falling back to site values.
10. **Config** — merge and validation as above.
11. **Dependencies** — declared in `box.json` with ranges, not an exact pin on `bx-markdown`. `setup.bx` and `requirements.txt` removed. The builder must confirm `install-bx-module` installs declared dependencies; if it does not, `build` checks for the required functions at startup and prints the exact install command.
12. **Data lookup for pagination** — `pagination.data` strings resolve against `collections` (and only there) with a clear failure when the path does not exist, instead of `structGet` silently creating it.
13. **Post permalinks** — `getOutfile()` ignores an explicit `permalink` on `type: post`, so the link and the written file disagree. An explicit permalink wins for every type.
14. **Tag collections** — `collections.tags` and `collections.byTag` are built from every document that has `tags` and is not excluded from collections, in one place, instead of from posts plus whatever pagination happens to append.

15. **URLs** — see "URL scheme" below.

The list is not exhaustive. A defect found during the work that makes documented behaviour not work is fixed with a test and noted in the changelog. A change to behaviour that works as documented today is reported to the owner, not made.


### URL scheme (owner's decision: match Hugo/Jekyll)

Folder-style URLs are the default, so a built site works on any static host with no router or rewrite rules.

- A document with no explicit `permalink` is written to `<dir>/<name>/index.html` and its `prc.permalink` is `/<dir>/<name>/`. For posts `<name>` is `slug` when set, otherwise the file name.
- `index.md` / `index.bxm` in a folder is written to `<dir>/index.html` with permalink `/<dir>/`.
- `404.md` at the site root is the exception: written to `/404.html`, which is what static hosts look for.
- A non-HTML `fileExt` (for example `xml`) keeps the flat form `<dir>/<name>.<ext>`.
- An explicit `permalink` always wins: ending in `/` writes `index.html` under it; otherwise it is the file path as written.
- Every `permalink` and every `paginationInfo.href` value is a URL that resolves to a written file on a plain static server. An integration spec checks this for the starter by resolving every internal `href` in the output against the files on disk.
- `router.bxs` is removed. `serve` runs the miniserver against `outputDir` directly.

This changes output paths for existing sites (`posts/x.html` becomes `posts/x/index.html`). It is the one deliberate break of the anti-goal above and goes at the top of the changelog.

### Starter site

Today's demo, moved to `starter/` and tidied: `tags.bxm` uses `permalink: /tag/{{tag}}/` and `jokes.bxm` uses `permalink: /jokes/` with `size: 5` (pages at `/jokes/`, `/jokes/page/2/`, …), page titles wired up, working pagination and tag links, the date line in `post.bxm` restored, "commandbox-ssg" references removed, the Marvel post replaced by two short sample posts so sorting and tags are exercised. Bootstrap/jQuery CDN versions: builder's call whether to update or drop to plain CSS; keep it dependency-light.

### Tests and CI

TestBox specs run with the BoxLang runner. Unit specs for `Config`, `FrontMatter`, `Discovery`, `Paginator`, and permalink/outfile calculation. Integration specs build each fixture into a temp dir and assert on the files produced and key content. One spec builds `starter/` end to end, so `init` output is always known to build.

GitHub Actions: install BoxLang, install the module and its dependencies, run the specs on push and pull request.

### Docs and housekeeping

README rewritten around install → `init` → `build` → `serve`, with every config key and flag documented. Add `LICENSE` (MIT, as the README already claims). Add a `CHANGELOG.md` starting at the first module release. `.gitignore` gains `boxlang_modules/`.

## Order of work

1. Prove rendering from a module (mapping, helper functions, `collections` visibility) with the existing demo. Stop and report if it cannot be made to work.
2. Module skeleton, `Cli`, move demo to `starter/`, `build` working end to end with the old logic split into classes.
3. Test harness and fixtures; then the defect list, test-first, one item at a time.
4. `init`, `list`, `clean`, flags.
5. `serve` with watch.
6. README, LICENSE, changelog, CI.
7. Publishing to ForgeBox is the owner's step and is not part of this work; the repo ends ready to publish.

## Left to the builder

- Class boundaries may shift if the split above proves awkward; keep `Renderer` as the only place that includes site templates.
- The helper-function visibility mechanism (step 1).
- Watch implementation (polling interval, debounce).
- Exact wording of CLI output.
- Starter CSS approach.

## Open risks

- Helper functions defined in `applicationHelper.bxm` may not be visible to templates included from a different class instance; step 1 exists to settle this.
- `boxlang.moduleName` of `ssg` could collide with another module of that name on ForgeBox; check before first publish.
