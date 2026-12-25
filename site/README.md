# flutter.tradingchart.dev

The website for developers who use the tradingchart packages. The pages are
plain HTML, made from Markdown. The samples on them are small real programs.

| Folder | What is in it |
| --- | --- |
| `content/` | the pages in Markdown, and `menu.yaml` for the menu |
| `lib/samples/` | the samples; the pages show this code and link to it running |
| `static/` | style, script and logo of the site |
| `tool/` | `shots.mjs` takes the pictures, `build.dart` makes the pages |

Build it, from this folder:

```sh
flutter test                                # also writes the lists of indicators and tools
flutter build web --base-href /live/        # the running samples
node tool/shots.mjs                         # the pictures, about two minutes
dart run tool/build.dart                    # the pages, into build/site
```

You need Flutter, Node 22, Google Chrome and `cwebp`. After a change in the
text only the last command is needed. It stops when a link, a class name or a
picture is missing. `node tool/shots.mjs watchlist` takes only the pictures
whose name starts with `watchlist`.

`sh tool/deploy.sh` does all of this and puts the site online.
