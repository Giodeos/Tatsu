function fish_greeting
    if test "$TERM" = "xterm-kitty"
        sleep 0.3; ryufetch
    else
        fastfetch
    end
end
