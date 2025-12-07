if $PURGE; then
    rm -f $HOME/.bash_history $HOME/.bashrc $PREFIX/etc/bash.bashrc
fi

SHELL_FILE="/data/local/tmp/runner/usr/etc/shells"
BASH_PATH="/data/local/tmp/runner/usr/bin/bash"

sed -i "\|$BASH_PATH|d" "$SHELL_FILE"
