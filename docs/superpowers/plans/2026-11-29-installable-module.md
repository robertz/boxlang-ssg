# boxlang-ssg Installable Module Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn boxlang-ssg from a single script living inside a demo site into an installable BoxLang module that builds any site folder, with every known defect fixed under test.

**Architecture:** `ModuleConfig.bx` exposes `main( args )` and hands off to `models/Cli.bx`. The 740-line `ssg.bx` is split into small classes under `models/`, each unit-tested; `Renderer` is the only class that includes site templates, through an application mapping to the site root. The demo site moves to `starter/` and is what `init` copies.

**Tech Stack:** BoxLang 1.19+, modules `bx-yaml`, `bx-markdown`, `bx-jsoup`, TestBox (BoxLang CLI runner `./testbox/run`), `boxlang-miniserver` for `serve`, GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-11-29-installable-module-design.md` — read it before starting any task.

## Global Constraints

- BoxLang floor is 1.19.0 (`box.json` → `boxlang.minimumVersion`).
- ForgeBox slug and repo name stay `boxlang-ssg`; `boxlang.moduleName` is `ssg`; the command is `boxlang module:ssg <command>`.
- Never `include` an absolute filesystem path. Never call `boxRuntime.getConfiguration().registerMapping()`. Site templates are included only from `models/Renderer.bx`.
- `error()`, `print.greyline()`, `dump()` and `abort` must not appear anywhere under `models/`.
- Exit codes: 0 success, 1 usage error, 2 build failure.
- A build never installs or changes modules.
- Site-authoring contract is unchanged except where the spec says so: front matter keys, `prc`, `collections`, `renderedHtml`, `_includes/`, `_data/`, `applicationHelper.bxm`, `ssg-config.json`.
- Errors are reported as structs `{ file: <path relative to site root>, message: <string> }`. Thrown exception types are `ssg.ConfigError`, `ssg.FrontMatterError`, `ssg.PaginationError`, `ssg.RenderError`.
- All paths passed between classes are relative to the site root with forward slashes, unless a signature says "absolute".
- BoxLang style (owner's rules): never name a variable after a scope (`url`, `form`, `request`, `server`, `arguments`, `variables`, `local`, `this`); inside a closure do not use the `arguments.` prefix; no code comments unless the reason is non-obvious; tabs for indentation.
- Tests assert on output and produced files, not only on exit codes (a module that fails to compile can exit 0 silently).
- Run all specs from the repo root: `./testbox/run --directory=tests.specs`.

## Review Focus

Inputs the spec implies but does not spell out, each pinned by a test in the task named:

1. **Files with Windows line endings or a UTF-8 BOM** — front matter is still detected and parsed. (Task 3)
2. **Two documents that resolve to the same output file** — build failure naming both source files; neither silently overwrites the other. (Task 8)
3. **A site folder whose path contains a space** — build succeeds. (Task 8)
4. **A `passthru` entry that does not exist** — build failure naming the entry, not a raw copy exception. (Task 8)
5. **A site with no `_includes/`, no `_data/` and no config file** — Markdown still builds to bare HTML and the exit code is 0. (Task 8)

## File Structure

| File | Responsibility |
|---|---|
| `ModuleConfig.bx` | `main( args )` → `Cli.run()` → `cliExit( code )` |
| `box.json` | Module metadata and dependencies |
| `Application.bx` | Mappings for the test runner only |
| `models/Cli.bx` | Parse args, dispatch commands, print, return exit code |
| `models/Config.bx` | Defaults, merge, validation |
| `models/FrontMatter.bx` | Split and parse front matter |
| `models/Discovery.bx` | List renderable documents |
| `models/Permalinks.bx` | URL and output-file calculation (pure) |
| `models/Site.bx` | Build `prc` per document, dates, drafts, collections |
| `models/Paginator.bx` | Expand a paginated template into pages |
| `models/Renderer.bx` | View → layout rendering; only place that includes site files |
| `models/Builder.bx` | Orchestrate a build, write files, copy passthru |
| `models/Server.bx` | `serve` and watch loop |
| `starter/` | Site copied by `init` |
| `tests/specs/unit/*Spec.bx`, `tests/specs/integration/*Spec.bx` | Specs |
| `tests/fixtures/<name>/` | One small site per behaviour |
| `tests/smoke.sh` | Runs the real `boxlang module:ssg` against a temp site |

Removed by the end: `ssg.bx`, `setup.bx`, `requirements.txt`, `router.bxs`, and the root-level demo files.

Shared shapes used across tasks:

```
options  = { source: "", verbose: false, drafts: false, port: 8080 }
config   = { siteRoot: <absolute, no trailing slash>, outputDir: "_site", outputPath: <absolute>,
             passthru: [], ignore: [], minify: false, tidyHtml: false }
result   = { written: [ <path relative to outputDir> ], errors: [ {file,message} ], warnings: [ {file,message} ] }
```

---

### Task 1: Module skeleton, test harness, and proof that a module can render site templates

This is the spec's step 1. **If Step 4 cannot be made to pass, stop and report to the owner; do not continue to Task 2.**

**Files:**
- Create: `ModuleConfig.bx`, `box.json`, `Application.bx`, `models/Renderer.bx`, `models/Cli.bx`
- Create: `tests/specs/unit/RendererSpec.bx`, `tests/smoke.sh`
- Create: `tests/fixtures/render-basic/` (`_includes/applicationHelper.bxm` defining `function shout( s ){ return uCase( s ); }`; `_includes/layouts/main.bxm` = `<bx:output><html><body>#renderedHtml#</body></html></bx:output>`; `_includes/page.bxm` = `<bx:output><main>#prc.content#</main></bx:output>`; `hello.bxm` = `<bx:output>#shout( prc.title )# #collections.all.len()#</bx:output>`)
- Modify: `.gitignore` (add `testbox/`, `boxlang_modules/`, `tests/tmp/`)

**Interfaces:**
- Produces: `Renderer.init( required string siteRoot, required struct collections ) : Renderer` — `siteRoot` absolute. Declares the application mapping `/__ssg_site` → `siteRoot` and loads `_includes/applicationHelper.bxm` if present so its functions are callable from templates.
- Produces: `Renderer.render( required struct prc ) : string` — `prc.inFile` is site-relative. For this task it handles `.bxm` only: template → view (`_includes/<prc.view>.bxm`, if it exists) → layout (`_includes/layouts/<prc.layout>.bxm`, unless `layout` is `none` or missing). Throws `ssg.RenderError` with the site-relative file in `detail`.
- Produces: `Cli.run( required array args ) : numeric` — for this task: no args prints usage and returns 1; `help` prints usage and returns 0.

- [ ] **Step 1: Install the harness.** Run `box install testbox --saveDev` (creates `./testbox`, gitignored). Run `./testbox/run --help` and confirm it prints options.

- [ ] **Step 2: Write the failing spec** `tests/specs/unit/RendererSpec.bx` (`class extends="testbox.system.BaseSpec"`):

```
it( "renders template, view and layout with helper functions and collections visible", () => {
	var siteRoot = expandPath( "/tests/fixtures/render-basic" );
	var renderer = new models.Renderer( siteRoot, { all: [ 1, 2 ] } );
	var html = renderer.render( { inFile: "hello.bxm", title: "hi", view: "page", layout: "main", content: "" } );
	expect( html ).toInclude( "<html><body>" );
	expect( html ).toInclude( "<main>" );
	expect( html ).toInclude( "HI 2" );
} );
it( "throws ssg.RenderError naming the file when a template fails", () => {
	// fixture file broken.bxm contains: <bx:output>#noSuchFunction()#</bx:output>
	expect( () => renderer.render( { inFile: "broken.bxm", view: "", layout: "none" } ) ).toThrow( "ssg.RenderError" );
} );
```

- [ ] **Step 3: Run it.** `./testbox/run --directory=tests.specs` → FAIL (class `models.Renderer` not found). Also confirm the runner's exit code is non-zero on failure (`echo $?`); if it is 0, make `tests/smoke.sh` and CI grep the reporter output for failures instead.

- [ ] **Step 4: Implement `Renderer`, `Application.bx`, `ModuleConfig.bx`, `box.json`, `Cli`.** `Application.bx` only names the app and maps `/models` and `/tests` to the repo folders. Known-working mechanisms on 1.19 (from the spec's Constraints): `bx:application name="..." mappings={ "/__ssg_site": siteRoot }` then `include "/__ssg_site/<rel>"`. Helper functions: include `applicationHelper.bxm` inside the `Renderer` instance so they land in its `variables` scope, and render templates from a method of the same instance with `prc`, `collections` and `renderedHtml` as locals/instance variables. If the application mapping cannot be re-declared inside the TestBox runner's application, try, in order: (a) add the mapping without replacing the application name, (b) compute a path relative to `Renderer.bx` with `../` segments. Record which mechanism worked in a comment at the top of `Renderer.bx` — this is the non-obvious "why".

- [ ] **Step 5: Run specs** → PASS.

- [ ] **Step 6: Write `tests/smoke.sh`.** It creates `tests/tmp/smoke/`, symlinks `tests/tmp/smoke/boxlang_modules/ssg` → repo root, `cd`s there, runs `boxlang module:ssg help`, and fails unless stdout contains `Usage:` and the exit code is 0; then runs `boxlang module:ssg` with no args and fails unless the exit code is 1. Run it → PASS.

- [ ] **Step 7: Commit** `git commit -m "Add module skeleton, test harness and renderer proof"`.

---

### Task 2: Config

**Files:** Create `models/Config.bx`, `tests/specs/unit/ConfigSpec.bx`, fixtures `tests/fixtures/config-*/ssg-config.json`.

**Interfaces:**
- Produces: `Config.load( required string siteRoot ) : struct` — returns the `config` shape above. Missing file → all defaults. Throws `ssg.ConfigError`.

- [ ] **Step 1: Write failing specs:**

```
it( "returns defaults when no config file exists" )          // outputDir "_site", passthru [], ignore [], minify false, tidyHtml false
it( "merges a partial file over defaults" )                  // file {"minify":true} → outputDir still "_site", minify true
it( "sets siteRoot and outputPath as absolute paths" )       // outputPath == siteRoot & "/_site"
it( "throws ssg.ConfigError on invalid JSON" )               // message includes "ssg-config.json"
it( "throws ssg.ConfigError naming the key on a wrong type" )// {"passthru":"assets"} → message includes "passthru"
it( "rejects outputDir equal to the site root" )             // "." and "" and "./"
it( "rejects outputDir outside the site root" )              // "../out" and an absolute path elsewhere
```

- [ ] **Step 2: Run** → FAIL. **Step 3: Implement.** Type rules: `outputDir` string; `passthru`, `ignore` arrays of strings; `minify`, `tidyHtml` booleans. Unknown keys are kept untouched. **Step 4: Run** → PASS. **Step 5: Commit** `"Add Config with defaults, merge and validation"`.

---

### Task 3: FrontMatter

**Files:** Create `models/FrontMatter.bx`, `tests/specs/unit/FrontMatterSpec.bx`, `tests/fixtures/frontmatter/*`.

**Interfaces:**
- Produces: `FrontMatter.parse( required string absolutePath ) : struct` → `{ data: struct, body: string, warning: string }`. `body` is raw (Markdown is **not** converted here). `warning` is `""` or one line. Throws `ssg.FrontMatterError`.

- [ ] **Step 1: Write failing specs** (one fixture file each):

```
it( "md: parses YAML between --- markers and returns the rest as body" )
it( "md: no front matter returns empty data and the whole file as body" )
it( "md: a --- horizontal rule later in the body is not treated as a marker" )
it( "md: missing closing marker throws ssg.FrontMatterError" )
it( "md: unparseable YAML throws ssg.FrontMatterError" )
it( "bxm: parses a leading <!--- ---> block that yields a struct" )
it( "bxm: a leading prose comment is left in the body with a warning" )      // "<!--- Note: this page: lists things --->"
it( "bxm: a leading comment that parses to a scalar is left in the body with a warning" )
it( "bxm: missing closing ---> throws ssg.FrontMatterError" )
it( "tags: empty tags key yields an empty array" )                            // "tags:" with no items
it( "tags: a nested single-element array is flattened" )                      // existing behaviour, ssg.bx:320
it( "handles CRLF line endings" )                                             // Review Focus 1
it( "handles a UTF-8 BOM before the opening marker" )                         // Review Focus 1
```

- [ ] **Step 2: Run** → FAIL. **Step 3: Implement.** Read the file as UTF-8 text, strip a leading BOM, normalise `\r\n` to `\n`, then split. The opening marker must be the first line. **Step 4: Run** → PASS. **Step 5: Commit** `"Add FrontMatter parser"`.

---

### Task 4: Discovery

**Files:** Create `models/Discovery.bx`, `tests/specs/unit/DiscoverySpec.bx`, `tests/fixtures/discovery/` containing: `index.md`, `about.bxm`, `README.md`, `docs/README.md`, `notes.md.bak`, `posts/a.md`, `_includes/page.bxm`, `_data/x.json`, `_site/old.md`, `.git/x.md`, `sub/.hidden/y.md`, `boxlang_modules/m/changelog.md`, `node_modules/p/readme.md`, `private/z.md`.

**Interfaces:**
- Consumes: `config` from Task 2.
- Produces: `Discovery.find( required struct config ) : array` — site-relative paths, sorted ascending.

- [ ] **Step 1: Write failing specs:**

```
it( "finds .md and .bxm by extension only" )
	// with ignore [] → exactly [ "about.bxm", "docs/README.md", "index.md", "posts/a.md", "private/z.md" ]
it( "honours configured ignore entries as path prefixes" )
	// ignore [ "private" ] → "private/z.md" absent
it( "skips the configured output directory even when renamed" )
	// outputDir "public" with a public/x.md present → absent
```

- [ ] **Step 2: Run** → FAIL. **Step 3: Implement.** Always skipped: `_includes/`, `_data/`, `config.outputDir`, any path segment starting with `.`, any `boxlang_modules` or `node_modules` segment, and `README.md` at the root only (case-insensitive). **Step 4: Run** → PASS. **Step 5: Commit** `"Add Discovery"`.

---

### Task 5: Permalinks (URL scheme)

**Files:** Create `models/Permalinks.bx`, `tests/specs/unit/PermalinksSpec.bx`.

**Interfaces:**
- Produces: `Permalinks.resolve( required string inFile, required struct meta ) : struct` → `{ permalink: string, outFile: string, fileExt: string }`. `meta` keys read: `permalink`, `slug`, `fileExt`, `type`. `outFile` is relative to the output directory, no leading slash. Pure: no file access.
- Produces: `Permalinks.fromPermalink( required string permalink, string fileExt = "" ) : struct` — same return shape; used by Task 7 for generated page URLs.

- [ ] **Step 1: Write failing specs** (`inFile`, meta → permalink, outFile):

```
"about.md", {}                                   → "/about/",                "about/index.html"
"index.bxm", {}                                  → "/",                      "index.html"
"docs/index.md", {}                              → "/docs/",                 "docs/index.html"
"posts/my-file.md", { type:"post" }              → "/posts/my-file/",        "posts/my-file/index.html"
"posts/my-file.md", { type:"post", slug:"nice" } → "/posts/nice/",           "posts/nice/index.html"
"404.md", {}                                     → "/404.html",              "404.html"
"feed.bxm", { fileExt:"xml" }                    → "/feed.xml",              "feed.xml"
"x.md", { permalink:"/a/b/" }                    → "/a/b/",                  "a/b/index.html"
"x.md", { permalink:"a/b/" }                     → "/a/b/",                  "a/b/index.html"      // leading slash added
"x.md", { permalink:"/a/b.html" }                → "/a/b.html",              "a/b.html"
"x.md", { permalink:"/sitemap.xml" }             → fileExt "xml",            "sitemap.xml"
"posts/p.md", { type:"post", permalink:"/p/" }   → "/p/",                    "p/index.html"        // explicit permalink wins for posts (defect 13)
"x.md", { permalink:"/a.xml", fileExt:"rss" }    → fileExt "rss"                                   // explicit fileExt wins
```

- [ ] **Step 2: Run** → FAIL. **Step 3: Implement.** `slug` applies to every type when no explicit permalink is set. **Step 4: Run** → PASS. **Step 5: Commit** `"Add folder-style permalink resolution"`.

---

### Task 6: Site — prc, dates, drafts, collections

**Files:** Create `models/Site.bx`, `tests/specs/unit/SiteSpec.bx`, `tests/fixtures/site-collections/` (three posts: `old.md` `date: 2020-01-01` tags `[a]`; `new.md` `publishDate: 2024-06-01` tags `[a, "Two Words"]`; `nodate.md` no date; `future.md` `date: 2999-01-01`; `draft.md` `published: false`; a `page.md` with tags `[b]`; `hidden.md` with `excludeFromCollections: true` tags `[c]`; `_data/nested/info.json`; `_includes/layouts/main.bxm` with front matter `site: { name: X }`; `_includes/post.bxm` with front matter `author: Default`).

**Interfaces:**
- Consumes: `Config.load`, `Discovery.find`, `FrontMatter.parse`, `Permalinks.resolve`.
- Produces: `Site.load( required struct config, required struct options ) : struct` → `{ templates: array of prc, collections: struct, errors: array, warnings: array }`. Does not expand pagination and does not render.
- `prc` keys (defaults from `ssg.bx:603-620` kept): `inFile` (site-relative), `outFile` (relative to output dir), `permalink`, `fileExt`, `fileSlug`, `title`, `description`, `published`, `date` (a date object, always set), `lastModified`, `content` (Markdown already converted for `.md`; raw body for `.bxm`), `type` (default `page`), `layout` (default `main`), `view` (defaults to `type`), `excludeFromCollections`, plus all front matter keys and layout/view metadata merged without overwriting.
- `collections` keys: `all`, `tags` (sorted, unique, original spelling), `byTag` (keyed by `slugify( tag )`), `global` (from `_data/**/*.json`, nested by folder), and one array per lower-cased `type`.

- [ ] **Step 1: Write failing specs:**

```
it( "sorts posts newest first using date, then publishDate, then file modified time" )   // order: new, old; nodate placed by mtime; no throw
it( "omits published:false and future-dated posts from templates and collections" )
it( "includes them when options.drafts is true" )
it( "never skips a non-post by date" )                          // a page dated 2999 is present
it( "builds tags and byTag from every non-excluded document with tags" )
	// tags == [ "a", "b", "Two Words" ] sorted text; byTag keys "a","b","two-words"; "c" absent
it( "keys type collections in lower case" )                     // type: Post → collections.post
it( "merges layout and view front matter without overwriting page values" )   // prc.site.name == "X"; prc.author == "Default"
it( "loads _data json nested by folder into collections.global" )             // collections.global.nested.info
it( "records a front matter failure in errors and continues with other files" )
it( "passes front matter warnings through to warnings with the file name" )
```

- [ ] **Step 2: Run** → FAIL. **Step 3: Implement.** Port logic from `ssg.bx` `processTemplate`, `getIncludes`, `getGlobalData`, `processCollectionsData`; tag collection happens in one function over all templates. **Step 4: Run** → PASS. **Step 5: Commit** `"Add Site: prc assembly, dates, drafts, collections"`.

---

### Task 7: Paginator

**Files:** Create `models/Paginator.bx`, `tests/specs/unit/PaginatorSpec.bx`.

**Interfaces:**
- Consumes: `Permalinks.fromPermalink`.
- Produces: `Paginator.expand( required struct prc, required struct collections ) : array` — returns the page `prc`s that replace the parent (the parent itself is never written). Each page has `prc[ alias ]` (alias default `pagedData`), `permalink`, `outFile`, `fileExt`, and `paginationInfo = { pageNumber, pageSize, totalPages, totalItems, href: { current, previous, next, first, last }, pages: [ { number, href, current } ] }` (`previous`/`next` are `""` at the ends). Throws `ssg.PaginationError`.
- Produces: `Paginator.resolveData( required any dataRef, required struct collections ) : array` — a string must start with `collections.` and is walked key by key; a struct result becomes its sorted key list; an array is returned as is.
- `Site.load` is modified in this task to call `expand` for every template with a `pagination` key, replace the parent with the pages, and then build collections (so pages are subject to the same `excludeFromCollections`, type-casing and tag rules as any other template).

- [ ] **Step 1: Write failing specs** (12 items of data unless stated):

```
it( "size>1, no placeholder: page 1 is the bare permalink, later pages add page/<n>/" )
	// permalink "/jokes/", size 5 → "/jokes/", "/jokes/page/2/", "/jokes/page/3/"; outFiles "jokes/index.html", "jokes/page/2/index.html", ...
it( "size>1, {{page}} placeholder: every page including the first substitutes its number" )
	// "/jokes/page/{{page}}/index.html" → "/jokes/page/1/index.html", ".../2/index.html"; no "index.html/index.html" anywhere
it( "{{pageNumber}} is a synonym for {{page}}" )
it( "size 1 with alias: substitutes the slugified item into {{alias}}" )
	// alias "tag", data [ "misc", "Two Words" ], permalink "/tag/{{tag}}/" → "/tag/misc/", "/tag/two-words/"; prc.tag keeps "Two Words"
it( "no explicit permalink: bases pages on the parent's own resolved permalink" )
it( "href.previous/next/first/last and pages[].href equal the permalinks of the corresponding pages" )
it( "struct data: paginates sorted keys and merges the keyed value into each page prc" )
it( "empty data produces zero pages and no error" )
it( "resolveData throws ssg.PaginationError when the path does not exist" )      // "collections.global.nope"
it( "resolveData throws when the reference does not start with collections." )
it( "paginated pages respect excludeFromCollections for all, type and tag collections" )   // via Site.load
```

- [ ] **Step 2: Run** → FAIL. **Step 3: Implement.** One private function computes the permalink for page `n`; nothing else builds page URLs. **Step 4: Run** → PASS. **Step 5: Commit** `"Add Paginator with consistent page URLs"`.

---

### Task 8: Renderer completion and Builder

**Files:** Modify `models/Renderer.bx`; create `models/Builder.bx`, `tests/specs/integration/BuilderSpec.bx`; fixtures `tests/fixtures/build-basic/`, `build-broken-page/`, `build-collision/`, `build-bare/`, `build-missing-passthru/`. Integration specs copy the fixture to `tests/tmp/<name>/` before building.

**Interfaces:**
- Consumes: `Config.load`, `Site.load`, `Renderer`.
- Produces: `Renderer.render( prc )` extended: `.md` documents use `prc.content` as the template output; a missing view or layout file is skipped silently (as today); `tidyHtml` and `minify` from config applied to `html` output only (logic from `ssg.bx:87-89` and `:736-738`). `Renderer.init` gains a third parameter `required struct config`.
- Produces: `Builder.build( required string siteRoot, required struct options ) : struct` → the `result` shape. Order: load config → load site → if no load errors, check output collisions → delete and recreate `outputPath` → copy passthru → render and write each template. A template that throws is recorded in `errors` and **not** written; remaining templates still render.
- Produces: `Builder.clean( required string siteRoot ) : void`.

- [ ] **Step 1: Write failing specs:**

```
it( "builds build-basic into folder-style output" )
	// written includes "index.html", "about/index.html", "posts/first/index.html", "404.html", "assets/site.css"
	// about/index.html contains the layout's <html> and the view wrapper
it( "404.md with layout: none is written without the layout" )
it( "does not write a page that fails to render, reports it, and still writes the others" )
	// build-broken-page: errors.len() == 1, errors[1].file == "bad.bxm", "good/index.html" exists, "bad/index.html" does not
it( "applies minify and tidyHtml when configured" )
it( "fails with both file names when two documents resolve to the same output file" )   // Review Focus 2; nothing written
it( "builds a site whose folder path contains a space" )                                 // Review Focus 3; copy to "tests/tmp/my site/"
it( "fails naming the entry when a passthru path does not exist" )                       // Review Focus 4
it( "builds a bare site with no _includes, _data or config" )                            // Review Focus 5; one .md → "<name>/index.html" contains converted HTML
it( "a config error is returned in errors and the output directory is left untouched" )
it( "clean removes the output directory" )
```

- [ ] **Step 2: Run** → FAIL. **Step 3: Implement.** **Step 4: Run** → PASS (all specs, unit and integration). **Step 5: Commit** `"Add Builder and complete Renderer"`.

---

### Task 9: Starter site, link check, and removal of the old script

**Files:**
- Move to `starter/`: `index.bxm`, `jokes.bxm`, `tags.bxm`, `404.md`, `ssg-config.json`, `_includes/`, `_data/`, `assets/`
- Create: `starter/posts/hello-world.md`, `starter/posts/second-post.md`, `starter/.gitignore` (`_site`)
- Delete: `ssg.bx`, `setup.bx`, `requirements.txt`, `router.bxs`, `posts/marvel-movies-in-order.md`
- Create: `tests/specs/integration/StarterSpec.bx`

**Interfaces:** Consumes `Builder.build`.

- [ ] **Step 1: Write the failing spec:**

```
it( "builds the starter with no errors or warnings" )
it( "every internal href and src in the output resolves to a written file" )
	// for each written .html: collect href="/..." and src="/..." values, strip query strings and #fragments;
	// "/x/" must map to "x/index.html", "/x.ext" to "x.ext"; every one must exist under the output dir
it( "uses the page title in <title> when set and the site name otherwise" )
	// posts/hello-world/index.html <title> contains "Hello World"; index.html <title> contains the site name
it( "paginates jokes at /jokes/ and /jokes/page/2/" )
it( "writes a tag page for each tag at /tag/<slug>/" )
```

- [ ] **Step 2: Run** → FAIL. **Step 3: Move and edit the starter.** Changes required by the spec: `starter/ssg-config.json` passthru is `[ "assets" ]`; `tags.bxm` permalink `/tag/{{tag}}/`; `jokes.bxm` permalink `/jokes/` with `size: 5`; nav link to `/jokes/`; sidebar tag links `/tag/#slugify( tag )#/`; layout `<title>` and meta description use `prc.title` / `prc.description` when non-empty, else `prc.site.name` / `prc.site.description`; `post.bxm` shows `dateFormat( prc.date, "mmm dd, yyyy" )` (restore the commented line) ; replace `author: commandbox-ssg` with `boxlang-ssg`; the two sample posts have different `date`s and share one tag, and one has a two-word tag. CSS: keep the existing Bootstrap 4 markup but remove the jQuery, Popper and Bootstrap JS script tags and the navbar toggler button (nothing else uses them); keep Prism. **Step 4: Run** → PASS. **Step 5: Delete the old files; run all specs again** → PASS. **Step 6: Commit** `"Move demo to starter/, fix its links, remove ssg.bx"`.

---

### Task 10: Cli — commands, flags, exit codes

**Files:** Modify `models/Cli.bx`, `tests/smoke.sh`; create `tests/specs/unit/CliSpec.bx`.

**Interfaces:**
- Consumes: `Builder.build`, `Builder.clean`, `Config.load`, `Discovery.find`.
- Produces: `Cli.parse( required array args ) : struct` → `{ command: string, positional: array, options: <options shape> }`; throws type `ssg.UsageError` for an unknown flag or a flag missing its value.
- Produces: `Cli.run( args ) : numeric` — commands `init [dir]`, `build`, `serve`, `list`, `clean`, `help`. `serve` is wired in Task 11; until then it prints "not implemented" and returns 1.
- Produces: `Cli.missingDependencies() : array` — names among `bx-yaml`, `bx-markdown`, `bx-jsoup` whose functions (`yamlDeserialize`, `markdown`, `htmlParse`) are not available.

- [ ] **Step 1: Write failing specs:**

```
it( "parse: reads command, --source <dir>, --verbose, --drafts, --port <n>" )
it( "parse: throws ssg.UsageError on an unknown flag" )
it( "run: unknown command returns 1" )
it( "run build: returns 0 on success and 2 when result.errors is non-empty" )        // against fixtures via --source
it( "run build: prints '<file>: <message>' for every error and every warning" )
it( "run list: prints site-relative paths, one per line" )
it( "run clean: removes the output directory and returns 0" )
it( "run init: copies the starter into an empty directory and the result builds with 0" )
it( "run init: returns 1 and copies nothing when the target has an ssg-config.json" )
it( "run build: returns 2 and prints the install command when a dependency is missing" )
	// stub missingDependencies() to return [ "bx-yaml" ]; output contains "install-bx-module bx-yaml"
```

- [ ] **Step 2: Run** → FAIL. **Step 3: Implement.** Site root is `--source` if given, else the working directory. `build` without `--verbose` prints one summary line (`Built <n> files in <ms> ms`); with `--verbose` one line per written file. The starter directory is located relative to `Cli.bx` (`getCurrentTemplatePath()`), never the working directory. Capture output in specs by having `Cli` write through one private `out( string )` method that specs can override. **Step 4: Run** → PASS. **Step 5: Extend `tests/smoke.sh`:** `init site` → `build --source site` → assert `site/_site/index.html` exists and exit 0; then break a template and assert exit 2. Run → PASS. **Step 6: Commit** `"Add CLI commands, flags and exit codes"`.

---

### Task 11: serve and watch

**Files:** Create `models/Server.bx`, `tests/specs/unit/ServerSpec.bx`; modify `models/Cli.bx`.

**Interfaces:**
- Consumes: `Builder.build`, `Config.load`.
- Produces: `Server.snapshot( required struct config ) : struct` — map of site-relative path → last-modified for every file under the site root except the output directory and dot-directories.
- Produces: `Server.changed( required struct before, required struct after ) : boolean`.
- Produces: `Server.serve( required string siteRoot, required struct options ) : numeric` — builds once, starts `boxlang-miniserver` with web root `config.outputPath` on `options.port`, then loops: snapshot every second, rebuild when changed, print errors without exiting. Returns 2 with a one-line message if `boxlang-miniserver` is not on the PATH. Stops the miniserver process when the loop is interrupted.

- [ ] **Step 1: Write failing specs:**

```
it( "snapshot ignores the output directory and dot-directories" )
it( "changed is false for identical snapshots" )
it( "changed is true when a file is added, removed or its modified time differs" )
it( "serve returns 2 with a message when the miniserver binary is not found" )   // inject the binary name; use a name that does not exist
```

- [ ] **Step 2: Run** → FAIL. **Step 3: Implement**; check `boxlang-miniserver --help` for the web-root and port flag names rather than assuming them. **Step 4: Run** → PASS. **Step 5: Manual check:** in an `init`ed temp site run `boxlang module:ssg serve --port 8099`, fetch `http://localhost:8099/` and `/posts/hello-world/` (both 200), edit a post, confirm the rebuilt page shows the edit, stop with Ctrl-C and confirm no miniserver process remains. **Step 6: Commit** `"Add serve with rebuild on change"`.

---

### Task 12: Dependencies, docs, licence, CI

**Files:** Modify `box.json`, `README.md`, `.gitignore`; create `LICENSE`, `CHANGELOG.md`, `.github/workflows/tests.yml`.

- [ ] **Step 1: Dependencies.** In `box.json` declare `bx-yaml`, `bx-markdown`, `bx-jsoup` under `dependencies` with caret ranges on their current major versions. In a temp directory, zip the repo, install it with `install-bx-module <path-or-url> --local` and record in `CHANGELOG.md`/README whether the three dependencies were installed automatically. If they were not, the README install section lists the explicit command `install-bx-module boxlang-ssg bx-yaml bx-markdown bx-jsoup` (the startup check from Task 10 already covers users who miss it).
- [ ] **Step 2: README.** Sections, in order: what it is; install; quick start (`init`, `build`, `serve`); commands and flags table; site layout; front matter keys; URL scheme with the examples from Task 5; collections and data; pagination with both the `/jokes/` and `/tag/{{tag}}/` examples; configuration with every key and default; development (`box install testbox --saveDev`, `./testbox/run --directory=tests.specs`, `tests/smoke.sh`). Remove every mention of `setup.bx`, `requirements.txt`, `router.bxs` and `boxlang ssg.bx`.
- [ ] **Step 3: `LICENSE`** — MIT, copyright holder "Robert Zehnder", year 2025.
- [ ] **Step 4: `CHANGELOG.md`** — first entry `1.0.0`. First line under it: output paths changed to folder-style URLs (`posts/x.html` → `posts/x/index.html`) and `router.bxs` was removed. Then: now a module run with `boxlang module:ssg`; `setup.bx` removed; list the fixed defects in one line each.
- [ ] **Step 5: CI.** `.github/workflows/tests.yml` on push and pull_request: checkout, install BoxLang 1.19+ and CommandBox, `install-bx-module bx-yaml bx-markdown bx-jsoup`, `box install testbox --saveDev`, `./testbox/run --directory=tests.specs`, `tests/smoke.sh`. Use the official `ortus-boxlang/setup-boxlang` action; check its README for current input names.
- [ ] **Step 6: Verify.** `./testbox/run --directory=tests.specs` → all pass. `tests/smoke.sh` → pass. `grep -rn "error(\|print\.greyline\|dump(\|abort" models/` → no matches. `grep -rn "registerMapping" models/ ModuleConfig.bx` → no matches. `ls ssg.bx setup.bx requirements.txt router.bxs` → all missing.
- [ ] **Step 7: Commit** `"Document module usage, add licence, changelog and CI"`.

Publishing to ForgeBox is the owner's step and is not part of this plan.
