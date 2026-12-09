# Show your app's progress in Eidos

Any program can put a task in the notch, the island or the bar. There is nothing to link against: it is one line of JSON, so it works from Rust, Tauri, Python, Go, Node or a shell script.

What it looks like:

- **Notch and island:** a small ring beside the clock (two rings for two tasks, `+1` after that). Rest the mouse on it, or click it, and a card opens with the name, details and a bar.
- **Bar:** an icon, a thin bar and a percent at the right. Click it to open the card.
- A task that is done shows **Done** for a moment and goes away. A task that has not been updated for two minutes is dropped, so a crashed program never leaves one behind.

> [!NOTE]
> **This only works while Eidos is installed and running.** The progress area is part of the shell, not of your app or of Linux. If someone uses your app without Eidos, or after they uninstall it, nothing shows and nothing breaks: your app's messages are quietly ignored. Never make your app depend on it.

## Quick start (Rust)

1. **Check it works on your computer.** Run `eidos-progress demo`. Two pretend transfers should appear at the top of your screen. If the command is not found, run the Eidos installer again, or see [Install](../README.md#install).
2. **Make a project** with `cargo new transfer`. This needs no extra crates.
3. **Paste this** into `src/main.rs`. It makes a small `Progress` helper (it also handles names with quotes in them) and a fake transfer that uses it:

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

4. **Run it** with `cargo run`. A task called *Sending "photos"* counts up to 100%, shows **Done**, and goes away.
5. **Use it in your real app.** Make one `Progress` per task, call `update` whenever the numbers change (a few times a second is plenty) and `done` at the end. If your transfer fails, call `done` too, or let it go quiet: a task that is not updated for two minutes is dropped.

The helper only writes a line to a local socket. If Eidos is not running, `connect` fails, the error is ignored and your app carries on.

## The command

```bash
eidos-progress set copy --title "Sending photos" --detail "Pixel 8 · 3.2 MB/s" --percent 42 --icon download
eidos-progress set copy --percent 60        # change only what you give
eidos-progress done copy
eidos-progress remove copy                  # drop it without "Done"
eidos-progress demo                         # two pretend transfers, to see it
```

The installer links it into `~/.local/bin`. Leave out `--percent` when the total is not known and the ring and bar keep moving.

## The socket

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

## Examples

**Tauri:** put the `Progress` helper from the quick start in your `src-tauri/src` folder, make one when a transfer starts, and call `update` from the place where you already count bytes (a command, or the loop that emits events to your window):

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

You can also run the `eidos-progress` command from Tauri's shell plugin, but the helper is simpler and has no permission to configure.

**Python**

```python
import json, os, socket
def progress(id, **fields):
    with socket.socket(socket.AF_UNIX) as s:
        s.connect(os.environ["XDG_RUNTIME_DIR"] + "/eidos-progress.sock")
        s.sendall((json.dumps({"id": id, **fields}) + "\n").encode())

progress("backup", title="Backing up", value=0.3)
progress("backup", done=True)
```

**Shell**

```bash
for i in $(seq 0 10 100); do eidos-progress set job --title "Working" --percent $i; sleep 0.5; done
eidos-progress done job
```
