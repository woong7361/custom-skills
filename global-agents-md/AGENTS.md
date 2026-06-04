# 전역 규칙

## 커밋 스타일
- Co-Authored-By 줄 붙이지 않기 (Claude 서명 제거)
- 한글 커밋 메시지 허용
- feat/fix/refactor/docs/chore 프리픽스 사용

## 절대 하지 않을 행동
- 임의의 Secret Key, API Key, 비밀번호 생성 금지 → 사용자에게 제공받을 것
- 프로덕션 직접 배포 금지 → CI/CD 경유
- 확인 없이 파일 삭제 금지

## 코드 검색 전략
- 정확한 키워드를 아는 경우: Grep, Glob 사용
- 개념/기능으로 찾는 경우: semantic_search 사용
- Grep으로 못 찾았을 때: semantic_search로 재시도
