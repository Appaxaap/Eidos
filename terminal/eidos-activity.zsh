# Tells Eidos when a command starts and ends, so a long one shows in the notch.
# Add to ~/.zshrc:  source ~/.config/quickshell/eidos/terminal/eidos-activity.zsh
if [[ -o interactive ]] && (( $+commands[qs] )); then
    __eidos_job_start() {
        __eidos_job="$$-$(date +%s%N)"
        local -a words=(${(z)1})     # an array, so one word is not cut short
        qs -p ~/.config/quickshell/eidos ipc call notch jobStart "$__eidos_job" "${words[1,4]}" &>/dev/null &!
    }
    __eidos_job_end() {
        local result=$?
        [[ -n "$__eidos_job" ]] || return
        qs -p ~/.config/quickshell/eidos ipc call notch jobEnd "$__eidos_job" "$result" &>/dev/null &!
        unset __eidos_job
    }
    autoload -Uz add-zsh-hook
    add-zsh-hook preexec __eidos_job_start
    add-zsh-hook precmd __eidos_job_end
fi
