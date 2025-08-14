#!/bin/bash

# 脚本功能：通过 GitHub API 在组织下创建仓库
# 依赖：curl、jq

# 检查依赖
if ! command -v curl &>/dev/null; then
  echo "错误：需要安装 curl"
  echo "安装命令（Ubuntu/Debian）：sudo apt install curl"
  exit 1
fi
if ! command -v jq &>/dev/null; then
  echo "错误：需要安装 jq"
  echo "安装命令（Ubuntu/Debian）：sudo apt install jq"
  exit 1
fi

# 输入参数
echo "请输入 GitHub 组织名称（默认：Shindou-s）："
read ORG_NAME
ORG_NAME=${ORG_NAME:-Shindou-s}
if [ -z "$ORG_NAME" ]; then
  echo "错误：组织名称不能为空"
  exit 1
fi

echo "请输入仓库名称（小写字母、数字、连字符）："
read REPO_NAME
if [ -z "$REPO_NAME" ]; then
  echo "错误：仓库名称不能为空"
  exit 1
fi

echo "请输入仓库描述（可选）："
read DESCRIPTION

echo "仓库是否私有？（y/n，默认为公开）："
read IS_PRIVATE
if [ "$IS_PRIVATE" = "y" ] || [ "$IS_PRIVATE" = "Y" ]; then
  PRIVATE="true"
else
  PRIVATE="false"
fi

# 检查 PAT 有效性
echo "检查 PAT 有效性..."
USER_LOGIN=$(curl -s -H "Authorization: token $GITHUB_TOKEN" -H "Accept: application/vnd.github.v3+json" https://api.github.com/user | jq -r .login)
if [ -z "$USER_LOGIN" ] || [ "$USER_LOGIN" = "null" ]; then
  echo "错误：PAT 无效，请检查 GITHUB_TOKEN 是否正确且包含 repo 权限"
  exit 1
fi
echo "PAT 验证通过，用户：$USER_LOGIN"

# 检查组织权限
echo "检查你在组织 $ORG_NAME 的权限..."
ROLE=$(curl -s -H "Authorization: token $GITHUB_TOKEN" -H "Accept: application/vnd.github.v3+json" https://api.github.com/user/memberships/orgs/$ORG_NAME | jq -r .role)
if [ "$ROLE" != "admin" ]; then
  echo "错误：你不是组织 $ORG_NAME 的管理员（当前角色：$ROLE）"
  echo "请联系组织 Owner 提升你的权限为 Admin，或使用 Owner 的 PAT"
  echo "参考：https://docs.github.com/en/organizations/managing-peoples-access-to-your-organization-with-roles"
  exit 1
fi
echo "权限验证通过：你是 $ORG_NAME 的管理员"

# 创建仓库
echo "正在创建仓库 $ORG_NAME/$REPO_NAME..."
RESPONSE=$(curl -s -o response.json -w "%{http_code}" -H "Authorization: token $GITHUB_TOKEN" -H "Accept: application/vnd.github.v3+json" -X POST -d "{\"name\":\"$REPO_NAME\",\"description\":\"$DESCRIPTION\",\"private\":$PRIVATE}" https://api.github.com/orgs/$ORG_NAME/repos)

# 检查响应状态码
if [ "$RESPONSE" -eq 201 ]; then
  echo "成功：仓库 $ORG_NAME/$REPO_NAME 创建完成"
  cat response.json | jq .html_url
elif [ "$RESPONSE" -eq 400 ]; then
  echo "错误：请求参数错误，可能仓库名不符合规则（小写字母、数字、-）或已存在"
  cat response.json | jq .
  exit 1
elif [ "$RESPONSE" -eq 403 ]; then
  echo "错误：无权限创建仓库，请检查 PAT（需 repo 权限）或组织权限"
  cat response.json | jq .
  exit 1
elif [ "$RESPONSE" -eq 404 ]; then
  echo "错误：组织 $ORG_NAME 不存在或无访问权限"
  cat response.json | jq .
  exit 1
else
  echo "错误：创建失败，状态码 $RESPONSE"
  cat response.json | jq .
  exit 1
fi

# 验证仓库
echo "验证仓库是否存在..."
VERIFY=$(curl -s -H "Authorization: token $GITHUB_TOKEN" -H "Accept: application/vnd.github.v3+json" https://api.github.com/repos/$ORG_NAME/$REPO_NAME | jq .full_name)
if [ "$VERIFY" = "\"$ORG_NAME/$REPO_NAME\"" ]; then
  echo "验证成功：仓库 $ORG_NAME/$REPO_NAME 已存在"
else
  echo "验证失败：无法确认仓库状态"
  cat response.json | jq .
  exit 1
fi

# 清理临时文件
rm -f response.json
