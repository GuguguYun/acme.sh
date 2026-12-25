#!/usr/bin/env sh

# support ntfy

#NTFY_URL="https://ntfy.sh"
#NTFY_TOPIC="xxxxxxxxxxxxx"
#NTFY_TOKEN="xxxxxxxxxxxxx"
#Optional, for a server behind Cloudflare Access: a service token, sent as the
#CF-Access-Client-Id and CF-Access-Client-Secret headers.
#NTFY_ACCESS_CLIENT_ID="xxxxxxxxxxxxx.access"
#NTFY_ACCESS_CLIENT_SECRET="xxxxxxxxxxxxx"

ntfy_send() {
  _subject="$1"
  _content="$2"
  _statusCode="$3" #0: success, 1: error 2($RENEW_SKIP): skipped
  _debug "_subject" "$_subject"
  _debug "_content" "$_content"
  _debug "_statusCode" "$_statusCode"

  _priority_default="default"
  _priority_error="high"

  _tag_success="white_check_mark"
  _tag_error="warning"
  _tag_info="information_source"

  NTFY_URL="${NTFY_URL:-$(_readaccountconf_mutable NTFY_URL)}"
  if [ "$NTFY_URL" ]; then
    _saveaccountconf_mutable NTFY_URL "$NTFY_URL"
  fi

  NTFY_TOPIC="${NTFY_TOPIC:-$(_readaccountconf_mutable NTFY_TOPIC)}"
  if [ "$NTFY_TOPIC" ]; then
    _saveaccountconf_mutable NTFY_TOPIC "$NTFY_TOPIC"
  fi

  NTFY_TOKEN="${NTFY_TOKEN:-$(_readaccountconf_mutable NTFY_TOKEN)}"
  _ntfy_auth=""
  if [ "$NTFY_TOKEN" ]; then
    _saveaccountconf_mutable NTFY_TOKEN "$NTFY_TOKEN"
    _ntfy_auth="Authorization: Bearer $NTFY_TOKEN"
  fi

  NTFY_ACCESS_CLIENT_ID="${NTFY_ACCESS_CLIENT_ID:-$(_readaccountconf_mutable NTFY_ACCESS_CLIENT_ID)}"
  NTFY_ACCESS_CLIENT_SECRET="${NTFY_ACCESS_CLIENT_SECRET:-$(_readaccountconf_mutable NTFY_ACCESS_CLIENT_SECRET)}"
  _ntfy_access_id=""
  _ntfy_access_secret=""
  if [ "$NTFY_ACCESS_CLIENT_ID" ] || [ "$NTFY_ACCESS_CLIENT_SECRET" ]; then
    if [ -z "$NTFY_ACCESS_CLIENT_ID" ] || [ -z "$NTFY_ACCESS_CLIENT_SECRET" ]; then
      _err "Cloudflare Access needs both NTFY_ACCESS_CLIENT_ID and NTFY_ACCESS_CLIENT_SECRET."
      return 1
    fi
    _saveaccountconf_mutable NTFY_ACCESS_CLIENT_ID "$NTFY_ACCESS_CLIENT_ID"
    _saveaccountconf_mutable NTFY_ACCESS_CLIENT_SECRET "$NTFY_ACCESS_CLIENT_SECRET"
    _ntfy_access_id="CF-Access-Client-Id: $NTFY_ACCESS_CLIENT_ID"
    _ntfy_access_secret="CF-Access-Client-Secret: $NTFY_ACCESS_CLIENT_SECRET"
  fi

  case "$_statusCode" in
  0)
    _priority="$_priority_default"
    _tag="$_tag_success"
    ;;
  1)
    _priority="$_priority_error"
    _tag="$_tag_error"
    ;;
  2)
    _priority="$_priority_default"
    _tag="$_tag_info"
    ;;
  esac

  #_post sends five headers at most (_H1 to _H5): the priority and the tags
  #go in the query string, which ntfy reads the same way as the headers.
  #wget forgets the headers given before an empty one, so the headers fill
  #the slots from _H1 up, without an empty slot in between.
  _ntfy_n=0
  for _ntfy_header in "Title: $PROJECT_NAME: $_subject" "$_ntfy_auth" "$_ntfy_access_id" "$_ntfy_access_secret"; do
    if [ "$_ntfy_header" ]; then
      _ntfy_n=$(_math "$_ntfy_n" + 1)
      eval "export _H$_ntfy_n=\"\$_ntfy_header\""
    fi
  done

  _data="$_content"
  response="$(_post "$_data" "$NTFY_URL/$NTFY_TOPIC?priority=$_priority&tags=$_tag" "" "POST" "")"

  if [ "$?" = "0" ] && _contains "$response" "expires"; then
    _info "ntfy event fired success."
    return 0
  fi

  _err "ntfy event fired error."
  _err "$response"
  return 1
}
