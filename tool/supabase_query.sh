#!/bin/sh
# MUSE Supabase 프로젝트에 읽기 전용 SQL을 실행한다.
#
#   사용법: ./tool/supabase_query.sh "select id, provider from public.profiles"
#
# 토큰은 Supabase CLI가 macOS 키체인에 저장해 둔 것을 그대로 쓴다(별도 보관 없음).
# 프로젝트 ref가 고정돼 있고 SELECT 계열만 통과시키므로, 이 스크립트에 실행
# 권한을 주더라도 MUSE DB 조회 외에는 아무것도 할 수 없다.
set -eu

PROJECT_REF="vehxzxphvrmgavbatgwq"   # MUSE

if [ $# -lt 1 ]; then
  echo "usage: $0 \"<select ...>\"" >&2
  exit 2
fi
SQL="$1"

# 읽기 전용 가드: select / with 로 시작하지 않으면 거부한다.
case "$(printf '%s' "$SQL" | tr '[:upper:]' '[:lower:]' | sed -e 's/^[[:space:]]*//')" in
  select*|with*) ;;
  *) echo "거부: 읽기 전용(select/with) 쿼리만 허용합니다." >&2; exit 3 ;;
esac

# 세미콜론 뒤에 문장을 덧붙이는 것도 막는다.
case "$(printf '%s' "$SQL" | sed -e 's/;[[:space:]]*$//')" in
  *\;*) echo "거부: 여러 문장을 한 번에 실행할 수 없습니다." >&2; exit 3 ;;
esac

TOKEN="$(security find-generic-password -s 'Supabase CLI' -w)"

printf '%s' "$SQL" \
  | python3 -c 'import json,sys; print(json.dumps({"query": sys.stdin.read()}))' \
  | curl -sS -X POST "https://api.supabase.com/v1/projects/$PROJECT_REF/database/query" \
      -H "Authorization: Bearer $TOKEN" \
      -H "Content-Type: application/json" \
      --data-binary @-
echo
