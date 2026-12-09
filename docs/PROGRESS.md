# Show your app's progress in Eidos

Any program can put a task in the notch, the island or the bar. There is nothing to link against: it is one line of JSON, so it works from Rust, Tauri, Python, Go, Node or a shell script.

What it looks like:

- **Notch and island:** a small ring beside the clock (two rings for two tasks, `+1` after that). Rest the mouse on it, or click it, and a card opens with the name, details and a bar.
- **Bar:** an icon, a thin bar and a percent at the right. Click it to open the card.
- A task that is done shows **Done** for a moment and goes away. A task that has not been updated for two minutes is dropped, so a crashed program never leaves one behind.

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

**Rust** (standard library only)

```rust
use std::{io::Write, os::unix::net::UnixStream};

fn progress(id: &str, title: &str, value: f64) {
    let path = format!("{}/eidos-progress.sock", std::env::var("XDG_RUNTIME_DIR").unwrap());
    if let Ok(mut s) = UnixStream::connect(path) {
        let _ = writeln!(s, r#"{{"id":"{id}","title":"{title}","value":{value}}}"#);
    }
}
```

**Tauri:** call the function above from a command, or run `eidos-progress` with the shell plugin. Nothing is needed if Eidos is not installed: the connect fails and you ignore it.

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
