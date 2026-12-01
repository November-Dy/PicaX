#!/usr/bin/env bash
set -euo pipefail

SOURCE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PARENT_DIR="$(dirname "$SOURCE_DIR")"
PROJECT_NAME="$(basename "$SOURCE_DIR")"
OUTPUT="$PARENT_DIR/${PROJECT_NAME}-source-$(date +%Y%m%d-%H%M%S).zip"

for command_name in zip unzip; do
    if ! command -v "$command_name" >/dev/null 2>&1; then
        printf '缺少命令：%s\n' "$command_name" >&2
        exit 1
    fi
done

if [[ -e "$OUTPUT" ]]; then
    printf '输出文件已存在，为避免覆盖已停止：%s\n' "$OUTPUT" >&2
    exit 1
fi

(
    cd "$PARENT_DIR"
    zip -q -r "$OUTPUT" "$PROJECT_NAME" \
        -x "$PROJECT_NAME/.git" \
           "$PROJECT_NAME/.git/*" \
           "*/.DS_Store" \
           "*/xcuserdata/*" \
           "*.xcuserstate" \
           "*/DerivedData/*" \
           "*/.build/*" \
           "$PROJECT_NAME/build/*" \
           "$PROJECT_NAME/Build/*"
)

unzip -tq "$OUTPUT"
printf '源码打包并校验完成：\n%s\n' "$OUTPUT"
