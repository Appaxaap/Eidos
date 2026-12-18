# Tells Eidos when a command starts and ends, so a long one shows in the notch.
if status is-interactive; and command -q qs
    function __eidos_job_start --on-event fish_preexec
        set -g __eidos_job $fish_pid-(date +%s%N)
        set -l words (string split -n ' ' -- $argv[1])
        qs -p ~/.config/quickshell/eidos ipc call notch jobStart $__eidos_job "$words[1..4]" &>/dev/null &
        disown 2>/dev/null
    end
    function __eidos_job_end --on-event fish_postexec
        set -l result $status
        set -q __eidos_job; or return
        qs -p ~/.config/quickshell/eidos ipc call notch jobEnd $__eidos_job $result &>/dev/null &
        disown 2>/dev/null
        set -e __eidos_job
    end
end
