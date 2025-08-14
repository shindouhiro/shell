#!/bin/bash

# 脚本功能：通过 Docker Hub API 创建仓库
# 依赖：curl、jq

# 配置变量
NAMESPACE="shindouhiro"            # 固定为你的命名空间
USERNAME="${DOCKERHUB_USERNAME:-}" # 从环境变量读取
PASSWORD="${DOCKERHUB_PASSWORD:-}" # 从环境变量读取

# 检查环境变量
if [ -z "$USERNAME" ] || [ -z "$PASSWORD" ]; then
  echo "错误：请设置环境变量 DOCKERHUB_USERNAME 和 DOCKERHUB_PASSWORD"
  echo "示例：export DOCKERHUB_USERNAME='你的用户名' DOCKERHUB_PASSWORD='你的密码或PAT'"
  exit 1
fi

# 检查依赖
if ! command -v curl &>/dev/null || ! command -v jq &>/dev/null; then
  echo "错误：需要安装 curl 和 jq"
  echo "安装命令（Ubuntu/Debian）：sudo apt install curl jq"
  exit 1
fi

# 输入参数
echo "请输入仓库名称（2-255字符，小写字母、数字、-、_）："
read REPO_NAME
if [ -z "$REPO_NAME" ]; then
  echo "错误：仓库名称不能为空"
  exit 1
fi

echo "请输入仓库描述（可选，最多 100 字符）："
read DESCRIPTION

echo "仓库是否私有？（y/n，默认为公开）："
read IS_PRIVATE
if [ "$IS_PRIVATE" = "y" ] || [ "$IS_PRIVATE" = "Y" ]; then
  IS_PRIVATE="true"
else
  IS_PRIVATE="false"
fi

# 步骤 1：获取 JWT 令牌
echo "获取 JWT 令牌..."
TOKEN=$(curl -s -H "Content-Type: application/json" -X POST -d "{\"username\": \"$USERNAME\", \"password\": \"$PASSWORD\"}" https://hub.docker.com/v2/users/login/ | jq -r .token)

if [ -z "$TOKEN" ] || [ "$TOKEN" == "null" ]; then
  echo "错误：无法获取 JWT 令牌，请检查 DOCKERHUB_USERNAME 和 DOCKERHUB_PASSWORD"
  exit 1
fi
echo "JWT 令牌获取成功"

# 步骤 2：创建仓库
echo "创建仓库 $NAMESPACE/$REPO_NAME..."
RESPONSE=$(curl -s -o response.json -w "%{http_code}" -H "Authorization: JWT $TOKEN" -H "Content-Type: application/json" -X POST -d "{\"name\": \"$REPO_NAME\", \"namespace\": \"$NAMESPACE\", \"description\": \"$DESCRIPTION\", \"is_private\": $IS_PRIVATE}" https://hub.docker.com/v2/repositories/)

# 检查响应状态码
if [ "$RESPONSE" -eq 201 ]; then
  echo "成功：仓库 $NAMESPACE/$REPO_NAME 创建完成"
  cat response.json | jq .
elif [ "$RESPONSE" -eq 400 ]; then
  echo "错误：请求参数错误，可能仓库名不符合规则（2-255字符，小写字母、数字、-、_）或已存在"
  cat response.json | jq .
  exit 1
elif [ "$RESPONSE" -eq 403 ]; then
  echo "错误：无权限创建仓库，可能私有仓库配额已满或账户无权限"
  echo "请检查 Docker Hub 账户（$USERNAME）的私有仓库配额，或使用 PAT"
  cat response.json | jq .
  exit 1
else
  echo "错误：创建失败，状态码 $RESPONSE"
  cat response.json | jq .
  exit 1
fi

# 步骤 3：验证仓库
echo "验证仓库是否存在..."
VERIFY=$(curl -s -H "Authorization: JWT $TOKEN" "https://hub.docker.com/v2/repositories/$NAMESPACE/$REPO_NAME/" | jq .full_name)
if [ "$VERIFY" = "\"$NAMESPACE/$REPO_NAME\"" ]; then
  echo "验证成功：仓库 $NAMESPACE/$REPO_NAME 已存在"
else
  echo "验证失败：无法确认仓库状态"
  cat response.json | jq .
  exit 1
fi

# 清理临时文件
rm -f response.json
