#!/bin/bash

# 配置变量
USERNAME="274173368@qq.com" # 替换为你的 Docker Hub 用户名
PASSWORD="Wu83609045"       # 替换为你的密码，或使用个人访问令牌 (PAT)
NAMESPACE="shindouhiro"     # 通常为用户名或组织名
REPO_NAME="dailyelegance"   # 仓库名称（2-255字符，小写字母、数字、-、_）
IS_PRIVATE="false"          # true 为私有，false 为公开
DESCRIPTION=""              # 简短描述，最多 100 字符

# 检查依赖
if ! command -v curl &>/dev/null || ! command -v jq &>/dev/null; then
  echo "错误：需要安装 curl 和 jq"
  echo "安装命令（Ubuntu/Debian）：sudo apt install curl jq"
  exit 1
fi

# 步骤 1：获取 JWT 令牌
echo "获取 JWT 令牌..."
TOKEN=$(curl -s -H "Content-Type: application/json" -X POST -d "{\"username\": \"$USERNAME\", \"password\": \"$PASSWORD\"}" https://hub.docker.com/v2/users/login/ | jq -r .token)

if [ -z "$TOKEN" ] || [ "$TOKEN" == "null" ]; then
  echo "错误：无法获取 JWT 令牌，请检查用户名和密码"
  exit 1
fi
echo "JWT 令牌获取成功"

# 步骤 2：创建仓库
echo "创建仓库 $NAMESPACE/$REPO_NAME..."
RESPONSE=$(curl -s -o response.json -w "%{http_code}" -H "Authorization: JWT $TOKEN" -H "Content-Type: application/json" -X POST -d "{\"name\": \"$REPO_NAME\", \"namespace\": \"$NAMESPACE\", \"description\": \"$DESCRIPTION\", \"is_private\": $IS_PRIVATE}" https://hub.docker.com/v2/repositories/)

# 检查响应状态码
if [ "$RESPONSE" -eq 201 ]; then
  echo "成功：仓库 $NAMESPACE/$REPO_NAME 创建完成"
  cat response.json
elif [ "$RESPONSE" -eq 400 ]; then
  echo "错误：请求参数错误，可能仓库名不符合规则（2-255字符，小写字母、数字、-、_）"
  cat response.json
  exit 1
elif [ "$RESPONSE" -eq 403 ]; then
  echo "错误：无权限创建仓库，可能私有仓库配额已满或账户无权限"
  cat response.json
  exit 1
else
  echo "错误：创建失败，状态码 $RESPONSE"
  cat response.json
  exit 1
fi

# 清理临时文件
rm -f response.json

# 步骤 3：验证仓库（可选）
echo "验证仓库是否存在..."
curl -s -H "Authorization: JWT $TOKEN" "https://hub.docker.com/v2/repositories/$NAMESPACE/$REPO_NAME/" | jq .
if [ $? -eq 0 ]; then
  echo "验证成功：仓库 $NAMESPACE/$REPO_NAME 已存在"
else
  echo "验证失败：无法确认仓库状态"
fi
