# Show your app's progress in Eidos

Any program can put a task in the notch, the island or the bar, in any language.

What it looks like:

- **Notch and island:** a small ring beside the clock (two rings for two tasks, `+1` after that). Rest the mouse on it, or click it, and a card opens with the name, details and a bar.
- **Bar:** an icon, a thin bar and a percent at the right. Click it to open the card.
- A task that is done shows **Done** for a moment and goes away. A task that has not been updated for two minutes is dropped, so a crashed program never leaves one behind.

> [!NOTE]
> **This only works while Eidos is installed and running.** The progress area is part of the shell, not of your app or of Linux. If someone uses your app without Eidos, or after they uninstall it, nothing shows and nothing breaks: your app's messages are quietly ignored. Never make your app depend on it.

## The standard way (recommended)

Apps on Linux already have a standard way to show progress on a dock or taskbar: the **Unity launcher signal** (`com.canonical.Unity.LauncherEntry`). Eidos listens to it, so:

- **Add it once and it works everywhere:** Eidos, KDE's taskbar, the GNOME dock and others. Your users do not need Eidos.
- **Apps that already send it** (many browsers and file managers show download progress this way) appear in Eidos with no work from their developers.

Your app needs a `.desktop` file (the entry that makes it appear in an app menu). The signal names the app by it, for example `application://myapp.desktop`. Send `progress` (0 to 1) and `progress-visible` (`true` while working, `false` when finished):

**Ready-made in some toolkits**

- **Electron:** `win.setProgressBar(0.3)`, and `win.setProgressBar(-1)` to hide it.
- **Tauri:** `window.set_progress_bar(...)` from the window API.
- **Qt and KDE apps, GTK apps:** their launcher or taskbar progress features use the same signal.

**Shell**

```bash
gdbus emit --session --object-path /com/canonical/unity/launcherentry/1 \
  --signal com.canonical.Unity.LauncherEntry.Update \
  "application://myapp.desktop" "{'progress': <0.3>, 'progress-visible': <true>}"
gdbus emit --session --object-path /com/canonical/unity/launcherentry/1 \
  --signal com.canonical.Unity.LauncherEntry.Update \
  "application://myapp.desktop" "{'progress-visible': <false>}"
```

**Python**

```python
import gi
from gi.repository import Gio, GLib

bus = Gio.bus_get_sync(Gio.BusType.SESSION)

def launcher_progress(app, value=None):
    """value 0 to 1 shows progress; None hides it (finished)."""
    props = {"progress-visible": GLib.Variant("b", value is not None)}
    if value is not None:
        props["progress"] = GLib.Variant("d", value)
    bus.emit_signal(None, "/com/canonical/unity/launcherentry/1",
                    "com.canonical.Unity.LauncherEntry", "Update",
                    GLib.Variant("(sa{sv})", (f"application://{app}.desktop", props)))

launcher_progress("myapp", 0.3)
launcher_progress("myapp", None)
```

Any language with a D-Bus library can send this (Rust: `zbus`, Go: `godbus`, C and C++: `GDBus` or `sd-bus`, Node: `dbus-next`, Java: `dbus-java`). It is one signal on the session bus.

The signal has no title or details line, so Eidos shows your app's name from its `.desktop` file.

> [!NOTE]
> **This shows in Eidos while Eidos is running.** Without Eidos your signal is ignored by it, but any dock or taskbar that supports the standard still shows it. If someone uninstalls Eidos, your app keeps working normally.

## The simple way: the `eidos-progress` command

If you want a custom **title and detail line** (a speed, a file name), or you do not want to use D-Bus, Eidos has its own small channel. It works only in Eidos, and quietly does nothing without it, so use it as an extra, not as your only way.

It works in any language: run the command, or write one line of JSON to a socket. Try it first with `eidos-progress demo`: two pretend transfers should appear at the top of your screen. If the command is not found, run the Eidos installer again, or see [Install](../README.md#install).

Call it when the numbers change (a few times a second is plenty) and once more with `done` at the end. A task that is not updated for two minutes is dropped, so a crashed app never leaves one behind.

### The command

```bash
eidos-progress set copy --title "Sending photos" --detail "Pixel 8 · 3.2 MB/s" --percent 42 --icon download
eidos-progress set copy --percent 60        # change only what you give
eidos-progress done copy
eidos-progress remove copy                  # drop it without "Done"
eidos-progress demo                         # two pretend transfers, to see it
```

The installer links it into `~/.local/bin`. Leave out `--percent` when the total is not known and the ring and bar keep moving.

### The socket

Write one JSON object per line to the Unix socket `$XDG_RUNTIME_DIR/eidos-progress.sock`. Only your user can write to it.

| Field | Meaning |
|---|---|
| `id` | **Required.** Your name for the task. Using it again changes the same task. |
| `title` | The name shown. |
| `detail` | A second line, such as a speed or file name. |
| `value` | 0 to 1. `null` means the total is not known. Leave it out to keep the last one. |
| `icon` | An icon name from [`ui/Icons.js`](../ui/Icons.js), such as `download`, `arrow_upward`, `save`, `copy`. |
| `done` | `true` finishes the task. |
| `remove` | `true` drops it at once. |

Text is shown as plain text and cut to a safe length.

### Examples

Each example sends the same two messages: a task at 30%, then done. Names with quotes or backslashes need escaping, so use your language's JSON library where it has one.

**Shell**

```bash
for i in $(seq 0 10 100); do eidos-progress set job --title "Working" --percent $i; sleep 0.5; done
eidos-progress done job
```

**Python**

```python
import json, os, socket

def progress(id, **fields):
    try:
        with socket.socket(socket.AF_UNIX) as s:
            s.connect(os.environ["XDG_RUNTIME_DIR"] + "/eidos-progress.sock")
            s.sendall((json.dumps({"id": id, **fields}) + "\n").encode())
    except OSError:
        pass  # Eidos is not running

progress("backup", title="Backing up", value=0.3)
progress("backup", done=True)
```

**Node.js / Electron**

```js
const net = require("net");

function progress(id, fields = {}) {
  const path = `${process.env.XDG_RUNTIME_DIR}/eidos-progress.sock`;
  const socket = net.createConnection(path);
  socket.on("error", () => {});               // Eidos not running: ignore
  socket.end(JSON.stringify({ id, ...fields }) + "\n");
}

progress("backup", { title: "Backing up", detail: "12 of 40 files", value: 0.3 });
progress("backup", { done: true });
```

**Go**

```go
package main

import (
	"encoding/json"
	"net"
	"os"
)

func progress(id string, fields map[string]any) {
	fields["id"] = id
	conn, err := net.Dial("unix", os.Getenv("XDG_RUNTIME_DIR")+"/eidos-progress.sock")
	if err != nil {
		return // Eidos not running: ignore
	}
	defer conn.Close()
	json.NewEncoder(conn).Encode(fields) // adds the newline
}

func main() {
	progress("backup", map[string]any{"title": "Backing up", "detail": "12 of 40 files", "value": 0.3})
	progress("backup", map[string]any{"done": true})
}
```

**C** (C++ and Qt can use the same calls, or `QLocalSocket`)

```c
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

/* `json` is one object on one line, for example {"id":"backup","value":0.3} */
static void progress(const char *json) {
    const char *dir = getenv("XDG_RUNTIME_DIR");
    if (!dir) return;
    struct sockaddr_un addr = { .sun_family = AF_UNIX };
    snprintf(addr.sun_path, sizeof addr.sun_path, "%s/eidos-progress.sock", dir);
    int fd = socket(AF_UNIX, SOCK_STREAM, 0);
    if (fd < 0) return;
    if (connect(fd, (struct sockaddr *)&addr, sizeof addr) == 0) {
        dprintf(fd, "%s\n", json);
    }
    close(fd);                               /* Eidos not running: nothing happens */
}

int main(void) {
    progress("{\"id\":\"backup\",\"title\":\"Backing up\",\"value\":0.3}");
    progress("{\"id\":\"backup\",\"done\":true}");
    return 0;
}
```

**Rust** (standard library only). It also handles names with quotes in them. Make a project with `cargo new transfer`, paste this into `src/main.rs` and run `cargo run`:

```rust
use std::{env, io::Write, os::unix::net::UnixStream, thread, time::Duration};

/// One update for the Eidos bar. Does nothing if Eidos is not running.
struct Progress {
    id: String,
}

impl Progress {
    fn new(id: &str) -> Self {
        Progress { id: id.to_string() }
    }

    /// `value` is 0.0 to 1.0, or None when the total is not known.
    fn update(&self, title: &str, detail: &str, value: Option<f64>) {
        let value = value.map_or("null".to_string(), |v| v.clamp(0.0, 1.0).to_string());
        self.send(format!(
            r#"{{"id":{},"title":{},"detail":{},"value":{},"icon":"download"}}"#,
            quote(&self.id), quote(title), quote(detail), value
        ));
    }

    fn done(&self) {
        self.send(format!(r#"{{"id":{},"done":true}}"#, quote(&self.id)));
    }

    fn send(&self, line: String) {
        let Ok(dir) = env::var("XDG_RUNTIME_DIR") else { return };
        if let Ok(mut socket) = UnixStream::connect(format!("{dir}/eidos-progress.sock")) {
            let _ = writeln!(socket, "{line}");
        }
    }
}

/// Wraps text in quotes and escapes it, so names with quotes or backslashes are safe.
fn quote(text: &str) -> String {
    let mut out = String::from("\"");
    for c in text.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out.push('"');
    out
}

fn main() {
    let progress = Progress::new("send-photos");
    for step in 0..=10 {
        progress.update("Sending \"photos\"", &format!("{step} of 10 files"), Some(step as f64 / 10.0));
        thread::sleep(Duration::from_millis(100));
    }
    progress.done();
}
```

**Tauri:** put the Rust helper above in your `src-tauri/src` folder, make one when a transfer starts, and call `update` where you already count bytes:

```rust
#[tauri::command]
async fn send(files: Vec<String>) {
    let progress = Progress::new("send");
    for (i, file) in files.iter().enumerate() {
        // ... send the file ...
        progress.update("Sending files", file, Some((i + 1) as f64 / files.len() as f64));
    }
    progress.done();
}
```

**Any other language** (Java, Kotlin, Dart and Flutter, Ruby, PHP, Lua...): run the command, for example `Runtime.exec(...)`, `Process.run(...)` or `system(...)`:

```text
eidos-progress set backup --title "Backing up" --percent 30
```

or open a Unix socket to `$XDG_RUNTIME_DIR/eidos-progress.sock` and write one JSON line, as in the examples above.
