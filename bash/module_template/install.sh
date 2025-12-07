ABI=%%%ABI%%%
DEV_ABI=$(getprop ro.product.cpu.abi)
if [ "$ABI" != "$DEV_ABI" ]; then
    echo "Not supported abi: $DEV_ABI"
    exit 1
fi

SHELL_FILE="/data/local/tmp/runner/usr/etc/shells"
BASH_PATH="/data/local/tmp/runner/usr/bin/bash"
grep -qxF "$BASH_PATH" "$SHELL_FILE" || echo "$BASH_PATH" >> "$SHELL_FILE"
