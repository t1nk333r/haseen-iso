# fix for screen readers
if grep -Fqa 'accessibility=' /proc/cmdline &> /dev/null; then
    setopt SINGLE_LINE_ZLE
fi

~/.automated_script.sh

# haseen: start the installer on the first console only.
if [[ $(tty) == /dev/tty1 ]]; then
    ~/haseen-start.sh
fi
