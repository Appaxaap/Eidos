pragma Singleton
import Quickshell

// Opens apps through systemd: each gets its own place, so it is not counted or
// killed as part of Eidos, and none of Eidos's memory settings reach it.
Singleton {
    function run(command, directory) {
        const options = ["systemd-run", "--user", "--collect", "--quiet", "--expand-environment=no", "--slice=app.slice", "--property=ExitType=cgroup"]
        if (directory) options.push("--working-directory=" + directory)
        Quickshell.execDetached(options.concat(["--"], Array.from(command)))
    }
    function app(entry) { run(entry.command, entry.workingDirectory) }
}
