#!/usr/bin/env bash

# ==============
#    Functions
# ==============

# Telegram functions
telegram_enabled() {
  [[ -n "${TG_BOT_TOKEN:-}" && -n "${TG_CHAT_ID:-}" ]]
}

# upload_file
upload_file() {
  local FILE="$1"
  local CAPTION="${2:-}"

  if ! [[ -f $FILE ]]; then
    error "file $FILE doesn't exist"
  fi

  chmod 777 "$FILE"

  curl -s -F "document=@${FILE}" \
    -F "chat_id=${TG_CHAT_ID}" \
    -F "caption=${CAPTION}" \
    -F "parse_mode=markdown" \
    -F "disable_web_page_preview=true" \
    "https://api.telegram.org/bot${TG_BOT_TOKEN}/sendDocument"
}

# send_msg
send_msg() {
  local MESSAGE="$1"
  curl -s -X POST "https://api.telegram.org/bot$TG_BOT_TOKEN/sendMessage" \
    -d "chat_id=$TG_CHAT_ID" \
    -d "disable_web_page_preview=true" \
    -d "parse_mode=markdown" \
    -d "text=$MESSAGE"
}

# simplify_gh_url <github-repository-url>
simplify_gh_url() {
  local URL="$1"
  echo "$URL" | sed "s|https://github.com/||g" | sed "s|.git||g"
}

# Kernel scripts function
config() {
  "$KSRC/scripts/config" --file "$DEFCONFIG_FILE" "$@"
}

# Logging function
log() {
  echo -e "[LOG] $*"
}

error() {
  local err_txt
  err_txt=$(
    cat << EOF
*Kernel CI*
$1
EOF
  )
  echo -e "[ERROR] $*"
  if telegram_enabled; then
    send_msg "$err_txt"
    upload_file "$WORKDIR/build.log"
  fi
  exit 1
}

# strip_kmod() function from pzqqt
strip_kmod() {
	local module=$1
	local output_dir=$2
    local module_file_name=$(basename "$module")

	log "Striping $module_file_name ..."
	llvm-strip -S "$module" -o ${output_dir}/${module_file_name}
}
