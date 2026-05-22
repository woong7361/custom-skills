# Codex 로깅 설치기 가이드

이 패키지는 Codex가 만든 실제 작업 산출물을 Obsidian Vault에 자동으로 정리하도록 설정하는 Windows용 설치 패키지입니다.

기본 설치 방법은 `dist\codex-logging-onboarding-installer.exe` 실행입니다. `install.ps1`은 고급 설정이나 수동 검증이 필요할 때만 직접 사용합니다.

## 설치되는 기능

- `work-log`: Codex가 실제로 파일 생성, 수정, 설정 변경, 테스트, 문서 작성 같은 산출물을 만든 작업을 날짜별 업무 로그로 남깁니다.
- `knowledge-log-pending`: 나중에 wiki로 정리할 가치가 있는 기술 판단, 트러블슈팅, 운영 규칙을 후보로 남깁니다.
- `knowledge-wiki` skill: pending 지식 후보를 Obsidian wiki 노트로 정리합니다.
- `work-report` skill: 쌓인 work-log를 바탕으로 일일보고와 주간보고를 만듭니다.

전체 흐름은 `Codex hook이 turn 수집 -> 별도 Codex worker가 분류 -> Obsidian Vault에 로그 저장 -> skill로 wiki/보고서 생성`입니다.

## 설치 전 준비

설치 대상 PC에는 아래가 준비되어 있어야 합니다.

- Codex CLI가 설치되어 있고 `codex` 명령이 실행됩니다.
- Python이 설치되어 있고 `python` 명령이 실행됩니다.
- Obsidian Vault로 쓸 폴더가 있습니다. 기본값은 `%USERPROFILE%\Documents\Obsidian Vault`입니다.
- Codex worker에 사용할 모델 접근 권한이 있습니다. 기본 worker 모델은 `gpt-5.5`입니다.

확인 명령:

```powershell
codex --version
python --version
```

## 배포 파일

일반 사용자에게는 아래 exe를 전달하면 됩니다.

```text
docs/codex-logging-onboarding/dist/codex-logging-onboarding-installer.exe
```

관리자 또는 배포 담당자가 전체 패키지를 전달할 때의 주요 구성은 아래와 같습니다.

```text
docs/codex-logging-onboarding/
  README.md
  install.ps1
  build-exe.ps1
  dist/
    codex-logging-onboarding-installer.exe
  files/
    .codex/
      hooks/
        codex_log_user_prompt.py
        codex_log_stop.py
        log_worker.py
        log_subagent_prompt.md
        log_decision.schema.json
      skills/
        knowledge-wiki/
          SKILL.md
          agents/
            openai.yaml
        work-report/
          SKILL.md
          agents/
            openai.yaml
```

## 빠른 설치

`codex-logging-onboarding-installer.exe`를 더블클릭합니다.

설치 중 터미널에는 현재 단계가 순서대로 표시됩니다.

```text
[install] Starting Codex logging onboarding install.
[install] Preparing Codex directories...
[install] Codex directories ready.
[install] Copying bundled hooks...
[install] Hooks copied.
[install] Copying bundled skills...
[install] Skills copied.
[install] Preparing Vault workspace...
[install] Vault workspace ready.
[install] Backing up existing hooks.json...
[install] Reading existing hooks.json...
[install] Merging logging hooks...
[install] Writing hooks.json...
[install] Saving logging settings...
[install] Logging settings saved.

Install complete.
...
Press any key to close.
```

`Press any key to close.`가 나오면 설치가 끝난 것입니다. 아무 키나 누르면 창이 닫힙니다.

설치가 끝나면 Codex를 완전히 종료한 뒤 다시 실행합니다. hook 실행 신뢰 여부를 묻는 화면이 나오면 경로가 본인 PC의 `%USERPROFILE%\.codex\hooks\...`인지 확인하고 승인합니다.

## PowerShell에서 실행

터미널에서 실행하면 설치 로그와 종료 코드를 확인할 수 있습니다.

```powershell
.\docs\codex-logging-onboarding\dist\codex-logging-onboarding-installer.exe
echo exit=$LASTEXITCODE
```

Vault 경로가 기본값이 아니면 exe에 옵션을 넘깁니다.

```powershell
.\docs\codex-logging-onboarding\dist\codex-logging-onboarding-installer.exe -VaultRoot "D:\Obsidian Vault"
```

worker 모델을 바꾸고 싶으면 함께 지정합니다.

```powershell
.\docs\codex-logging-onboarding\dist\codex-logging-onboarding-installer.exe -LogModel "gpt-5.4" -ReasoningEffort "medium"
```

## 설치기가 하는 일

설치기는 내부에 포함된 `install.ps1`과 `files\.codex` payload를 임시 폴더에 풀고, `install.ps1`을 실행합니다.

설치 단계에서 아래 작업을 수행합니다.

- `%USERPROFILE%\.codex\hooks` 폴더를 만들고 bundled hook 파일을 복사합니다.
- `%USERPROFILE%\.codex\skills\knowledge-wiki`와 `%USERPROFILE%\.codex\skills\work-report`를 복사합니다.
- `%USERPROFILE%\.codex\hook-state\logging` 하위 상태 폴더를 만듭니다.
- Vault 아래 `90_Work_Local_Only` 작업 폴더를 만듭니다.
- 기존 `%USERPROFILE%\.codex\hooks.json`이 있으면 백업합니다.
- 기존 hook 설정을 유지하면서 `UserPromptSubmit`, `Stop` logging hook을 병합합니다.
- logging 설정을 Windows User 환경변수에 저장합니다.

설정되는 사용자 환경변수는 아래와 같습니다.

```text
CODEX_LOG_VAULT_ROOT
CODEX_LOG_MODEL
CODEX_LOG_REASONING_EFFORT
```

환경변수는 새로 실행한 Codex부터 적용됩니다.

## 재설치와 덮어쓰기 기준

이 설치기는 배포본을 기준으로 같은 파일을 덮어씁니다.

덮어쓰는 위치:

```text
%USERPROFILE%\.codex\hooks\*
%USERPROFILE%\.codex\skills\knowledge-wiki\*
%USERPROFILE%\.codex\skills\work-report\*
```

기존에 같은 이름의 hook/skill 파일을 수정해두었다면 배포본 내용으로 덮어써집니다. 패키지에 없는 다른 skill 폴더는 삭제하지 않습니다.

`hooks.json`은 덮어쓰기 전에 항상 아래 형식으로 백업합니다.

```text
%USERPROFILE%\.codex\hooks.json.bak-YYYYMMDD-HHMMSS-fff
```

같은 설치기를 여러 번 실행해도 logging hook은 중복 추가되지 않습니다.

## 생성되는 폴더

설치 후 아래 폴더가 사용됩니다.

```text
%USERPROFILE%\.codex\hook-state\logging\
  turns\
  subagent-input\
  locks\
  done\
  failed\
  debug\

%USERPROFILE%\Documents\Obsidian Vault\90_Work_Local_Only\
  work-log\
  knowledge-log-pending\
  wiki\
  daily-report\
  weekly-report\
  templates\
```

`hook-state`는 임시 상태와 디버그 로그입니다. Obsidian에 남는 실제 결과는 `90_Work_Local_Only` 아래에 생성됩니다.

## 설치 확인

Codex를 다시 실행한 뒤 간단한 파일 생성이나 수정 작업을 요청합니다. 순수 질문만 하면 work-log가 생성되지 않을 수 있으니, 실제 산출물이 남는 작업으로 확인합니다.

확인할 위치:

```text
%USERPROFILE%\Documents\Obsidian Vault\90_Work_Local_Only\work-log\YYYY-MM-DD.md
%USERPROFILE%\Documents\Obsidian Vault\90_Work_Local_Only\knowledge-log-pending\YYYY-MM-DD\*.json
%USERPROFILE%\.codex\hook-state\logging\debug\worker_YYYYMMDD.log
%USERPROFILE%\.codex\hook-state\logging\failed\*.json
```

정상 동작하면 `work-log`에는 작업 요약이, `knowledge-log-pending`에는 재사용 가능한 기술 지식 후보가 생깁니다. 모든 turn이 두 로그를 남기는 것은 아닙니다.

## Wiki 정리 방법

pending 후보가 쌓이면 Codex에게 아래처럼 요청합니다.

```text
$knowledge-wiki를 사용해 오늘의 knowledge-log-pending topic을 검토하고 승인된 항목을 연결된 Obsidian wiki 노트로 정리해줘.
```

이 skill은 바로 파일을 수정하지 않고 먼저 정리 계획을 보여주는 흐름으로 작성되어 있습니다. 계획을 보고 새 노트 생성, 기존 노트 병합, 보류, 폐기 중 하나를 승인하면 `90_Work_Local_Only/wiki`와 pending JSON 상태가 갱신됩니다.

## 업무 보고서 생성 방법

work-log가 쌓이면 Codex에게 아래처럼 요청합니다.

```text
$work-report를 사용해 오늘 일일보고를 만들어줘.
```

주간보고는 아래처럼 요청합니다.

```text
$work-report를 사용해 이번 주 주간보고를 만들어줘.
```

결과는 각각 `90_Work_Local_Only/daily-report/YYYY-MM-DD.md`, `90_Work_Local_Only/weekly-report/YYYY-Www.md`에 생성됩니다. 이 skill은 chat transcript가 아니라 `work-log` 파일만 근거로 보고서를 작성합니다.

## 설치 exe 다시 빌드

`install.ps1` 또는 `files\.codex` payload를 수정한 뒤 exe를 다시 만들려면 아래 명령을 실행합니다.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File docs\codex-logging-onboarding\build-exe.ps1
```

출력 파일:

```text
docs/codex-logging-onboarding/dist/codex-logging-onboarding-installer.exe
```

`build-exe.ps1`은 Windows 기본 .NET Framework C# compiler를 사용해 payload를 exe 리소스로 포함합니다. 별도 `dotnet` 설치는 필요하지 않습니다.

## 수동 설치

자동 설치기를 사용할 수 없으면 PowerShell에서 `install.ps1`을 직접 실행할 수 있습니다.

```powershell
cd docs\codex-logging-onboarding
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

옵션은 exe와 같습니다.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -VaultRoot "D:\Obsidian Vault" -LogModel "gpt-5.4" -ReasoningEffort "medium"
```

완전 수동으로 설치해야 한다면 아래 순서로 진행합니다.

1. `%USERPROFILE%\.codex\hooks` 폴더를 만듭니다.
2. `files\.codex\hooks` 안의 파일 5개를 모두 복사합니다.
3. `%USERPROFILE%\.codex\skills` 폴더를 만듭니다.
4. `files\.codex\skills` 안의 `knowledge-wiki`, `work-report` 폴더를 통째로 복사합니다.
5. `%USERPROFILE%\.codex\hook-state\logging` 아래 `turns`, `subagent-input`, `locks`, `done`, `failed`, `debug` 폴더를 만듭니다.
6. Vault 아래 `90_Work_Local_Only` 작업 폴더들을 만듭니다.
7. `%USERPROFILE%\.codex\hooks.json`에 `UserPromptSubmit`, `Stop` hook을 추가합니다.

새 `hooks.json` 예시는 아래와 같습니다. `<USER>`는 실제 Windows 사용자명으로 바꿉니다.

```json
{
  "hooks": {
    "UserPromptSubmit": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "python \"C:\\Users\\<USER>\\.codex\\hooks\\codex_log_user_prompt.py\"",
            "timeout": 3
          }
        ]
      }
    ],
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "python \"C:\\Users\\<USER>\\.codex\\hooks\\codex_log_stop.py\"",
            "timeout": 5
          }
        ]
      }
    ]
  }
}
```

이미 `hooks.json`이 있다면 기존 이벤트 항목을 지우지 말고 위 logging hook 항목만 병합합니다.

## 운영 기준

- 업무 로그는 실제 파일 생성, 수정, 설정 변경, 테스트, 문서 산출처럼 결과가 남는 작업만 남깁니다.
- 지식 후보는 설계 결정, 트러블슈팅 결론, API 사용법, 지속적인 운영 규칙처럼 재사용 가능한 내용만 남깁니다.
- 토큰, 비밀번호, 계정 정보, 고객명, 내부 URL, 긴 코드 전문, 대화 전문은 저장하지 않습니다.
- `knowledge-log-pending/*.json`이 source of truth입니다. 같은 이름의 `.md` 파일은 Obsidian에서 보기 위한 표시용 파일입니다.
- 업무 보고서는 `work-log`를 근거로만 작성하고, 로그에 없는 업무를 새로 지어내지 않습니다.

## 문제 해결

로그가 생기지 않으면 아래 순서로 확인합니다.

1. Codex를 재시작했는지 확인합니다.
2. hook 신뢰 승인 화면에서 승인했는지 확인합니다.
3. `%USERPROFILE%\.codex\hooks.json`의 경로가 실제 파일 위치와 맞는지 확인합니다.
4. `python --version`과 `codex --version`이 PowerShell에서 실행되는지 확인합니다.
5. `%USERPROFILE%\.codex\hook-state\logging\debug\worker_YYYYMMDD.log`를 확인합니다.
6. `%USERPROFILE%\.codex\hook-state\logging\failed`에 실패 JSON이 생겼는지 확인합니다.

worker가 모델 권한 오류를 내면 설치기를 아래처럼 다시 실행합니다.

```powershell
.\docs\codex-logging-onboarding\dist\codex-logging-onboarding-installer.exe -LogModel "접근 가능한 모델명"
```

## 검증된 범위

이 설치기는 임시 사용자 홈과 임시 Vault를 만든 mock 테스트로 아래 항목을 확인했습니다.

- fresh install에서 hook, skill, hook-state, Vault 하위 폴더가 생성됨
- 기존 `hooks.json`이 있을 때 기존 hook 유지, 백업 생성, logging hook 병합이 동작함
- 같은 설치를 반복해도 logging hook이 중복 추가되지 않음
- 공백이 포함된 Vault 경로가 정상 전달됨
- 설치 성공 시 `Press any key to close.`로 창이 유지됨
- 자동화/리다이렉트 실행에서는 입력 대기 없이 종료됨
- 설치 후 임시 payload 폴더가 남지 않음
- Python hook 파일이 문법상 정상임

실제 Codex hook 승인은 사용자의 Codex 재시작 후 화면에서 진행해야 하므로, 설치 후 첫 실행 시 경로를 확인하고 승인합니다.

## 짧은 설명

이 설정은 Codex 작업을 자동으로 두 갈래로 정리합니다. 하나는 오늘 무슨 산출물을 만들었는지 남기는 업무 로그이고, 다른 하나는 나중에 팀 wiki로 정리할 만한 판단과 트러블슈팅 후보입니다. 모든 대화를 저장하는 구조가 아니라, hook이 현재 turn을 보고 schema에 맞는 요약만 남기도록 설계되어 있습니다.
