#!/bin/sh
# SHA-1 지문(16진수) → 카카오 키 해시(base64) 변환
#   사용법: ./tool/sha1_to_kakao_hash.sh "18:45:7B:...:F1:AF"
# 업로드 키: android/upload-keystore.jks
# 구글 Play 앱 서명 키: Play Console → 테스트 및 출시 → 설정 → 앱 무결성 → 앱 서명 키 인증서
echo "$1" | tr -d ': ' | tr 'A-F' 'a-f' | xxd -r -p | openssl base64
