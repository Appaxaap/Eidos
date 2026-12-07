# Eidos terminal
if status is-interactive
    command -q starship; and starship init fish | source
    command -q direnv; and direnv hook fish | source
    command -q zoxide; and zoxide init fish --cmd cd | source
    command -q eza; and alias ls 'eza --icons --group-directories-first -1'

    # Git
    abbr lg lazygit
    abbr gd 'git diff'
    abbr ga 'git add .'
    abbr gc 'git commit -am'
    abbr gl 'git log'
    abbr gs 'git status'
    abbr gst 'git stash'
    abbr gsp 'git stash pop'
    abbr gp 'git push'
    abbr gpl 'git pull'
    abbr gsw 'git switch'
    abbr gsm 'git switch main'
    abbr gb 'git branch'
    abbr gbd 'git branch -d'
    abbr gco 'git checkout'
    abbr gsh 'git show'

    # Files
    abbr l ls
    abbr ll 'ls -l'
    abbr la 'ls -a'
    abbr lla 'ls -la'

    # Colours come from the terminal's own theme.
    set -g fish_color_command blue --bold
    set -g fish_color_param normal
    set -g fish_color_quote green
    set -g fish_color_error red
    set -g fish_color_comment brblack
    set -g fish_color_autosuggestion brblack
end
