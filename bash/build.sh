#!/bin/bash

set -e

cd $(dirname $0)

# 默认参数
DEFAULT_API_LEVEL=26
DEFAULT_NDK_HOME="$HOME/Android/Sdk/ndk-bundle"

# 从环境变量或参数获取配置
NDK_HOME="${NDK_HOME:-$DEFAULT_NDK_HOME}"
API_LEVEL="${API_LEVEL:-$DEFAULT_API_LEVEL}"

BUILD_DIR="$PWD/build"
OUTPUT_DIR="$PWD/out"
SOURCE_DIR="$PWD/source"

# 支持的ABI列表
ABIS=("arm64-v8a" "armeabi-v7a" "x86_64" "x86")

# 工具链路径
TOOLCHAIN="$NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64"

# 清理函数
clean() {
    echo "Cleaning build directories..."
    rm -rf "$BUILD_DIR" "$SOURCE_DIR" "$OUTPUT_DIR"
    make clean > /dev/null 2>&1 || true
    echo "Clean complete."
}

# 帮助信息
show_help() {
    echo "Usage: $0 [options]"
    echo "Options:"
    echo "  --clean       Clean build artifacts"
    echo "  --help        Show this help message"
    echo ""
    echo "Environment variables:"
    echo "  NDK_HOME      Path to Android NDK (default: $DEFAULT_NDK_HOME)"
    echo "  API_LEVEL     Android API level (default: $DEFAULT_API_LEVEL)"
}

# 处理参数
while [[ $# -gt 0 ]]; do
    case "$1" in
        --clean)
            clean
            exit 0
            ;;
        --help)
            show_help
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            show_help
            exit 1
            ;;
    esac
    shift
done

# 检查NDK
if [ ! -d "$NDK_HOME" ]; then
    echo "Error: NDK not found at $NDK_HOME"
    echo "Please set NDK_HOME environment variable or install the NDK"
    exit 1
fi

# 创建目录
mkdir -p "$BUILD_DIR" "$OUTPUT_DIR"

if [ ! -d $SOURCE_DIR ]; then
    git clone --depth 1 https://github.com/bminor/bash $SOURCE_DIR
    cd $SOURCE_DIR
else
    cd $SOURCE_DIR
    git fetch --depth 1
    git pull
fi

PATCH_DIR="../patches"

if [ ! -d "$PATCH_DIR" ]; then
    echo "补丁目录 $PATCH_DIR 不存在！"
    exit 1
fi

# 遍历所有 patch 文件
for patch in "$PATCH_DIR"/*.patch; do
    [ -e "$patch" ] || continue   # 如果没有 patch 文件则跳过
    echo "检查补丁: $patch ..."

    # 检查补丁是否可以应用
    if git apply --check "$patch" 2>/dev/null; then
        # 可以应用
        git apply "$patch"
        if [ $? -eq 0 ]; then
            echo "已应用: $patch"
        else
            echo "应用失败: $patch"
            exit 1
        fi
    else
        echo "已经应用或无法应用: $patch"
    fi
done


# 构建函数
build_for_abi() {
    cd $SOURCE_DIR

    local ABI="$1"
    
    echo "Building for $ABI..."

    # 设置ABI特定参数
    case "$ABI" in
        armeabi-v7a)
            HOST="armv7a-linux-androideabi"
            TARGET="arm-linux-androideabi"
            CLANG_PREFIX="armv7a-linux-androideabi"
            ;;
        arm64-v8a)
            HOST="aarch64-linux-android"
            TARGET="aarch64-linux-android"
            CLANG_PREFIX="aarch64-linux-android"
            ;;
        x86)
            HOST="i686-linux-android"
            TARGET="i686-linux-android"
            CLANG_PREFIX="i686-linux-android"
            ;;
        x86_64)
            HOST="x86_64-linux-android"
            TARGET="x86_64-linux-android"
            CLANG_PREFIX="x86_64-linux-android"
            ;;
        *)
            echo "Unsupported ABI: $ABI"
            return 1
            ;;
    esac

    # 设置编译器和标志
    local CC="$TOOLCHAIN/bin/${CLANG_PREFIX}${API_LEVEL}-clang"
    local AR="$TOOLCHAIN/bin/llvm-ar"
    local SYSROOT="$TOOLCHAIN/sysroot"
    
    export CFLAGS="-D__ANDROID_API__=$API_LEVEL --sysroot=$SYSROOT"

    # 配置
    ./configure \
        --prefix="/data/local/tmp/runner/usr" \
        --host="$HOST" \
        CC="$CC" \
        AR="$AR" \
        CFLAGS="$CFLAGS"

    # 编译和安装
    rm -rf $BUILD_DIR
    mkdir -p $BUILD_DIR/data

    make
    make DESTDIR="$BUILD_DIR/data" install
    
    # 清理中间文件
    make clean

    echo "Build for $ABI completed."

    echo "Packing module..."
    cd ..
    cp -rf module_template $BUILD_DIR/module
    cd $BUILD_DIR/data
    tar -cJvf $BUILD_DIR/module/data.tar.xz *
    cd $BUILD_DIR/module
    eval $(grep -E '^(#define\s+DEFAULT_COMPAT_LEVEL|#define\s+DISTVERSION|#define\s+RELSTATUS)' $BUILD_DIR/data/data/local/tmp/runner/usr/include/bash/version.h | awk '{print $2 "=" $3}')

    sed -i "s/%%%ABI%%%/$ABI/g" install.sh
    sed -i "s/%%%versionCode%%%/$DEFAULT_COMPAT_LEVEL/g" module.prop
    sed -i "s/%%%version%%%/$DISTVERSION-$RELSTATUS/g" module.prop

    zip $OUTPUT_DIR/bash_${DISTVERSION}-${RELSTATUS}_${ABI}.zip *
}

# 主构建过程

for ABI in "${ABIS[@]}"; do
    build_for_abi "$ABI"
done

echo
echo "All builds completed successfully!"
echo "Output binaries are in: $BUILD_DIR"