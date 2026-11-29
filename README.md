# BoxLang SSG

A static site generator for [BoxLang](https://boxlang.io). Install it once as a BoxLang module, then run it in any folder that holds a site, the way you would use Hugo or Jekyll. Pages are written in Markdown (`.md`) or BoxLang markup (`.bxm`) with YAML front matter, and rendered through views and layouts into plain HTML that works on any static host.

- Markdown and BoxLang markup pages with YAML front matter
- Layouts, views and partials in `_includes/`, helper functions in `_includes/applicationHelper.bxm`
- Collections by type and by tag, plus JSON data from `_data/`
- Folder-style URLs (`/posts/hello-world/`), permalinks and pagination
- `serve` rebuilds the site when a source file changes

Requires BoxLang 1.19.0 or later.

## Install

```sh
install-bx-module boxlang-ssg bx-yaml bx-markdown bx-jsoup
```

`install-bx-module` installs only the modules you name; it does not read the dependencies declared in this module's `box.json`. That is why the three modules the generator needs (`bx-yaml`, `bx-markdown`, `bx-jsoup`) are listed explicitly. If one is missing, `build` and `serve` stop with exit code 2 and print the exact `install-bx-module` command to run.

Add `--local` to install into `./boxlang_modules/` of the current folder instead of the BoxLang home. BoxLang only finds locally installed modules when it runs from the folder that holds `boxlang_modules/`; see the quick start below.

CommandBox users can run `box install boxlang-ssg` instead. CommandBox installs `boxlang-modules` packages into the BoxLang home (`~/.boxlang/modules/`) and does install the declared dependencies.

## Quick start

With the modules installed in the BoxLang home (the default, without `--local`):

```sh
boxlang module:ssg init my-site
cd my-site
boxlang module:ssg build
boxlang module:ssg serve
```

`init` copies the starter site into `my-site/`. `build` writes the site to `my-site/_site/`. `serve` builds, serves `_site/` at <http://localhost:8080/> and rebuilds when you change a file. Stop it with Ctrl-C.

If you installed with `--local`, stay in the folder that holds `boxlang_modules/` and point each command at the site with `--source`; after `cd my-site` BoxLang no longer finds the module and fails with "module [ssg] does not exist":

```sh
boxlang module:ssg init my-site
boxlang module:ssg build --source my-site
boxlang module:ssg serve --source my-site
```

## Commands and flags

Run commands as `boxlang module:ssg <command> [options]` from the site root, or pass `--source`.

| Command | What it does |
|---|---|
| `init [dir]` | Copies the starter site into `dir` (default: the current directory). Refuses, with exit code 1, if `dir/ssg-config.json` already exists. Any other file already in `dir` is kept: `init` prints `Skipped <file> (already exists)` and copies the rest. |
| `build` | Deletes `outputDir` and builds the whole site into it. |
| `serve` | Builds, serves `outputDir` with a built-in web server, checks the site for changes every second and rebuilds. |
| `list` | Prints the documents that would be built, relative to the site root. |
| `clean` | Deletes `outputDir`. |
| `help` | Prints usage. Running with no command prints usage too, but exits 1. |

| Flag | Applies to | Meaning |
|---|---|---|
| `--source <dir>` | `build`, `serve`, `list`, `clean` | Site root. Default: the current directory. |
| `--verbose` | `build` | Lists every file written. |
| `--drafts` | `build`, `serve` | Also builds drafts: documents with `published: false`, and posts (`type: post`) whose date is in the future. Without it, both are left out of the output and of every collection. Other document types are never skipped because of their date. |
| `--port <n>` | `serve` | Port to serve on. Default: 8080. |

Exit codes:

| Code | Meaning |
|---|---|
| 0 | Success. |
| 1 | Usage error: unknown command or option, a flag without its value, an invalid `--port`, a source directory that does not exist, or `init` into a folder that already has `ssg-config.json`. |
| 2 | Build failure: invalid configuration, a document that fails to parse or render, a required module that is missing, or a `serve` port that is already in use. Every failure is printed as `<file>: <message>`, with the file relative to the site root. |

Problems found before rendering (configuration, front matter, pagination, two documents writing the same file, a missing `passthru` entry) stop the build before anything is written or deleted. A page that fails to render is not written; the other pages are, and the build still exits 2.

Notes:

- `serve` uses a small web server built into the module, so it needs nothing beyond BoxLang. It listens on `127.0.0.1` only, answers a missing page with the site's `404.html` when there is one, and tells browsers not to cache. If the port is already in use, `serve` says so and exits 2. It is a preview server, not something to put on the internet.
- `serve` serves the `outputDir` it read at start. After changing `outputDir` in `ssg-config.json`, stop and restart `serve`.
- The `boxlang` launcher in BoxLang 1.19 splits arguments that contain spaces, so `--source "my site"` does not work through it. `cd` into the site and run the command there instead.

## Site layout

```
my-site/
  ssg-config.json          configuration (optional; every key has a default)
  index.bxm                home page            -> /
  404.md                   not-found page       -> /404.html
  jokes.bxm                paginated page       -> /jokes/, /jokes/page/2/, ...
  tags.bxm                 one page per tag     -> /tag/<tag>/
  posts/
    hello-world.md         a post               -> /posts/hello-world/
  _includes/
    layouts/main.bxm       layout: the HTML shell
    page.bxm  post.bxm     views, chosen by `view` or `type`
    sidebar.bxm            a partial, included from views
    applicationHelper.bxm  functions available in every template
  _data/
    jokes.json             JSON data           -> collections.global.jokes
  assets/                  copied as-is (listed in passthru)
  _site/                   build output (outputDir)
```

Every `.md` and `.bxm` file is a document, except files in:

- `_includes/`, `_data/` and the output directory
- any folder whose name starts with `.`, at any depth
- `boxlang_modules/` and `node_modules/`, at any depth
- the folders listed in the `ignore` config key

`README.md` at the site root is skipped as well.

### How a document is rendered

1. A `.md` body is converted to HTML. A `.bxm` file is executed as a BoxLang template.
2. The view `_includes/<view>.bxm` is rendered, if it exists, with the result in `prc.content`. `view` defaults to the document's `type`.
3. The layout `_includes/layouts/<layout>.bxm` is rendered, if it exists, with the result in `renderedHtml`. `layout` defaults to `main`.

`layout: none` skips both the view and the layout: the page is written exactly as step 1 produced it.

Templates see:

- `prc`: the current document (all front matter keys plus the fields below)
- `collections`: every document grouped as described under [Collections and data](#collections-and-data)
- `renderedHtml`: in layouts, the output of the view, or of the document if it has no view
- every function defined in `_includes/applicationHelper.bxm`

Partials are included relative to the including template, for example `<bx:include template="sidebar.bxm" />`.

Front matter in a layout or view file is merged into `prc` of every document that uses it, without overwriting the document's own keys. The starter layout uses this to define `prc.site.name`, `prc.site.description` and `prc.site.author`.

## Front matter

Front matter must start on the first line of the file.

In `.md` files it sits between `---` lines:

```markdown
---
type: post
title: Hello World
description: The first post
date: 2026-01-15
tags:
- boxlang
- getting started
---

# Hello
```

In `.bxm` files it is a leading `<!--- --->` comment:

```html
<!---
type: page
title: Home
--->
<bx:output>
<bx:loop array="#collections.post#" item="post">
	<a href="#post.permalink#">#post.title#</a><br />
</bx:loop>
</bx:output>
```

A leading `.bxm` comment counts as front matter only if it parses as a YAML mapping. Any other leading comment stays in the page as an ordinary comment, and the build prints a warning naming the file. In `.md` files, front matter that is not valid YAML, or a missing closing `---`, fails the build.

| Key | Default | Meaning |
|---|---|---|
| `title` | `""` | Page title. The starter layout puts it in `<title>`. |
| `description` | `""` | Short description. The starter layout puts it in `<meta name="description">`, falling back to the site description. |
| `type` | `page` | Document type. Picks the default view and the collection the document joins (`collections.<type>`). |
| `layout` | `main` | Layout in `_includes/layouts/`, without extension. `none` renders without view and layout. |
| `view` | the `type` | View in `_includes/`, without extension. |
| `slug` | file name | Last part of the URL when there is no `permalink`. |
| `permalink` | derived from the path | Output URL. See [URL scheme](#url-scheme). |
| `fileExt` | `html` | Output extension, for example `xml` for a feed. |
| `date` | see below | Date of the document; the sort key for posts. |
| `publishDate` | | Used as the date when `date` is absent. |
| `tags` | | A tag or a list of tags. Builds `collections.tags` and `collections.byTag`. An empty `tags:` is allowed. |
| `published` | `true` | `false` makes the document a draft. See `--drafts`. |
| `excludeFromCollections` | `false` | `true` builds the page but keeps it out of every collection. |
| `pagination` | | Expands the document into several pages. See [Pagination](#pagination). |

The date of a document is `date`, else `publishDate`, else the file's modified time. A value that is not a date is ignored with a warning.

Besides its front matter keys, `prc` holds:

| Field | Meaning |
|---|---|
| `inFile` | Source path relative to the site root, for example `posts/hello-world.md` |
| `outFile` | Output path relative to `outputDir`, for example `posts/hello-world/index.html` |
| `permalink` | URL of the page, for example `/posts/hello-world/` |
| `fileSlug` | Source file name without extension |
| `content` | Converted Markdown for `.md`; in views, the rendered document |
| `date` | Resolved date (a date object) |
| `lastModified` | File modified time, ISO 8601 |

## URL scheme

URLs are folder-style, so a built site works on any static host without a router or rewrite rules.

| Source | Front matter | URL | Written to |
|---|---|---|---|
| `about.md` | | `/about/` | `about/index.html` |
| `index.bxm` | | `/` | `index.html` |
| `docs/index.md` | | `/docs/` | `docs/index.html` |
| `posts/my-file.md` | `type: post` | `/posts/my-file/` | `posts/my-file/index.html` |
| `posts/my-file.md` | `type: post`, `slug: nice` | `/posts/nice/` | `posts/nice/index.html` |
| `404.md` | | `/404.html` | `404.html` |
| `feed.bxm` | `fileExt: xml` | `/feed.xml` | `feed.xml` |
| `x.md` | `permalink: /a/b/` | `/a/b/` | `a/b/index.html` |
| `x.md` | `permalink: a/b/` | `/a/b/` | `a/b/index.html` |
| `x.md` | `permalink: /a/b.html` | `/a/b.html` | `a/b.html` |
| `x.md` | `permalink: /sitemap.xml` | `/sitemap.xml` | `sitemap.xml` (`fileExt` becomes `xml`) |
| `posts/p.md` | `type: post`, `permalink: /p/` | `/p/` | `p/index.html` |
| `x.md` | `permalink: /a.xml`, `fileExt: rss` | `/a.xml` | `a.xml` (`fileExt` stays `rss`) |

The rules:

- With no `permalink`, a document is written to `<dir>/<name>/index.html` with the URL `/<dir>/<name>/`. `<name>` is `slug` when set, otherwise the file name.
- `index.md` or `index.bxm` in a folder is written to `<dir>/index.html` with the URL `/<dir>/`.
- `404.md` at the site root is written to `/404.html`, where static hosts look for it.
- A non-HTML `fileExt` keeps the flat form `<dir>/<name>.<ext>`.
- An explicit `permalink` always wins, for every type. Ending in `/`, it writes `index.html` under it; otherwise it is the file path as written. A leading `/` is added if missing.

Two documents that resolve to the same output file fail the build.

## Collections and data

| Collection | Contents |
|---|---|
| `collections.all` | Every document in the build |
| `collections.<type>` | Documents of that `type`, for example `collections.post` and `collections.page`. The key is lower-case. |
| `collections.post` | Sorted newest first by date |
| `collections.tags` | Every tag, once, in its original spelling, sorted case-insensitively |
| `collections.byTag[ slug ]` | Documents with that tag, newest first, keyed by `slugify( tag )` |
| `collections.global` | The JSON files in `_data/`, nested by folder: `_data/nav/main.json` is `collections.global.nav.main` |

Drafts (unless `--drafts`), documents with `excludeFromCollections: true`, and the template of a paginated document are not in any collection. The pages that pagination generates are.

Tag pages are generated from documents' tags as they stand before pagination expands, so tags set on generated pages do not produce tag pages of their own.

## Pagination

Add `pagination` to a document's front matter to turn it into several pages.

| Key | Default | Meaning |
|---|---|---|
| `data` | required | A path starting with `collections.`, for example `collections.tags` or `collections.global.jokes.jokes`, or an inline list. A path that does not exist fails the build. If it points to a struct, its keys are paged, sorted, and with `size: 1` a key's value, when it is a struct, is merged into that page's `prc`. |
| `size` | `1` | Items per page. |
| `alias` | `pagedData` | Name under which each page's items appear in `prc`. |

Each page gets its items in `prc[ alias ]` and navigation in `prc.paginationInfo`:

```
paginationInfo.pageNumber, pageSize, totalPages, totalItems
paginationInfo.href.current, previous, next, first, last   ("" when there is none)
paginationInfo.pages   [ { number, href, current } ]
```

Page URLs come from the document's `permalink`, or from the URL it would have without one:

- `{{page}}` or `{{pageNumber}}` in the permalink is replaced by the page number on every page, including page 1.
- `{{<alias>}}` is replaced by the slugified item. This needs `size: 1` and simple values.
- Otherwise page 1 is the permalink itself and page *n* is `<permalink>page/<n>/`. The permalink must end in `/` (or `/index.html`) when there is more than one page.

Every `href` points at a file the build writes.

A list of jokes from `_data/jokes.json`, five per page, at `/jokes/`, `/jokes/page/2/`, and so on:

```html
<!---
title: Jokes
permalink: /jokes/
pagination:
  data: collections.global.jokes.jokes
  size: 5
--->
<bx:output>
<bx:loop from="1" to="#prc.pagedData.len()#" index="i">
	<p>#prc.pagedData[i]#</p>
</bx:loop>
<bx:if prc.paginationInfo.href.previous.len()>
	<a href="#prc.paginationInfo.href.previous#">Previous</a>
</bx:if>
<bx:if prc.paginationInfo.href.next.len()>
	<a href="#prc.paginationInfo.href.next#">Next</a>
</bx:if>
</bx:output>
```

One page per tag at `/tag/<slugified tag>/`:

```html
<!---
title: Tags
permalink: /tag/{{tag}}/
pagination:
  alias: tag
  data: collections.tags
--->
<bx:output>
	<h4>Posts tagged as #prc.tag#</h4>
	<bx:loop array="#collections.byTag[ slugify( prc.tag ) ]#" item="post">
		<p><a href="#post.permalink#">#post.title#</a></p>
	</bx:loop>
</bx:output>
```

Link to a tag page with the same slug: `<a href="/tag/#slugify( tag )#/">#tag#</a>`.

## Configuration

`ssg-config.json` in the site root is merged over the defaults, so every key is optional and the file itself may be absent.

```json
{
	"outputDir": "_site",
	"passthru": [],
	"ignore": [],
	"minify": false,
	"tidyHtml": false
}
```

| Key | Default | Meaning |
|---|---|---|
| `outputDir` | `"_site"` | Build output folder. It is deleted on every build, so it must be inside the site root and not the site root itself. |
| `passthru` | `[]` | Files or folders, relative to the site root, copied into `outputDir` unchanged. An entry that does not exist fails the build. |
| `ignore` | `[]` | Folders, relative to the site root, to leave out of the build. |
| `minify` | `false` | Removes blank lines from HTML output. |
| `tidyHtml` | `false` | Reformats HTML output with jsoup. |

`minify` and `tidyHtml` apply to HTML output only. Invalid JSON, or a value of the wrong type for one of these keys, fails the build with a message naming the key.

## Development

```sh
git clone https://github.com/robertz/boxlang-ssg.git
cd boxlang-ssg
install-bx-module bx-yaml bx-markdown bx-jsoup --local
box install testbox --saveDev
./testbox/run --directory=tests.specs
tests/smoke.sh
```

- Specs live in `tests/specs/` (unit and integration), with one small site per behaviour in `tests/fixtures/`.
- The TestBox runner exits non-zero and prints a stack trace even when every spec passes (an upstream bug), so read its "Final Stats" line rather than the exit code.
- `tests/smoke.sh` runs the specs, judges them by "Final Stats", then runs the CLI end to end (`help`, `init`, `build`, `list`, a broken build, `clean`) against the working copy. It exits non-zero if anything failed. CI runs it on every push and pull request.
- `boxlang module:ssg` loads modules from `./boxlang_modules/` of the current folder, so to try the working copy on a site, link the repository into the site's `boxlang_modules/` as `ssg`. `tests/smoke.sh` shows how.

## License

MIT. See [LICENSE](LICENSE).
