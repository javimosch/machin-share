# machin-share — a self-hostable file & paste drop, in one MFL binary

A private [transfer.sh](https://transfer.sh) for an SME that just needs to **drop a file
and get a link** — or paste some text and get a link. No accounts, no Node, no database
server, no object store. Files live on disk, metadata in an embedded SQLite file, and the
whole thing is **one static native binary** written in pure
[MFL](https://github.com/javimosch/machin).

```bash
./build.sh                      # -> ./machin-share   (needs machin v0.76.0+ and a C compiler)
./machin-share                  # http://localhost:48300
```

```bash
# share from the terminal
curl -F "file=@report.pdf" http://localhost:48300/upload   # 302 -> a /f/<id> link on the page
# or paste text
curl --data-urlencode "content=ssh key rotated $(date)" --data-urlencode "name=ops.txt" \
     http://localhost:48300/paste
```

…or just open the page, drop a file, and copy the link. Uploads, downloads, paste, list,
and delete — that's the whole app.

## Why this exists

machin-share is a **dogfood**: building it is what drove first-class file uploads into
the machin web framework. A browser upload is `multipart/form-data` with a **binary**
body, which a text-oriented HTTP server mangles. So this app forced machin to:

- **read requests binary-safe** — the body is kept as raw bytes (`req.body_bytes`), so a
  file with NUL bytes survives intact (a string read truncates at the first NUL);
- **parse `multipart/form-data`** — `multipart_file(req, "file")` returns the upload's
  `filename` / `ctype` / raw `data`; `multipart_field(req, "name")` reads text fields;
- **store and stream binary** — `write_file_bytes` to disk, `ok_bytes` +
  `with_header(res, "Content-Disposition", …)` to stream a download back with its name.

All of that shipped in [machin v0.76.0](https://github.com/javimosch/machin/blob/main/CHANGELOG.md)
(plus the `bytes_index`, `write_file_bytes`, and `remove` builtins). The app is ~250 lines
of MFL; the heavy lifting is in the framework now, so the *next* upload-handling app is
trivial.

## Endpoints

| Method | Path | Purpose |
|---|---|---|
| `GET` | `/` | the page: upload form, paste form, list of shares |
| `POST` | `/upload` | `multipart/form-data` with a `file` field → store, redirect home |
| `POST` | `/paste` | `content` (+ optional `name`) → store as a text file |
| `GET` | `/f/<id>` | download (`Content-Disposition: attachment`) |
| `GET` | `/v/<id>` | view inline (images/text preview in the browser) |
| `POST` | `/d/<id>` | delete a share (file + metadata) |
| `GET` | `/_health` | `{"ok":true,"service":"machin-share"}` |

## Configuration (env)

| Var | Default | Meaning |
|---|---|---|
| `MACHSHARE_PORT` | `48300` | listen port |
| `MACHSHARE_DIR` | `machshare-data` | where blobs + the SQLite metadata file live |
| `MACHSHARE_MAX_MB` | `50` | per-upload size limit |
| `MACHSHARE_TITLE` | `machin-share` | page heading (brand it for your team) |

```bash
MACHSHARE_DIR=/srv/share MACHSHARE_MAX_MB=200 MACHSHARE_PORT=8080 ./machin-share
```

## How it works

Each request runs in its own goroutine (machweb's model), so the SQLite handle is opened
per request — cheap, and WAL + a busy timeout let concurrent readers and a writer coexist.
A blob is written to `MACHSHARE_DIR/blob_<id>` (a 16-hex random id, never a client-supplied
path — no traversal); its name/type/size/kind go in the `files` table. A download reads the
blob with `read_file_bytes` and streams it with the stored content type and original
filename. Verified byte-for-byte: a 4 KB binary with NULs uploaded over `multipart/form-data`
downloads with an identical SHA-256.

## v1 scope (honest edges)

- **No auth.** Designed for a trusted network (a VPN, an office LAN) or to sit behind a
  reverse proxy that handles auth/TLS. machin has signed sessions + SSO if you want to add
  a login — see the [backend skill](https://github.com/javimosch/machin) (`machin guide
  --skill backend`).
- **Whole upload buffered in memory** (then written to disk), bounded by `MACHSHARE_MAX_MB`.
  Streaming straight to disk is the next step.
- **No expiry/TTL yet** — delete is manual (the per-row button or `POST /d/<id>`).

Built with [machin](https://github.com/javimosch/machin) · part of
[awesome-machin](https://github.com/javimosch/awesome-machin).
