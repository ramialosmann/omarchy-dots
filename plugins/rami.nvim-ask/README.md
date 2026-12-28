# Ask nvim

A centered Quickshell overlay that answers "how do I X in Neovim?" using your
own config as ground truth. Bound to `SUPER + I`.

It reads your `~/.config/nvim` (every `.lua` and `.vim`) each time you ask, so
a changed keymap is in the next answer.

The config rides in `--system-prompt`, so it is prompt-cached; follow-up turns
use `--resume` and never re-send it.

## Keys

| Key        | Does                                                      |
|------------|-----------------------------------------------------------|
| `Enter`    | Ask. With an answer on screen, asks as a **follow-up**.    |
| `Up`/`Down`| Walk previous questions.                                   |
| `Ctrl+Y`   | Copy the last answer to the clipboard.                     |
| `Ctrl+L`   | Start a fresh conversation.                                |
| `Esc`      | Stop a running answer → clear the input → close.           |

## Layout

```
manifest.json           overlay plugin, keepLoaded
NvimAsk.qml             the overlay: transcript, input, streaming, history
bin/nvim-ask-query      claude wrapper; streams NDJSON the QML parses
```

`bin/nvim-ask-query new|resume <session-uuid> <question>` emits one JSON
object per line:

```
{"t":"chunk","v":"..."}   text delta, append to the answer
{"t":"done","v":"..."}    turn finished, v is the full answer
{"t":"error","v":"..."}   human-readable failure
```

Run it straight from a terminal to debug without the overlay.

## Knobs

Environment variables read by `bin/nvim-ask-query`:

- `NVIM_ASK_MODEL`: defaults to `haiku`. Set to `sonnet` for harder questions.
- `NVIM_ASK_CONFIG_DIR`: defaults to `~/.config/nvim`.

History lives at `~/.local/state/nvim-ask/history`, one question per line.

## Requires

`claude` (logged in), `jq`, `wl-copy`.

## After editing

Saving any file here hot-reloads the plugin. If it doesn't:

    omarchy-shell shell rescanPlugins
