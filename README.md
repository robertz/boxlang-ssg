# BoxLang SSG

A static site generator for [BoxLang](https://boxlang.io). Install it once as a BoxLang module, then run it in any folder that holds a site, the way you would use Hugo or Jekyll. Pages are written in Markdown (`.md`) or BoxLang markup (`.bxm`) with YAML front matter, and rendered through views and layouts into plain HTML that works on any static host.

- Markdown and BoxLang markup pages with YAML front matter, plus per-folder front matter defaults
- Layouts, views and partials in `_includes/`, helper functions in `_includes/applicationHelper.bxm`
- Collections by type, by tag and by any front matter key you list, with excerpts and previous/next links
- JSON, YAML and CSV data from `_data/`
- Folder-style URLs (`/posts/hello-world/`), permalinks, permalink patterns per type and pagination
- A `baseUrl` for sites served from a sub-path, with `relUrl()` and `absUrl()` helpers
- `serve` rebuilds the site when a source file changes and reloads the browser; `build --watch` rebuilds without serving
- `new` creates a post or page with its front matter filled in
- `redirectFrom` leaves a redirect page at a document's old URLs
- `prc.toc` lists the headings of a Markdown document
- Dates from git history, so they are right on a build server
- `check` builds the site and reports internal links that point at nothing
- `assetUrl()` adds a content hash to a stylesheet or script URL
- A starter site with an Atom feed, a sitemap, `llms.txt` and `robots.txt`

Requires BoxLang 1.19.0 or later.

## Install

```sh
install-bx-module boxlang-ssg bx-yaml bx-markdown bx-jsoup
```

`install-bx-module` installs only the modules you name; it does not read the dependencies declared in this module's `box.json`. That is why the three modules the generator needs (`bx-yaml`, `bx-markdown`, `bx-jsoup`) are listed explicitly. If one is missing, `build` and `serve` stop with exit code 2 and print the exact `install-bx-module` command to run.

Add `--local` to install into `./boxlang_modules/` of the current folder instead of the BoxLang home. BoxLang only finds locally installed modules when it runs from the folder that holds `boxlang_modules/`; see the quick start below.

CommandBox users can run `box install boxlang-ssg` instead. CommandBox installs `boxlang-modules` packages into the BoxLang home (`~/.boxlang/modules/`) and does install the declared dependencies.

`install-bx-module` also creates a short `ssg` command: a script in `~/.boxlang/bin/` that runs `boxlang module:ssg` with the arguments you give it. With that folder on your `PATH`, `ssg build` is the same as `boxlang module:ssg build`. This README uses the long form, which works whether or not the script is on your `PATH`. With `--local` the script is written to `./boxlang_modules/.bin/ssg` instead, and like the long form it only works from the folder that holds `boxlang_modules/`.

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

Run commands as `boxlang module:ssg <command> [options]` from the site root, or pass `--source`. `ssg <command> [options]` is the same thing when the `ssg` script is on your `PATH` (see [Install](#install)).

| Command | What it does |
|---|---|
| `init [dir]` | Copies the starter site into `dir` (default: the current directory). Refuses, with exit code 1, if `dir/ssg-config.json` already exists. Any other file already in `dir` is kept: `init` prints `Skipped <file> (already exists)` and copies the rest. |
| `build` | Deletes `outputDir` and builds the whole site into it. With `--watch`, keeps running and rebuilds whenever the source changes. |
| `serve` | Builds, serves `outputDir` with a built-in web server, checks the site for changes every second, rebuilds and reloads open pages in the browser. |
| `check` | Builds as `build` does, then reports every internal link in the output that points at no file. See [Checking links](#checking-links). |
| `list` | Prints the documents that would be built, relative to the site root. |
| `clean` | Deletes `outputDir`. |
| `new <title>` | Creates a Markdown document with its front matter filled in, by default `posts/<title-slug>.md`. See [Creating documents](#creating-documents). |
| `help` | Prints usage. Running with no command prints usage too, but exits 1. |

| Flag | Applies to | Meaning |
|---|---|---|
| `--source <dir>` | `build`, `serve`, `check`, `list`, `clean`, `new` | Site root. Default: the current directory. |
| `--verbose` | `build` | Lists every file written. |
| `--drafts` | `build`, `serve`, `check` | Also builds drafts: documents with `published: false`, and posts (`type: post`) whose date is in the future. Without it, both are left out of the output and of every collection. Other document types are never skipped because of their date. |
| `--port <n>` | `serve` | Port to serve on. Default: 8080. |
| `--watch` | `build` | After building, checks the site for changes every second and rebuilds until you press Ctrl-C. Each rebuild prints its warnings and errors, if any, then a summary line (`Rebuilt <n> files in <ms> ms`, or `Build failed with <n> error(s)`); watching continues after a failed rebuild. |
| `--no-reload` | `serve` | Turns live reload off: pages are served exactly as built. |
| `--type <type>` | `new` | `type` written into the front matter: letters, digits, `-` and `_` only (anything else is a usage error). Default: `post`. |
| `--dir <dir>` | `new` | Folder for the new file, relative to the site root, outside `outputDir`. Default: `posts` for type `post`, otherwise the site root. |
| `--draft` | `new` | Adds `published: false`. |

`--watch`, `--no-reload`, `--type`, `--dir` and `--draft` are usage errors (exit code 1) on any other command.

Exit codes:

| Code | Meaning |
|---|---|
| 0 | Success. |
| 1 | Usage error: unknown command or option, a flag without its value or used with the wrong command, an invalid `--port`, a source directory that does not exist, `init` into a folder that already has `ssg-config.json`, or a `new` that is refused. |
| 2 | Build failure: invalid configuration, a document that fails to parse or render, a required module that is missing, a `serve` port that is already in use, or a broken link found by `check`. Every failure is printed as `<file>: <message>`, with the file relative to the site root. |

Problems found before rendering (configuration, front matter, folder defaults, data files, permalink patterns, pagination, two documents writing the same file, a missing `passthru` entry) stop the build before anything is written or deleted. A page that fails to render is not written; the other pages are, and the build still exits 2.

A render error names the file that actually failed, and the line when BoxLang reports one:

```
broken.bxm: Function [noSuchFunction] not found (line 3)
_includes/page.bxm: while rendering about.md: The requested key [nope] was not located in any scope or it's undefined (line 1)
```

When the failing file is a view or layout, the message says which page was being rendered, and the same failure is reported once per build however many pages use that view or layout; none of those pages is written. Compile errors already carry `Line: N Col: N` in their message and get no extra suffix. When no line can be determined, the suffix is left out.

Notes:

- `serve` uses a small web server built into the module, so it needs nothing beyond BoxLang. It listens on `127.0.0.1` only, answers a missing page with the site's `404.html` when there is one, and tells browsers not to cache. If the port is already in use, `serve` says so and exits 2. It is a preview server, not something to put on the internet.
- Live reload: `serve` adds a small inline `<script>` before `</body>` (or at the end when there is none) of every HTML page it sends, the 404 page included. The script asks `/__ssg/reload` about once a second and reloads the page after each rebuild, failed rebuilds included, so fixing an error shows up too. The files in `outputDir` are never changed; only the response is. With `--no-reload` nothing is injected and `/__ssg/reload` is an ordinary missing page.
- `serve` ignores `baseUrl` and previews the site at the root: links get no path prefix and `absUrl()` and `prc.absoluteUrl` use `http://localhost:<port>`. `build` uses the configured value.
- `serve` and `build --watch` watch every file under the site root except `outputDir`, folders whose name starts with `.` and symbolically linked folders. `outputDir` is read again from `ssg-config.json` on every check (the last one that loaded is kept while the file does not load), so changing it triggers one rebuild into the new folder, not a rebuild loop. The old output folder is left in place and from then on counts as source; delete it.
- `serve` keeps serving the `outputDir` it read at start, even after `outputDir` changes and the site is rebuilt into the new folder. Stop and restart `serve` to serve the new one.
- Commands that write `outputDir` (`build`, `check`, `clean`, `serve`) wait for each other, so you can run `check` while `serve` is running. They still share the folder, and the last one to build decides what is in it: after `serve` rebuilds, `outputDir` holds `http://localhost:<port>` URLs. Stop `serve` and run `build` before you deploy. The lock is a small file in the system's temp folder.
- `serve` and `build --watch` keep the HTML converted from each `.md` file and convert a file again only when its modified time changes. Everything else is rebuilt on every change. A plain `build` keeps nothing.
- The `boxlang` launcher in BoxLang 1.19 splits arguments that contain spaces, so `--source "my site"` does not work through it. `cd` into the site and run the command there instead.

## Site layout

```
my-site/
  ssg-config.json          configuration (optional; every key has a default)
  index.bxm                home page            -> /
  404.md                   not-found page       -> /404.html
  jokes.bxm                paginated page       -> /jokes/, /jokes/page/2/, ...
  tags.bxm                 one page per tag     -> /tag/<tag>/
  feed.bxm                 Atom feed of posts   -> /feed.xml
  sitemap.bxm              sitemap              -> /sitemap.xml
  llms.bxm                 page list for AI agents -> /llms.txt
  robots.bxm               crawler rules        -> /robots.txt
  posts/
    hello-world.md         a post               -> /posts/hello-world/
  _includes/
    layouts/main.bxm       layout: the HTML shell
    page.bxm  post.bxm     views, chosen by `view` or `type`
    sidebar.bxm            a partial, included from views
    applicationHelper.bxm  functions available in every template
  _data/
    jokes.json             data                -> collections.global.jokes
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
- `config`: the loaded configuration, including your own keys from `ssg-config.json` (see [Configuration](#configuration))
- `relUrl( path )` and `absUrl( path )`: links that respect `baseUrl` (see [Base URL](#base-url))
- every function defined in `_includes/applicationHelper.bxm`

Partials are included relative to the including template, for example `<bx:include template="sidebar.bxm" />`.

Front matter in a layout or view file is merged into `prc` of every document that uses it, without overwriting keys the document already has, either from its own front matter, from [folder defaults](#folder-defaults) or as a built-in default. So a layout or view can add keys of its own, but cannot change built-in ones such as `title`, `type` or `view`.

The starter keeps the site title, description and author in `ssg-config.json` under `site` and reads them as `config.site.title` and so on, so that pages with `layout: none`, such as the feed, see the same values as the layout.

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
| `excerpt` | see below | Summary used as `prc.excerpt`, for example in a post list or feed. |
| `pagination` | | Expands the document into several pages. See [Pagination](#pagination). |
| `redirectFrom` | | An old URL, or a list of old URLs, that should redirect to this document. See [Redirects](#redirects). |
| `toc` | see below | Set it to keep the generator from filling `prc.toc`. |

The date of a document is `date`, else `publishDate`, else the date at the start of its file name, else the file's last commit date or modified time (see [Dates from git](#dates-from-git)). A value that is not a date is ignored with a warning.

A file named `YYYY-MM-DD-name.md` (or `.bxm`), such as `posts/2026-03-01-launch.md`, takes `2026-03-01` as its date when it sets neither `date` nor `publishDate`. A prefix that is not a real date (`2026-13-40-x.md`) is ignored without a warning. The default URL still contains the whole file name (`/posts/2026-03-01-launch/`); use `slug`, `permalink` or a [permalink pattern](#permalink-patterns) to drop the date from it.

Besides its front matter keys, `prc` holds:

| Field | Meaning |
|---|---|
| `inFile` | Source path relative to the site root, for example `posts/hello-world.md` |
| `outFile` | Output path relative to `outputDir`, for example `posts/hello-world/index.html`. Never includes the `baseUrl` path. |
| `permalink` | URL of the page, for example `/posts/hello-world/`, or `/blog/posts/hello-world/` with a `baseUrl` path of `/blog` |
| `absoluteUrl` | Full URL of the page, `https://example.com/blog/posts/hello-world/`, when `baseUrl` has a scheme and host; otherwise the same as `permalink`. An `absoluteUrl` set in front matter (the document's, folder defaults', or its layout's or view's) is kept as written. |
| `fileSlug` | Source file name without extension |
| `content` | Converted Markdown for `.md`; in views, the rendered document |
| `excerpt` | A short summary as HTML. See below. |
| `previous`, `next` | Neighbouring documents of the same type. See below. |
| `date` | Resolved date (a date object) |
| `toc` | Headings of a `.md` document: a list of `{ level, id, text }`. See below. |
| `lastModified` | The file's last commit date, or its modified time, ISO 8601. See [Dates from git](#dates-from-git). |

`prc.excerpt` is the `excerpt` front matter key when there is one, from the document, its folder defaults, or its layout or view. Otherwise, when the body contains `<!--more-->`, it is everything before the marker (for `.md` converted to HTML; for `.bxm` the template source before the marker, not executed). Otherwise, for `.md`, it is the first paragraph (`<p>...</p>`) of the converted HTML, and for `.bxm` it is `""`. The marker itself stays in `prc.content`; as an HTML comment it does not show.

`prc.previous` and `prc.next` link each document to its neighbours in `collections.<type>`, in that collection's order. Posts are newest first, so on a post `next` is the newer post and `previous` the older one. Each is an empty struct when there is no neighbour, and otherwise a small struct `{ title, permalink, absoluteUrl, date }`:

```html
<bx:if !prc.next.isEmpty()>
	<a href="#prc.next.permalink#">#prc.next.title# &rarr;</a>
</bx:if>
```

Documents that are not in collections get empty structs. If the front matter already sets `excerpt`, `previous` or `next`, that value is kept as written.

`prc.toc` lists the headings (`h1` to `h6`) of a `.md` document in the order they appear. Each entry is `{ level, id, text }`: `level` is 1 to 6, `id` is the anchor the Markdown converter gave the heading, and `text` is the heading without markup. The list is flat; indent by `level` in the template:

```html
<ul>
<bx:loop array="#prc.toc#" item="heading">
	<li class="toc-level-#heading.level#"><a href="###heading.id#">#heading.text#</a></li>
</bx:loop>
</ul>
```

For `.bxm` documents `prc.toc` is an empty list. A `toc` key in the front matter is kept as written.

### Dates from git

A file's modified time is the time of the checkout on a build server, not the time it was last edited. So when the site root is inside a git repository, the last commit date of a file is used in its place, both for `prc.lastModified` and as the last fallback for the document's date. A file that is untracked or has uncommitted changes keeps its modified time, as does every file when `git` is not installed or the site is not in a repository. `serve` and `build --watch` read the history once per commit and only ask git which files have changed on each rebuild.

A shallow clone does not have the history this needs: when the site has files tracked by git, the build prints one warning and uses modified times. Fetch the full history (`fetch-depth: 0` with `actions/checkout`), or set `"gitDates": false` in `ssg-config.json` to turn git dates off and silence the warning.

## Folder defaults

A file named `_defaults.yml`, `_defaults.yaml` or `_defaults.json` in any folder supplies front matter for every document in that folder and the folders below it:

```yaml
# posts/_defaults.yml
type: post
layout: main
author: boxlang-ssg
```

Precedence, highest first:

1. the document's own front matter
2. the nearest folder's defaults, then each parent folder's, up to the site root
3. the built-in defaults (`type: page`, `layout: main` and the others in the table above)
4. layout and view front matter, which only fills keys still missing

Keys are merged one by one at the top level; a struct or list value in a document replaces the default's whole value. A `permalink` from folder defaults counts as an explicit permalink. A defaults file that does not parse, or one that is not a mapping, fails the build naming the file, and so do two defaults files in the same folder. Defaults files are never rendered (only a `passthru` folder would copy one).

## Creating documents

```sh
boxlang module:ssg new My First Post
boxlang module:ssg new About this site --type page
boxlang module:ssg new Work in progress --draft --dir drafts
```

The words after `new` are joined with single spaces to make the title, so quotes are not needed. The file is `<dir>/<slugified title>.md` under the site root (`--source` is honoured); its folder is created if needed. It starts with:

```markdown
---
title: "My First Post"
type: post
date: 2026-11-29
---
```

`date` is today, and `--draft` adds `published: false`. Runs of whitespace in the title, line breaks included, become single spaces. The title is written as a quoted YAML string, so `:` and `#` are safe. `new` prints the path it created, relative to the site root. It refuses, with exit code 1, when no title is given, when the title produces no usable file name (the slug keeps only `a-z`, `0-9` and `-`, so a title such as `!!!` or one written entirely in a non-Latin script gives an empty name), when the file already exists, or when `--dir` points outside the site root or into `outputDir`.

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

- An explicit `permalink` always wins, for every type. Ending in `/`, it writes `index.html` under it; otherwise it is the file path as written. A leading `/` is added if missing.
- Otherwise a [permalink pattern](#permalink-patterns) for the document's type, when configured, is used, except for `index` documents and the root `404` document, which keep the URLs below.
- Otherwise, a document is written to `<dir>/<name>/index.html` with the URL `/<dir>/<name>/`. `<name>` is `slug` when set, otherwise the file name.
- `index.md` or `index.bxm` in a folder is written to `<dir>/index.html` with the URL `/<dir>/`.
- `404.md` at the site root is written to `/404.html`, where static hosts look for it.
- A non-HTML `fileExt` keeps the flat form `<dir>/<name>.<ext>`.

Two documents that resolve to the same output file fail the build.

### Redirects

When a document moves, list its old URLs in `redirectFrom` and the build writes a small page at each one that sends browsers to the document:

```yaml
---
title: About
redirectFrom:
  - /about-us/
  - /company/about.html
---
```

This writes `about-us/index.html` and `company/about.html`. Each holds a `<meta http-equiv="refresh">` to the document's `prc.permalink`, a `rel="canonical"` link to it, `noindex`, and a plain link for browsers that do not follow the refresh. A single URL may be written without a list.

- An entry is a path inside the site that ends in `/` or `.html`; a leading `/` is added if missing. It is written without the `baseUrl` path; the link inside it has the path.
- An entry with a scheme, `?`, `#`, a backslash, an empty segment (`//`) or a `.` or `..` segment, or with any other ending, fails the build naming the document, and so does a value that is not text or a list of text.
- A redirect that would write a file a document already writes, that another redirect writes, or that `passthru` copies, fails the build before anything is written. File names are compared without regard to case.
- Redirect pages are not documents: they are in no collection and `list` does not print them.
- On a paginated document, `redirectFrom` redirects to the first page only.

### Permalink patterns

The `permalinks` config key maps a document `type` to a URL pattern:

```json
{
	"permalinks": {
		"post": "/:year/:month/:slug/"
	}
}
```

With this, `posts/2026-03-01-launch.md` (type `post`) is written to `2026/03/launch/index.html` with the URL `/2026/03/launch/`.

| Token | Value |
|---|---|
| `:year` | Year of the document's resolved date, 4 digits |
| `:month`, `:day` | Month and day of the resolved date, 2 digits |
| `:slug` | Front matter `slug` if set, else the file name without extension and without a `YYYY-MM-DD-` prefix |
| `:name` | File name without extension, unchanged |
| `:title` | Slugified `title`, or `:slug` when the title is empty |
| `:dir` | Folder of the source file relative to the site root, without leading or trailing `/`; empty at the root (a resulting `//` becomes `/`) |

The result follows the same rules as an explicit `permalink` (ending in `/` writes `index.html`). An explicit `permalink` in the front matter, or from folder defaults, still wins. An unknown token fails the build naming the document. A pattern applies to every document of its type except `index.md`/`index.bxm` in any folder and `404.md`/`404.bxm` at the site root: with a pattern for `page`, `index.bxm` stays at `/`, `docs/index.md` at `/docs/` and `404.md` at `/404.html`. Give such a document an explicit `permalink` to move it.

### Base URL

Set `baseUrl` when the site is not served from the root of its host, or to get absolute URLs for feeds and sitemaps:

| `baseUrl` | `pathPrefix` | `siteUrl` |
|---|---|---|
| `""` (default) | `""` | `""` |
| `"/repo"` or `"/repo/"` | `/repo` | `""` |
| `"https://example.com"` | `""` | `https://example.com` |
| `"https://user.github.io/repo/"` | `/repo` | `https://user.github.io/repo` |

`pathPrefix` and `siteUrl` are also readable as `config.pathPrefix` and `config.siteUrl`, unless `ssg-config.json` defines keys with those names (see [Configuration](#configuration)). `pathPrefix` is put in front of every `prc.permalink`, every pagination `href`, and the `permalink` of every document in `collections`; `prc.outFile` is not changed, so the files are written to the same place. `prc.absoluteUrl` is `siteUrl` plus the page's path when `siteUrl` is set.

URLs you write by hand in templates need the prefix too. Use the helpers, callable from any template, view, layout or `applicationHelper.bxm` function:

| Helper | With `baseUrl` `https://user.github.io/repo/` | With `baseUrl` `""` |
|---|---|---|
| `relUrl( "/assets/site.css" )` | `/repo/assets/site.css` | `/assets/site.css` |
| `absUrl( "/feed.xml" )` | `https://user.github.io/repo/feed.xml` | `/feed.xml` |
| `assetUrl( "/assets/site.css" )` | `/repo/assets/site.css?v=3f2a9c01be` | `/assets/site.css?v=3f2a9c01be` |

A path without a leading `/` gets one. An argument that already has a scheme (`https:`, `mailto:` and so on) or starts with `//` or `#` is returned unchanged by both. `absUrl` returns the same as `relUrl` when `baseUrl` has no scheme and host. A function named `relUrl`, `absUrl` or `assetUrl` in your `applicationHelper.bxm` replaces the built-in one.

`assetUrl` is `relUrl` plus `?v=` and the first 10 hex characters of the file's SHA-256, so the URL changes whenever the file does and browsers can cache it for a long time. The path is relative to the site root. When no such file exists there, the result is the same as `relUrl`.

`prc.permalink`, pagination `href`s and the permalinks in `collections` already include the prefix, so use them as they are: `relUrl( prc.permalink )` adds the prefix a second time (`/repo/repo/about/`).

`serve` ignores `baseUrl` (see the notes under [Commands and flags](#commands-and-flags)).

## Collections and data

| Collection | Contents |
|---|---|
| `collections.all` | Every document in the build |
| `collections.<type>` | Documents of that `type`, for example `collections.post` and `collections.page`. The key is lower-case. |
| `collections.post` | Sorted newest first by date |
| `collections.tags` | Every tag, once, in its original spelling, sorted case-insensitively |
| `collections.byTag[ slug ]` | Documents with that tag, newest first, keyed by `slugify( tag )` |
| `collections.taxonomies.<name>.terms` | For each key listed in the `taxonomies` config key: every value of that front matter key, once, in its original spelling, sorted case-insensitively |
| `collections.taxonomies.<name>.byTerm[ slug ]` | Documents with that value, newest first, keyed by `slugify( term )` |
| `collections.global` | The data files in `_data/`, nested by folder: `_data/nav/main.json` is `collections.global.nav.main` |

Drafts (unless `--drafts`), documents with `excludeFromCollections: true`, and the template of a paginated document are not in any collection. The pages that pagination generates are.

Pagination over `collections.tags` (or a taxonomy's `terms`) produces exactly one page per tag in the final `collections.tags` (or term in the final `terms`), including tags carried by paginated documents and tags that arrive through pagination data itself (the struct values merged into each page with `size: 1`). For those, the paginated templates are expanded a second time; if the pages of that second expansion add yet more terms, the build prints a warning naming the template and the terms that have no page.

### Taxonomies

`tags` is built in. To group documents by other front matter keys, list them in `ssg-config.json`:

```json
{
	"taxonomies": [ "categories" ]
}
```

A document with `categories: [ Guides, News ]`, or `categories: Guides`, then appears in `collections.taxonomies.categories.byTerm.guides`. A single value is one term and a list gives one term per entry; an empty value gives none, and entries that are empty or are themselves lists or mappings are skipped. When the first entry of the list is itself a list, that inner list is used instead (`[ [ Guides, News ] ]` reads as `[ Guides, News ]`). `tags` follow the same rules, except that for `tags` this inner-list case is handled only in a document's own front matter, not in folder defaults. `collections.taxonomies` always exists, empty when nothing is configured. Listing `tags` is allowed and gives the same terms as `collections.tags`. A page per term:

```html
<!---
title: Categories
permalink: /category/{{category}}/
pagination:
  alias: category
  data: collections.taxonomies.categories.terms
--->
```

### Data files

Every `.json`, `.yml`, `.yaml` and `.csv` file under `_data/` is loaded into `collections.global`, keyed by folder and file name without extension. Other files are ignored.

- JSON and YAML files hold any value. An empty YAML file is an empty struct.
- A CSV file becomes an array of structs: the first row is the header, each further row a struct keyed by the header names, with every value a string. Quoted fields may contain commas, line breaks and doubled quotes (`""`). Blank lines at the end are ignored; a row with a different number of fields than the header fails the build.
- A `.yml`, `.yaml` or `.csv` file with the same key as a `.json` file, such as `_data/team.json` and `_data/team.yml`, is skipped: the JSON file is used and the build prints a warning naming both.
- Two `.yml`, `.yaml` or `.csv` files with the same key, such as `_data/team.yml` and `_data/team.csv`, fail the build naming both, as does a file that does not parse.
- Two `.json` files with the same key, such as `_data/team.json` and `_data/team.backup.json` (the key is the file name up to its first `.`), are both loaded and the one listed later by the file system wins, as in 1.0.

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

Link to a tag page with the same slug: `<a href="#relUrl( '/tag/' & slugify( tag ) & '/' )#">#tag#</a>`.

## Configuration

`ssg-config.json` in the site root is merged over the defaults, so every key is optional and the file itself may be absent.

```json
{
	"outputDir": "_site",
	"passthru": [],
	"ignore": [],
	"minify": false,
	"tidyHtml": false,
	"baseUrl": "",
	"permalinks": {},
	"taxonomies": [],
	"gitDates": true
}
```

| Key | Default | Meaning |
|---|---|---|
| `outputDir` | `"_site"` | Build output folder. It is deleted on every build, so it must be inside the site root and not the site root itself. |
| `passthru` | `[]` | Files or folders, relative to the site root, copied into `outputDir` unchanged. An entry that does not exist fails the build. |
| `ignore` | `[]` | Folders, relative to the site root, to leave out of the build. |
| `minify` | `false` | Removes blank lines from HTML output. |
| `tidyHtml` | `false` | Reformats HTML output with jsoup. |
| `baseUrl` | `""` | Public URL of the site (`https://example.com/`, `https://user.github.io/repo/`) or a path prefix (`/repo`). It must start with `http://`, `https://` or a single `/` (not `//`), and contain no `?` or `#`. See [Base URL](#base-url). |
| `permalinks` | `{}` | Permalink pattern per document type, for example `{ "post": "/:year/:month/:slug/" }`. See [Permalink patterns](#permalink-patterns). |
| `taxonomies` | `[]` | Front matter keys to group documents by, besides `tags`. See [Taxonomies](#taxonomies). |
| `gitDates` | `true` | Takes file dates from git history when the site is in a repository. See [Dates from git](#dates-from-git). |

`minify` and `tidyHtml` apply to HTML output only. Invalid JSON, or a value of the wrong type for one of these keys, fails the build with a message naming the key.

Any other key is kept and can be read in templates through `config`, for example `config.site.title` in the starter.

Reserved names:

- `siteRoot`, `outputPath` and `__ssg` are set by the generator and overwrite a key of the same name in the file.
- `siteUrl` and `pathPrefix`: when the file does not define them, `config.siteUrl` and `config.pathPrefix` hold the values derived from `baseUrl`. When it does, they are kept exactly as written, whatever `baseUrl` is; links, `relUrl()`, `absUrl()` and `prc.absoluteUrl` still use the values derived from `baseUrl`.
- Collection names: `collections.all`, `collections.tags`, `collections.byTag` and `collections.global` are built in. A document whose `type` is `all`, `tags`, `byTag` or `global` (in any case) fails the build naming the document.
- `taxonomies` as a document type: with no `taxonomies` configured, `collections.taxonomies` is the collection of documents of that type, as in 1.0. With `taxonomies` configured, a document of type `taxonomies` fails the build naming the document.

### Feed and sitemap

The starter's `feed.bxm` writes an Atom feed of `collections.post`, newest first, to `/feed.xml`, and the layout links it with `<link rel="alternate" type="application/atom+xml">`. `sitemap.bxm` writes `/sitemap.xml` with one entry per HTML page in `collections.all`, leaving out `404.html`. Both use `layout: none` and `excludeFromCollections: true`. Their entries link to each document's `absoluteUrl`; the feed's own `rel="self"` link is its `prc.absoluteUrl`, and its site link and `<id>` come from `absUrl( '/' )`.

Set `baseUrl` to the site's public URL before publishing. With the default empty `baseUrl`, the links in the feed and sitemap are root-relative paths such as `/posts/hello-world/`, which feed readers and search engines do not accept.

### llms.txt and robots.txt

The starter's `llms.bxm` writes `/llms.txt`: the site title and description from `config.site`, then one line per HTML page in `collections.all`, `- [title](absoluteUrl): description`. It leaves out `404.html` and the later pages of a paginated list, and shows the URL for a page without a title. `robots.bxm` writes `/robots.txt`, which allows every crawler and, when `baseUrl` has a scheme and host, names the sitemap. Both are ordinary templates with `layout: none`; edit or delete them.

## Checking links

```sh
boxlang module:ssg check
```

`check` builds the site into `outputDir` exactly as `build` does, then reads every `.html` file it wrote and looks at `href` on `a` and `link` elements and `src` on `img`, `script`, `source`, `iframe`, `video` and `audio`. Each internal URL must lead to a file the build wrote: the file itself, or `index.html` in the folder it names. Relative URLs are resolved against the page they are on, a query string or `#fragment` is ignored, and `%20` and other escapes are decoded first.

```
index.html: broken link /missing/
Found 1 broken link(s)
```

- URLs with a scheme (`https:`, `mailto:` and so on), and those starting with `//`, `#` or `?`, are not checked.
- With a `baseUrl` path, an internal URL must start with that path; one that does not is reported.
- Whether a `#fragment` exists on the target page is not checked.
- Exit code 0 when every link resolves (`Checked <n> links in <m> pages`), 2 when the build fails or a link is broken.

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
- `tests/smoke.sh` runs the specs, judges them by "Final Stats", then runs the CLI end to end (`help`, `init`, `build`, `list`, `new`, a broken build, `clean`) against the working copy. It exits non-zero if anything failed. CI runs it on every push and pull request.
- `boxlang module:ssg` loads modules from `./boxlang_modules/` of the current folder, so to try the working copy on a site, link the repository into the site's `boxlang_modules/` as `ssg`. `tests/smoke.sh` shows how.
- A module installed globally (under `~/.boxlang/modules/`, the BoxLang home) takes priority over one of the same name in `./boxlang_modules/`, so an installed boxlang-ssg would shadow the working copy. `tests/smoke.sh` therefore runs the CLI under its own empty `BOXLANG_HOME`; do the same when trying the working copy by hand on a machine that has the module installed.

## License

MIT. See [LICENSE](LICENSE).
