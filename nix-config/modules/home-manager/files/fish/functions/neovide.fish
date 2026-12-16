function neovide
    command neovide --no-tabs -- $argv >/dev/null 2>/dev/null &
    disown $last_pid
end
