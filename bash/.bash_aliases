#Display all this file
alias aliases="grep -v '^#' ~/.bash_aliases | grep -v '^$'"
#CD
alias app_ws="cd ~/ws/gitlab_xlim/remix_ws"
alias wspro="cd ~/ws/gitlab_xlim"
alias wsper="cd ~/ws/github_perso"
alias lgit="lazygit"
#Apptainer
alias appr="apptainer run --nv --bind ./home:/home/apptainer -B ~/ws/rosbags:/rosbags"
alias appstart="apptainer instance start --bind ./home:/home/apptainer"
alias appstop="apptainer instance stop"
#terminator tmux
alias ttmux="tmux new-session -A -s main"
#Docker
alias dc="docker compose"
# better cat
alias cat="batcat --style=plain"
# EZA : Le remplaçant moderne de ls
if command -v eza &> /dev/null; then
    alias ls="eza --icons --git"
    alias ll="eza --icons --git -la"
    alias lt="eza --icons --git --tree --level=2" # Affiche un arbre de dossiers
fi
# lnav for ros
alias rlog="lnav ~/.ros/log/latest/"
# nvim
alias nv="nvim"
alias kl="app_ws && appr bs.sif"
