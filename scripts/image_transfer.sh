#!/bin/bash

# 检查参数数量
if [ "$#" -lt 2 ]; then
    echo "================================================="
    echo "❌ 错误: 参数不足！"
    echo "用法: $0 <目标机器SSH别名或地址> <镜像1> [镜像2] [镜像3] ..."
    echo "示例: $0 nas docker.io/valkey/valkey:9 ghcr.io/immich-app/postgres:14..."
    echo "================================================="
    exit 1
fi

# 获取目标机器（第一个参数）
TARGET_HOST=$1
# 移除第一个参数，剩下的全都是镜像列表
shift

echo "开始批量传输镜像到: $TARGET_HOST"

for RAW_IMAGE in "$@"; do
    # 剔除 @sha256 尾巴，防止传过去后变成 <none>
    CLEAN_IMAGE=$(echo "$RAW_IMAGE" | cut -d'@' -f1)

    echo "-------------------------------------------------"
    echo "当前处理: $CLEAN_IMAGE"
    
    echo "⬇️  正在本地 Pull..."
    if ! docker pull "$CLEAN_IMAGE"; then
        echo "❌ 拉取失败: $CLEAN_IMAGE，跳过此镜像。"
        continue
    fi

    echo "✈️  正在 Save 并传输到 $TARGET_HOST..."
    if docker save "$CLEAN_IMAGE" | ssh "$TARGET_HOST" docker load; then
        echo "✅ 传输成功: $CLEAN_IMAGE"
    else
        echo "❌ 传输失败: 请检查网络或目标机器的 Docker 状态。"
    fi
done

echo "-------------------------------------------------"
echo "所有镜像处理完毕！"
