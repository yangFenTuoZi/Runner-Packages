ABI=%%%ABI%%%
DEV_ABI=$(getprop ro.product.cpu.abi)
if [ "$ABI" != "$DEV_ABI" ]; then
    echo "Not supported abi: $DEV_ABI"
    exit 1
fi
