#!/bin/sh
# PreToolUse: keep Claude out of real .env files, which hold live database and
# JWT passwords. .env.example is allowed.
#   Read|Edit|Write -> block when the target file is .env or .env.* 
#   Bash            -> block commands that mention a .env file by name
# Docker Compose still reads .env itself; that never shows up in a command.
input=$(cat)
tool=$(printf '%s' "$input" | jq -r '.tool_name // empty')

block() {
  echo "Blocked: $1 holds live secrets. Use .env.example, or ask the user to change it." >&2
  exit 2
}

if [ "$tool" = Bash ]; then
  cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty')
  # Drop .env.example, then look for ".env" as a standalone path segment
  # (so process.env, .envrc and --env-file=foo do not match).
  rest=$(printf '%s' "$cmd" | sed 's/\.env\.example//g')
  if printf '%s' "$rest" | grep -qE '(^|[^A-Za-z0-9_])\.env([^A-Za-z0-9_]|$)'; then
    block "a .env file referenced in this command"
  fi
  exit 0
fi

file=$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty')
[ -z "$file" ] && exit 0
case "$(basename "$file")" in
  .env.example) exit 0 ;;
  .env|.env.*) block "$(basename "$file")" ;;
esac
exit 0
