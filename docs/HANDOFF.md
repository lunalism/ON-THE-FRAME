# 인계 요약 — ON THE FRAME

## 2026-11-30 현행 인계 · SP-EXPORT-E4D 활성 P1 종료 확인과 Preview/Reader parity 설계 (task 172–173, 이후 task 248까지 행 추가)

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다. 아래 171 절의 "다음" 행은 이 절로 대체한다.

| 항목 | 기록 |
| --- | --- |
| 기준 | `feature/spectrum-effects` @ `f5b4209`, 원격 `795ebaf`, 7개 앞섬. 커밋하지 않은 변경은 이전과 같다. |
| 종료(172) | 재생 중 Command-Q 정상 종료(저장 대화상자 Don't Save). 활성 P1 항목 `appWillTerminate` 분리, 요청 2,512건 반환, 미완료·이상 징후 0. 분리 뒤 활동·합성기 해제는 증거 불충분, CIContext 해제는 메모리 감사로. 증거 `Results/SpExportE4d-P2Shutdown-T172-01/`(manifest `548e920d…`). [설계 §0.13](PREVIEW-INTEGRATION-DESIGN.md#013-활성-p1-종료-확인-task-172-2026-11-30-확인--부분) |
| parity 설계(173) | **제안.** 새 DEBUG 파일 하나 + `OnTheFrameApp` 인수 분기로, 설치된 P1 항목의 별도 420v 출력(기존 훅)과 같은 설치 합성의 Reader 출력을 SD709 프레임 5·15(멈춘 탐색·PLAY)에서 바이트 비교. Reader는 Engine anchor 해시로 먼저 검증. 음성 대조 4종. [설계 §0.14](PREVIEW-INTEGRATION-DESIGN.md#014-앱-previewreader-바이트-parity-설계-task-173-2026-11-30-제안) |
| 구현(174) | 설계 승인(보정 포함). `app/OnTheFrame/P1PreviewReaderParity.swift`(DEBUG) + `OnTheFrameApp` 4행. 전체 anchor 값은 task 162/169 로그와 대조 일치. **미컴파일·미실행.** [설계 §0.15](PREVIEW-INTEGRATION-DESIGN.md#015-previewreader-parity-하네스-구현-task-174-2026-11-30-구현-미컴파일미실행) |
| 빌드(175) | 저장공간 정리(112개, 3.31 GiB, 관리 13.80 GB) 뒤 guarded DEBUG 빌드 **BUILD SUCCEEDED**, 새 경고 0, 컴파일러 최대 1245.7 MiB(한도 1280). 앱 `DerivedData/SpExportE4d-P1ParityBuild-T175-01/Build/Products/Debug/OnTheFrame.app`, 실행 파일 `f4bfa4c0…`, debug.dylib `aaebd434…`. 컴파일만. 한계: 음성 대조에 CbCr만의 변조 없음. [설계 §0.16](PREVIEW-INTEGRATION-DESIGN.md#016-저장공간-정리와-parity-하네스-debug-빌드-task-175-2026-11-30-확인--컴파일만) |
| parity(176) | SD709 자동 실행 1회 **MATCH**: 멈춘 탐색 5·15와 PLAY 5·15가 Reader·anchor와 바이트 동일, 음성 대조 3개 통과, 이상 징후 0. 추가 출력이 붙은 상태·SD709 한 장면 한정. 증거 `Results/SpExportE4d-P1Parity-T176-01/`. [설계 §0.17](PREVIEW-INTEGRATION-DESIGN.md#017-sd709-앱-previewreader-바이트-parity-task-176-2026-11-30-확인--match) |
| 수락·설계(177) | 176 MATCH 원래 범위 안 수락. Reader 경로 취소 쪽 완료 관측은 재생 경로 증거가 아님(재생 경로 NOT_EXERCISED). 09 프로필 설계 **제안**: 목표 300·1000–1003(가설, 실행 시 표본 표로 확인), `UNANCHORED_MATCH`, CbCr 전용 변조 대조. 33.4·66.8 s 기록은 `05 Reading Light.mp4`의 것. [설계 §0.19](PREVIEW-INTEGRATION-DESIGN.md#019-실제-미디어-09-monochrome-parity-프로필-설계-task-177-2026-11-30-제안) |
| 구현(178) | 하네스 프로필 구현(630 → 863행): `-OTFP1ReaderParityProfile <sd709|mono09>`(기본 sd709), mono09 표본 대응 확인(다르면 NOT_APPLICABLE), PLAY·Reader 창, 창 안정성, 반복 쌍 일관성, CbCr 대조, `UNANCHORED_MATCH`. 반복 프레임 PLAY 누락 예외 없음. **미컴파일·미실행.** [설계 §0.20](PREVIEW-INTEGRATION-DESIGN.md#020-parity-하네스-프로필-구현-task-178-2026-12-01-구현-미컴파일미실행) |
| 빌드(179) | guarded DEBUG 빌드 **BUILD SUCCEEDED**, 새 경고 0, 컴파일러 최대 1238.2 MiB(한도 1280). 앱 `DerivedData/SpExportE4d-P1ParityBuild-T179-01/Build/Products/Debug/OnTheFrame.app`, 실행 파일 `bf13e00b…`, debug.dylib `01a10b8b…`. 컴파일만. [설계 §0.21](PREVIEW-INTEGRATION-DESIGN.md#021-프로필-하네스-debug-빌드-task-179-2026-12-01-확인--컴파일만) |
| 회귀(180) | 프로필 인수 없이 실행 → 기본 sd709. **MATCH**, 평면별 SHA-256이 task 176과 같음, CbCr 대조 포함 음성 대조 4개 통과, 이상 징후 0. 증거 `Results/SpExportE4d-P1Parity-T180-01/`. [설계 §0.22](PREVIEW-INTEGRATION-DESIGN.md#022-sd709-회귀와-cbcr-대조-task-180-2026-12-01-확인--match) |
| mono09(181) | **NOT_RUN.** 표본 대응은 CONFIRMED(1배속 편집 이동 2002/30000, 표본 9728, 가설 H 일치). 그 뒤 하네스 장면 구성에서 `laneKindMismatch`(소리 있는 09에 `audioLane: nil`)로 중단, 획득·비교 0. 하네스 결함(task 178), 앱 결함 아님. [설계 §0.23](PREVIEW-INTEGRATION-DESIGN.md#023-mono09-실행-task-181-2026-12-01-not_run--하네스-장면-결함) |
| 수정(182) | 181 NOT_RUN 수락. 하네스 `audioLane: media.hasAudio ? Lane.audioID : nil`(3행, SHA-256 `53b59cf5…`). 계획·Reader·STALE 호환성 소스 검토 완료, 계약 변경 없음. **미컴파일·미실행.** [설계 §0.24](PREVIEW-INTEGRATION-DESIGN.md#024-하네스-오디오-레인-수정-task-182-2026-12-01-구현-미컴파일미실행) |
| 순서(183–185) | 183 빌드 통과(실행 파일 `b7e76c3e…`, debug.dylib `dc9e0d0d…`) → 184 SD709 **MATCH** → 185 mono09 **INCONCLUSIVE**(반복 프레임 1002가 PLAY·Reader 출력에 없음, 1000–1003 비교 NOT_APPLICABLE, 300 MATCH, 대조 4개 통과, 불일치 없음). 순서는 185에서 멈췄다. [설계 §0.25](PREVIEW-INTEGRATION-DESIGN.md#025-조건부-검증-순서-task-183185-2026-12-01-185-inconclusive) |
| 검토(186) | 183·184 수락, 오디오 레인 수정 런타임 확인, 185 INCONCLUSIVE 보존. 1002 누락은 Reader 합성 요청 단계에서 빠짐(관측), `containsTweening = false` 가설(미검증). 픽셀 parity(8개)와 반복 표본 시간 범위를 분리한 계약 **제안**, 성공 판정 `UNANCHORED_OUTPUT_MATCH`. [설계 §0.26](PREVIEW-INTEGRATION-DESIGN.md#026-반복-표본-parity-계약-검토-task-186-2026-12-01-제안) |
| 순서(187–190) | 187 하네스(`6415052f…`) → 188 빌드 통과(실행 파일 `6f398dc1…`, debug.dylib `b9920e80…`) → 189 SD709 **MATCH** → 190 mono09 **INCONCLUSIVE**: 픽셀 8/8 MATCH, 1002 Preview 출력 순서 CONSISTENT, 멈춘 탐색 반복 CONSISTENT, 대조 7/8, 그러나 Reader 표본 지속 시간 무효 → Reader 시간 범위 UNRESOLVED. 순서는 190에서 멈췄다. [설계 §0.27](PREVIEW-INTEGRATION-DESIGN.md#027-반복-표본-출력-parity-순서-task-187190-2026-12-01-190-inconclusive) |
| 순서(191–194) | 191 API 검토·하네스(`e6a2e87c…`) → 192 빌드 통과(실행 파일 `20d60ee7…`, debug.dylib `2c1eb886…`) → 193 SD709 **MATCH** → 194 mono09 **INCONCLUSIVE 유지**: 픽셀 8/8 MATCH, 출력 순서 CONSISTENT, Reader 표본 86개 모두 다섯 타이밍 소스의 지속 시간 무효(PTS는 유효), repeat-6은 합성 입력으로만 통과. task 189 `outstanding=1`은 INCOMPLETE_EVIDENCE 유지(하네스로 장부 접근 불가). 증거 `Results/SpExportE4d-P1ParityBuild-T192-01/`, `…-P1Parity-T193-01/`, `…-P1Parity-T194-01/`. [설계 §0.28](PREVIEW-INTEGRATION-DESIGN.md#028-reader-타이밍-진단과-원본-충실도-관문-task-191194-2026-12-01-194-inconclusive) |
| 원본 충실도 | 소유자 지시: 영상·정지 이미지 원본 충실도는 **v1.0 필수 출시 관문**(R-51, D-052). 아직 확립되지 않음. 단계별 증거·공백과 제안 검증 표는 설계 §0.28. |
| 결정·설계(195) | 191–194 수락, Reader 지속 시간 조사 종료(공백 보존), 종료 수명 주기 공백 감사 이월, 초기 충실도 범주 8개 승인. P1/P2 수락 준비 표: 차단 = 플래그 꺼짐 회귀 미실행, Release 격리·제품 동작 미검증. 소유자 판단 대기 = 드문 취소 NOT_EXERCISED, L-4 이월, Reader 시간 범위 공백. Release 절차·P3 회귀·충실도 로드맵은 **제안**. 발견: guard gate가 `Build/Products/Debug` 경로를 고정(Release용 사본 승인 필요), Release whole-module 컴파일 RSS 미측정. [설계 §0.29](PREVIEW-INTEGRATION-DESIGN.md#029-p1-수락-준비release-검증-설계p3-회귀원본-충실도-로드맵-task-195-2026-12-01-설계) |
| Release R1(196) | 1회 시도, **guard 중지**: Release 설정 적용 확인(`-O`, whole-module, DEBUG 조건 없음), Engine 완료(1261.3 MiB), 앱 whole-module 컴파일 1289.5 MiB > 1280 MiB. 실행 파일 없음, R2 NOT_EXECUTED, 앱 실행 없음, 재시도 없음. 증거 `Results/SpExportE4d-P1ReleaseBuild-T196-01/`(manifest `89b3d7cf…`). [설계 §0.30](PREVIEW-INTEGRATION-DESIGN.md#030-guarded-release-빌드-r1-task-196-2026-12-01-guard-중지) |
| Release R1·R2(197) | 임시 한도(1792/1920/2048 MiB, task 197만) Release 빌드 1회 **통과**: 컴파일러 최대 1391.6 MiB, getrusage 1397.6 MiB, 새 경고 0, DEBUG 조건 없음. 앱 `DerivedData/SpExportE4d-P1ReleaseBuild-T197-01/Build/Products/Release/OnTheFrame.app`, 실행 파일 `fe9ceb54…`. R2: arm64·minos 15.0·번들 ID·strict 서명·dSYM 통과, **`get-task-allow = true` 때문에 중지**(Xcode xcent 주입). DEBUG 격리 검사 NOT_EXECUTED, 앱 실행 없음, 정본 정책 불변. 증거 manifest `fd53546f…`. [설계 §0.31](PREVIEW-INTEGRATION-DESIGN.md#031-release-빌드-임시-rss-한도-r1r2-task-197-2026-12-01-r1-통과--r2-entitlement-실패) |
| Release R2(198) | `get-task-allow` 로컬 검증 전용 예외(소유자 승인). 같은 산출물(`fe9ceb54…`, 불변) 정적 검사 **R2_PASS_LOCAL_VERIFICATION_ONLY**: DEBUG 격리 목록 전부 부재(양성 대조 통과), P1 선택 함수 참조 0, 정책 문구 존재. 배포 산출물은 `get-task-allow` 금지·배포 서명·공증 검증 필요. 자원 정책 감사 항목: hard 한도 독립 강제 없음. 증거 manifest `d5bd3c1e…`. [설계 §0.32](PREVIEW-INTEGRATION-DESIGN.md#032-release-정적-격리-검증-완료-task-198-2026-12-01-r2_pass_local_verification_only) |
| R3(199) | 소유자 조작 실행 1회: R3-01–06·09 결함 없음(Spectrum 내보내기 차단, 일반 내보내기 완료), R3-07 저장·다시 열기·R3-08 이미지·DEBUG 제한 NOT_EXERCISED → **INCOMPLETE_EVIDENCE**. R3-06의 긴 내보내기는 D-020 동작인데 처음에 결함으로 잘못 분류해 중지했다(철회). 산출물 불변, 증거 manifest `3c42996b…`. [설계 §0.33](PREVIEW-INTEGRATION-DESIGN.md#033-r3-release-실행-확인-task-199-2026-12-01-incomplete_evidence) |
| R3 완료(200) | 보완 실행 1회: R3-07 저장·다시 열기, R3-08 이미지·DEBUG 제한, 진짜 1초 내보내기(1.0초·30프레임·1920×1080, 관측 쓰기 0.179초, 소유자 경과 약 1초 안) 모두 결함 없음 → **R3 충족(199+200)**. 저장 패널이 task 199 폴더를 기억한 이탈은 기록. 증거 manifest `ab7258a7…`. [설계 §0.34](PREVIEW-INTEGRATION-DESIGN.md#034-r3-완료와-engine-전체-회귀-task-200201-2026-12-01-r3-충족--engine-fail) |
| Engine 회귀(201) | 필터 없는 전체 시험 1회 **FAIL/INCOMPLETE**: 525/684 실행 후 `OTF_MODEL03_RUN` 강제 풀기로 중단, 통과 391·건너뜀 126·실패 7, 미실행 159. P1 관련 62개 통과, 새 경고 0. 증거 manifest `af70d32b…`. |
| 조사(202) | R3 충족 수락. task 201 중단 원인 = 필수 `OTF_MODEL03_RUN` 누락(과거 계약에 있음). 형식 실패 2개 = 오래된 기대값(HEAD 상수로 결정). 화소·색 실패 4개 = P1 이전(2026-11-24)에도 같은 값 → 열린 항목, R-51 연결, 표기 없는 SD 시험 계약은 D-041과 충돌 가능. 계약·HEAD 비교 **제안**. 증거 `Results/SpExportE4d-P1EngineContract-T202-01/`. [설계 §0.35](PREVIEW-INTEGRATION-DESIGN.md#035-engine-회귀-계약과-실패-조사-task-202-2026-12-01-조사설계) |
| 비교(203) | HEAD `f5b4209`(git archive, e1-fhd 의존성 포함) 대 후보 표적 61개, 실행 2회: 새 회귀 0, 기존 실패 6개 값 동일(형식 11≠8·11≠10, 가장자리 2999/2519/1499, 표기 없는 SD Y 14·Cb 8). `OTF_MODEL03_RUN` 설정 시 환경 실패·중단 없음. 증거 manifest `1f1d3b80…`. [설계 §0.36](PREVIEW-INTEGRATION-DESIGN.md#036-head-비교시험-계약-수정engine-전체-회귀-task-203205-2026-12-01-203-비교-완료--204-소스-검사-통과--205-failincomplete) |
| 시험 수정(204) | 승인 4곳만, 5줄 추가·5줄 삭제: ClipAudio `spectrumVersion == 8`·`currentVersion >= spectrumVersion`, OperationalStill 형식 11, StillImageImport·SpectrumModel 환경 변수 없을 때 고유 임시 폴더(강제 풀기·XCTUnwrap 제거, 건너뜀 없음). 화소·색 단언 불변, `git diff --check` 통과. 증거 manifest `3b3e612f…`. |
| Engine 회귀(205) | 전체 1회 **FAIL / INCOMPLETE**: 684/684 실행, 중단 0, 통과 495·실패 4·건너뜀 185, 종료 코드 1·실패 줄 16, 새 경고 0, guard 중지 없음(컴파일러 739.5 MiB). 회귀 0, 수정 시험 4개·P1 관련 62개 통과. 미충족: M 계층 `StillImageProbeTests` 19개 건너뜀(클래스 수준 `OTF_STILL_PROBE_RUN` 게이트 — task 202 분류 결함), 2.25× 가장자리 시험의 사각형 안 전체 단언(2519) 미기록(원인 미확인). 알려진 실패 보존. 증거 manifest `d5e0b301…`. |
| 조사(206) | 203·204 수락, 205 FAIL/INCOMPLETE 유지. `OTF_STILL_PROBE_RUN` = 빈 쓰기 가능 폴더만 필요(fixture는 시험 안에서 생성, 실행마다 새 폴더). 계약 = `OTF_*` 다섯 개. 결합 발견: `ImagePreviewCacheTests` C 7개가 같은 변수로 켜짐. 2.25×: XCTest가 issue 1개를 기록하지 않음(집계 14), 같은 프로세스 진단은 inside 2519 → 출력 불변, 원인 미해결. 증거 manifest `bf50a2a6…`. [설계 §0.37](PREVIEW-INTEGRATION-DESIGN.md#037-필수-시험-범위-보정과-225-단언-조사-task-206208-2026-12-01-206-조사-완료--207-중지--208-not_executed) |
| 표적(207) | 28개 1회: probe M 19/19 통과, X 4 건너뜀, 종료 코드 1·실패 줄 14, 새 경고 0, guard 중지 없음. 2.25× 안쪽 전체 실패 미기록이 단독 실행에서 재현(공유 상태 배제). 15를 기록한 실행 = task 204 이전 시험 소스, 14 = 이후(상관관계, 기전 미확인). 중지. 증거 manifest `763554ba…`. |
| 전체(208) | **NOT_EXECUTED** — 2.25× 차이 미해결, C 7개 결합. |
| 조사(209) | probe 19/19 수락, C 7개 결합 실행 승인. 가장자리 시험 기계어는 모든 빌드에서 같음. 코드 차이는 task 204 시험 4개뿐(가장자리 시험과 무관). 기존 번들 직접 xctest 실행: T201(이전)·T205(이후) **모두 15**, 값 동일. → 14는 이후 번들의 결정적 성질이 아님. 원인 미확립(14 = 이후 빌드의 `swift test` 2/2에서만). 증거 manifest `71015beb…`. [설계 §0.38](PREVIEW-INTEGRATION-DESIGN.md#038-225-단언-기록-차이-조사-task-209210-2026-12-01-209-원인-미확립--210-not_executed) |
| 전체(210) | **NOT_EXECUTED** — 진행 관문 미충족. |
| Engine 회귀(211) | 209 수락·조사 종료, 2.25× 기록 공백 좁은 예외 승인. 전체 1회: 684/684 실행, 통과 521·실패 4·건너뜀 159, M 502+4(건너뜀 0), probe 19/19, 캐시 C 7/7, 수정 4/4, P1 62/62, 새 경고 0, 종료 코드 1·실패 줄 16, guard 중지 없음(컴파일러 685.4 MiB, 772초). 알려진 실패 값 동일, 2.25× 14줄 기록 → 예외 적용. **NO_NEW_REGRESSION_WITH_KNOWN_FAILURES_AND_REPORTING_GAP**(제한된 판정, PASS·수락 아님). 증거 manifest `ea3ae448…`. [설계 §0.39](PREVIEW-INTEGRATION-DESIGN.md#039-보고-공백-예외를-둔-engine-전체-회귀-task-211-2026-12-01-no_new_regression_with_known_failures_and_reporting_gap) |
| 준비(212) | 211 수락(제한된 판정 그대로). 조사·설계만 했다(빌드·fixture 생성·시험·앱 실행 0). `selftest.sh`를 그대로 실행하지 않도록 권고: 저장소 안 쓰기, guard 없는 `swift build`(실패를 가림 → 저장소의 2026-11-04 `otf-dev`로 조용히 대체될 위험), run 폴더 삭제, 시간 초과 때 앱이 남음. 앱 검사 62행 + `otf-dev verify`(export·timed). 재사용 가능: T192 앱(`20d60ee7…`, 서명 OK, 이후 바뀐 것은 앱에 안 들어가는 Engine 시험 4개뿐), T211 `otf-dev`(`5cdc49dd…`), fixture 25개(2026-11-23 62/62 실행 원본과 해시 동일) → **새 빌드·생성 불필요**. 외부 `Results/<ID>/`에서 실행, 증가 약 70 MiB(관리 19.0 GiB). 플래그 꺼짐 계약 = 허용 인수 2개만, 금지 인수·`OTF_*` 환경 검사. [설계 §0.40](PREVIEW-INTEGRATION-DESIGN.md#040-앱-자체-검사-회귀-준비-task-212-2026-12-02-조사설계) |
| 앱 자체 검사(213) | 앱 실행 1회 + verify 1회, 재사용 산출물(T192 앱·T211 `otf-dev`·fixture 25개), 빌드·생성·재시도 0. 사전 점검 PASS, argv는 허용 인수 2개와 정확히 일치. 앱 28.4초 자체 종료, RSS 최대 210.6 MiB, guard 중지 0. **62/62 통과**(이름·순서가 2026-11-23과 같음). verify 종료 0: export 235/235, timed(29.97·VFR) 378/378, 경계·onset 모두 일치. 증가 약 77 MiB. 사후 무결성 OK. 사고: 사후 점검 명령의 경로 실수로 기록 파일 9개가 저장소 루트·fixture 폴더에 쓰였고, 증거 폴더로 옮겨 복구했다(삭제 없음). **PASS_FLAG_OFF_APP_SELFTEST**(두 레인 레거시 범위, 전체 앱 회귀·수락 아님). 증거 manifest `f04b062a…`. [설계 §0.41](PREVIEW-INTEGRATION-DESIGN.md#041-플래그-꺼짐-앱-자체-검사-회귀-task-213-2026-12-02-pass_flag_off_app_selftest) |
| 수락 검토(214) | 문서 작업만. 수락 표 갱신: §0.29의 차단 요소 A3·A15·A16은 범위 안에서 충족(211+213, 198 로컬 R2, 199+200 R3). P2 미완료(A7 드문 취소 NOT_EXERCISED, A10 L-4 측정 0). 213은 유효한 증거로 평가(사고는 결과가 생긴 뒤·증거 폴더 밖, 복구 완료, 절차 위반 기록). 소유자 결정 9개, **권고 = P1 조건부 기술 수락 + P2 미완료 유지**. 최종 수락은 선언하지 않음. [설계 §0.42](PREVIEW-INTEGRATION-DESIGN.md#042-p1p2-기술-수락-검토-task-214-2026-12-02-검토결정-대기) |
| 결정·설계(215) | **소유자 결정: P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED.** P1 한계: A3 나머지는 P3로(플래그 꺼짐/켬), A7 NOT_EXERCISED, A13 INCONCLUSIVE, A14 UNRESOLVED, 물리적 화면 표시 미검증. P1 제품 활성화·공개 Export·Release 배포·최종 수락·커밋은 허용하지 않음. 213 수락(레거시 범위), 사고 재발 방지 기록. L-4 설계: 기존 진단으로는 CIContext 직접 비용을 잴 수 없음(normalizer 생성 끝 시각만 있음, 렌더 시간 없음, RSS는 외부 0.5초 표본). T171 B 재분석: 합성기 생성→normalizer 생성 9.1/22.4/62.2 ms(최소/중앙값/최대) — 섞인 간격이라 비용 증거 아님. 제안: DEBUG 계측 D1–D3(normalizer·CIContext 생성 경계, 첫·이후 렌더 시간) → guarded 빌드 → 격리 세션 1회(SD709+SD601 대조군), 판정 L-4_MEASURED_RECORD(수치 기준 없음). P3 선행 조건 승인, 알려진 실패에 예상 실패 표식 금지, 인프라 백로그 G1–G4 등록. [설계 §0.43](PREVIEW-INTEGRATION-DESIGN.md#043-p1-조건부-기술-수락과-l-4-측정-설계-task-215-2026-12-02-결정-기록--측정-설계-제안) |
| 계측 구현(216) | 소유자 승인(2026-12-06) D1–D5 DEBUG 계측을 소스에만 구현. **컴파일·빌드·시험·앱 실행 0.** D1 normalizer 생성, D2 첫·두 번째 렌더 + 이후 개수/최소/최대/합계, D3 `CIContext(options:)` 초기화 호출만(전체 수명 비용 아님), D4 재구성 시작→계획→P1 선택→설치, D5 `task_info` `phys_footprint` 바이트(프로세스 전체, 실패 시 `unavailable`). 모두 `#if DEBUG` + `-OTFPreviewDiagnostics`일 때만, 새 줄은 `l4 `로 시작하고 기존 줄 형식 불변. 합성기 프로세스 고유 `seq`로 주소 id 재사용 해결. 해시: `SharedFramePreview.swift` `e1fa5a08…`→`9a1da6d0…`, `SourceColorNormalizer.swift` `e566f16f…`→`daca8afd…`, `ProjectStore.swift` `52c6a21c…`→`14591bd1…`. 역적용 사본이 변경 전 해시와 일치, 추가 193줄 모두 DEBUG 안, `git diff --check` 통과. 컴파일 위험: `mach_task_self_` 동시성 경고 가능. [설계 §0.44](PREVIEW-INTEGRATION-DESIGN.md#044-l-4-debug-계측-구현-task-216-2026-12-06-구현--미컴파일--미실행) |
| 빌드(217) | task 216 소스 수준 수락. guarded DEBUG 빌드 **1회: BUILD_SUCCEEDED** — exit 0, 오류 0, guard 중지 없음, 194초, 컴파일러 RSS 표본 1235.6 MiB / getrusage 1237.2 MiB(한도 1280), 트리 1.81 GiB, 저장공간 +399,940 KiB. 경고 41행·고유 31종 = task 192(신규 0, ProjectStore 두 곳은 +20행 이동). 실행 파일 `c3e68ef5…`, debug.dylib `8f91b95f…`, 서명 OK, entitlement T192와 같음, `l4 ` 이벤트 5종·task 216 심볼 포함(정적 검사). 앱 실행·시험 0, L-4 측정 0. 증거 `Results/SpExportE4d-L4Build-T217-01/`(manifest `82dd8bab…`). [설계 §0.45](PREVIEW-INTEGRATION-DESIGN.md#045-l-4-계측-guarded-debug-빌드-task-217-2026-12-06-build_succeeded--실행-없음) |
| 표적 회귀·저장공간(218) | task 217 수락. L-4 측정은 task 219로 번호 변경. 표적 Engine 시험 **1회: PASS_FOCUSED_ENGINE_REGRESSION** — P1 62개(SharedFramePreview 41, SourceColorNormalizer 6, ProductionContentSafety 4, ProductionContentPlanner 1, ExportEndToEnd 7, SpectrumExportEligibility 3) 62/62 통과, 빠짐·건너뜀 0, T211과 같음, 경고 27종 = T211(신규 0), exit 0, 157초, 컴파일러 756.2 MiB, guard 중지 없음. `OTF_*` 세 개만(진단 꺼짐) → **진단 켜짐 경로·전체 Engine 수락·L-4 아님.** 저장공간 관리 기준 승인(30 조사 / 35 소유자 검토 / 39.25 guard, guard 불변, 자동 삭제 없음). 관리 19.87 GiB(정상), 정리 후보 1차 약 6.72 GiB·2차 약 1.16 GiB(읽기 전용, 삭제 0). 증거 `Results/SpExportE4d-L4EngineRegression-T218-01/`(manifest `55299b6f…`). [설계 §0.46](PREVIEW-INTEGRATION-DESIGN.md#046-focused-engine-회귀와-저장공간-검토-task-218-2026-12-06-pass_focused_engine_regression--정리-없음) |
| L-4 측정(219) | task 218 수락. T217 앱 실행 1회(917초, guard 중지 없음): **L-4_MEASURED_RECORD**(검토 항목 있음). 실행 전 절차 수정 — SD709·SD601 fixture는 경로·콜드 관찰만, 반복 측정은 소유자가 고른 긴 영상(P1). 콜드 D3 24.8 ms·첫 렌더 11.4 ms, 반복 D3 중앙값 15.6 ms(n=47)·첫 렌더 3.5 ms, D4 P1 중앙값 36.1 ms·legacy 28.2 ms, D5 사용 불가 0. 합성기 48 생성=분리=해제, 렌더 1,311 실패 0. 소유자 관찰: **편집 때마다 잠깐 검은 화면(P1·legacy 모두)**. 설치 수가 회차의 2배보다 많음(원인 미확인). 성능·P2 수락 아님. 증거 `Results/SpExportE4d-L4Session-T219-01/`(manifest `80b0735a…`). [설계 §0.47](PREVIEW-INTEGRATION-DESIGN.md#047-l-4-m2-런타임-측정-세션-task-219-2026-12-06-l-4_measured_record--검토-항목-있음) |
| 검은 화면·초과 설치 조사(220) | task 219 L-4_MEASURED_RECORD 수락, **CIContext 비공유 유지**(공유·최적화 보류, L-4 성능 수락 PENDING). 읽기 전용 조사: 초과 설치 8개는 별개의 편집 명령(명령↔설치 62:62, 중복 재구성 0; B1 12쌍·B2 11쌍 확인, B3 6쌍 추정), 키 귀속 불가. 검은 화면은 자르기·되돌리기가 덮개(무대) 없이 항목을 바꾸는 공통 경로가 가장 가능성 높은 원인(추정, 지속 시간 미측정). P1은 그 구간에 CIContext 초기화·첫 렌더를 더한다. 파일 선택 UX 결함 후보 등록(로그상 프로젝트 열기 창 1회 표시·취소, 원인 미지정). 증거 `Results/SpExportE4d-PreviewBlackout-T220-01/`. [설계 §0.48](PREVIEW-INTEGRATION-DESIGN.md#048-프리뷰-검은-화면과-초과-재구성-조사-task-220-2026-12-06-읽기-전용-조사--원인-추정) |
| 재현 자체 검사(221) | task 220 수락(검은 화면 원인 UNCONFIRMED, 초과 재구성 조사 종료·명령 귀속 미상). DEBUG 자체 검사 `BlankReproSelfTest`(`-OTFBlankReproTest`) 구현: P1·legacy × 정지·재생 × Split·Undo 8조합 × 5 = 40작업, 기존 4 ms 빈 표본 정의, 사전 200 ms·완료(제한 5초)·사후 300 ms 창, REPRODUCED/NOT_REPRODUCED/INCOMPLETE/NOT_RUN. 새 파일 1개 + `OnTheFrameApp.swift` DEBUG 분기 4줄(고정 소스 해시 1개 바뀜). **미컴파일·미실행·재현 안 함.** [설계 §0.49](PREVIEW-INTEGRATION-DESIGN.md#049-splitundo-빈-화면-재현-자체-검사-구현-task-221-2026-12-06-debug-자체-검사-구현--미컴파일--미실행) |
| 재현 검사 빌드(222) | task 221 수락. guarded DEBUG 빌드 1회 **BUILD_SUCCEEDED**: 194초, 컴파일러 최대 1225.7 MiB, 트리 1.81 GiB, 관리 저장공간 20.55 GiB, 경고 41/31로 T217과 같음(새 경고 0). 새 자체 검사 파일이 컴파일·dylib에 포함되고 서명·entitlement 정상. 실행 파일 `94514b17…`. **앱 실행·fixture 생성·재현 안 함.** [설계 §0.50](PREVIEW-INTEGRATION-DESIGN.md#050-재현-자체-검사-guarded-debug-빌드-task-222-2026-12-06-build_succeeded--실행-안-함) |
| 자동 재현(223) | task 222 수락. 임시 파일 삭제 사건 기록, 재발 방지(정리·삭제 금지). fixture 1회 생성(br-SD709 `5b0e4e0b…`, br-SD601 `1a6e4b08…`), 자동 실행 1회(37.6초, guard 중지 없음). **40/40 REPRODUCED(대리 지표), 8/8 조합**, INCOMPLETE·NOT_RUN 0, 모두 키 이벤트 경로. 빈 표본은 모두 새 항목 준비 거짓 상태다. P1 7–9개(연속 약 28 ms), legacy 2–4개(약 8 ms). 물리 화면·원인은 **미확정**. [설계 §0.51](PREVIEW-INTEGRATION-DESIGN.md#051-splitundo-빈-화면-자동-재현-실행-task-223-2026-12-06-4040-reproduced대리-지표--원인-미확정) |
| 교정 설계(224) | task 223 수락(가설은 지지됨·미확정). 덮어쓰기 사건 기록, 재발 방지(증거 덮어쓰기 금지, 새 경로). A안(기존 still-cover를 Split·Undo·Redo에 재사용) 권장. B안(이중 플레이어 사전 준비)은 범위 밖. 변경 경계: `ProjectStore` 분할 클립 분기·undo·redo(영상 입력이 바뀐 경우만), 영상 없는 항목 즉시 해제, 덮개 중 다른 프레임 탐색 시 해제. `PlayerNSView`는 준비 상태 항목 소유 확인. 시간 상한 값은 소유자 결정. **미구현·원인 UNCONFIRMED.** [설계 §0.52](PREVIEW-INTEGRATION-DESIGN.md#052-프리뷰-연속성-교정-설계-task-224-2026-12-06-설계-제안--미구현) |
| 교정 구현(225) | task 224 설계 수락, A안 구현(B안 보류). 영상 클립 Split·Undo·Redo에서 영상 입력이 바뀐 경우만 편집 뒤 재생 헤드 프레임 덮개 → 새 항목 교체 → 설치 회차가 소유한 표시 준비 뒤 해제(`ready`). 덮개 상한 **1000 ms**(단조 시계, 무대 회차 소유, 연장 없음, 안전 상한), 해제 이유 구분(`audioOnly`·`timeout`·`failure`·`seek`·`image`·`emptyTimeline`·`project`). 강화한 해제 조건을 Transform 덮개에도 적용. DEBUG G4 검사 `CoverContinuitySelfTest`(`-OTFCoverContinuityTest`, S1–S12), 프레임 번호 fixture 설계(생성 안 함). 해시: ProjectStore `9431cbfc…`, ContentView `d4454de1…`, OnTheFrameApp `0ce0961d…`, 새 파일 `e784fc0a…`. **미컴파일·미실행, Preview correction RUNTIME_UNVERIFIED, 원인 UNCONFIRMED.** [설계 §0.53](PREVIEW-INTEGRATION-DESIGN.md#053-프리뷰-연속성-교정-구현-task-225-2026-12-07-구현정적-검토--미컴파일미실행--runtime_unverified) |
| 교정 빌드(226) | task 225 소스 수준 수락. guarded DEBUG 빌드 1회 **BUILD_SUCCEEDED**: 206초, 컴파일러 최대 1225.2 MiB, 트리 1.81 GiB, 관리 저장공간 21.56 GiB, 경고 41/31로 T222와 같음(새 경고 0, 기존 경고 3개 줄 이동). 교정·G4 검사 심볼은 `OnTheFrame.debug.dylib`에 포함, 서명·entitlement 정상. 실행 파일 `efde50fc…`, dylib `a0b3ac28…`. 고정 소스 14개. **앱 실행·fixture 생성 안 함, RUNTIME_UNVERIFIED.** [설계 §0.54](PREVIEW-INTEGRATION-DESIGN.md#054-프리뷰-연속성-교정-guarded-debug-빌드-task-226-2026-12-07-build_succeeded--실행-안-함--runtime_unverified) |
| 교정 검증(227) | task 226 수락. T226 앱 재사용(빌드 0), T223 fixture 격리 복사(해시 동일). 실행 전 정적 발견: 덮개 경로는 generation +2, BlankRepro는 +1일 때만 NOT_REPRODUCED → 소유자 결정으로 계약 그대로 G1 1회. G1: 39.6초, guard 중지 없음, 빈 표본 **모든 작업 0**(T223 224개), 그러나 **40/40 INCOMPLETE**(사유 `generation delta 2`뿐), 입력 **direct-store-action 40/40**(앱 미활성 `appActive=false`, 원인 UNCONFIRMED). **G1 FAIL → 게이트 미충족, 번호 fixture·G4 NOT_RUN.** G2 덮개 40/40, 교체 전 37/40(3 NOT_ESTABLISHED), 이른 해제 0, timeout은 시간으로 배제, 해제 이유 NOT_ESTABLISHED. G3 명령→교체 P1 36.1/23.4, legacy 34.7/22.9 ms(중앙값 T227/T223, RECORD). 저장공간 +0.31 GiB(21.86 GiB). 증거 `Results/SpExportE4d-CoverFixVerify-T227-01/`(manifest `3e19ba5f…`). **ACCEPTANCE_PENDING.** [설계 §0.55](PREVIEW-INTEGRATION-DESIGN.md#055-프리뷰-연속성-교정-검증-task-227-2026-12-07-g1-fail--진행-게이트-미충족--g4-not_run--acceptance_pending) |
| 계약 설계(228) | task 227 수락, **T227 G1 FAIL 유지**(빈 표본 224 → 0 관측도 보존). 읽기 전용 조사·설계만(빌드·실행 0). generation +2 = `stillRebuild` 무효화 전용(재구성 없음) + `timelineChanged` 재구성 1개. T227 원시 표본 40/40에서 `g0+1` 적용 0, 새 항목은 `g0+2`에서만, 교체 1회. 의도된 설계, 제품 의미 불변 권고. 대체·늦은 callback 실행 안전성 NOT_ESTABLISHED. 제안: 별도 `-OTFBlankReproV2Test`/`blankrepro-v2`(v1 불변, 경로 `cover`에서 정확한 전이 g0→g0+1(invalidate)→g0+2(timelineChanged), 설치 1·버림 0, show<install≤KVO, `release:ready`), 키보드 준비 관문(활성·맨 앞 pid·키 창·`editorAcceptsShortcuts`·탐침 키, 실패 시 NOT_RUN, 직접 경로 금지), DEBUG trace(ProjectStore·PlayerNSView·KeyRouting). 위험 H-1·H-2·H-3(미검증). T227 활성화 실패 원인 UNCONFIRMED. [설계 §0.56](PREVIEW-INTEGRATION-DESIGN.md#056-blankrepro-v2-계약과-키보드-준비-설계-task-228-2026-12-07-설계-제안--미구현--t227-g1-fail-유지) |
| v2 구현(229) | task 228 수락. DEBUG 소스·문서만(컴파일·빌드·시험·실행 0). 새 파일: `BlankReproV2SelfTest.swift` `a01aef1b…`(`-OTFBlankReproV2Test`, `blankrepro-v2`, 덮개 경로 정확한 전이, `v1RuleOutcome` 병기, G1 v2 PASS = 40/40 NOT_REPRODUCED·키 확인·세션 실패 0·trace 손실 0), `KeyboardReadiness.swift` `d7f70561…`(`EditTrace` 16,384개 상한·손실 보고, 10초 준비 관문·V 탐침·키마다 확인, ACTIVATION_FAILED / FOCUS_LOST / KEY_NOT_ROUTED, 직접 경로 없음). 추가만(역적용 해시 확인): `ProjectStore` `95818c47…`, `ContentView` `6b3ec1c3…`, `KeyRouting` `934a56f8…`, `OnTheFrameApp` `53462cce…`(실행 분기). G4 `CoverContinuitySelfTest` `f72e2cc8…`(`covercontinuity-v2`: 준비 관문, S2·S8 H-2 검사, S2b·S3b·S6b, H-3 요약, 창 미진입은 NOT_EXERCISED). v1 `056635e8…`·LaneSelfTest 불변. A-010: LayerDiag 조건부 적합(덮개 경로 아님, P1 인수 없음, 시간 원점 대략, `layer-diag.sh`는 그대로 사용 불가). [설계 §0.57](PREVIEW-INTEGRATION-DESIGN.md#057-blankrepro-v2키보드-준비g4-보강-구현-task-229-2026-12-07-debug-소스-구현--정적-검토만--컴파일실행-0--acceptance_pending) |
| v2 빌드(230) | task 229 소스 수준 수락. 고정 목록 17개로 정정("16"은 보고 오류, 경로·전체 해시 대조). guarded DEBUG 빌드 1회 **BUILD_SUCCEEDED**: 종료 0, 오류 0, 207초, 컴파일러 RSS 최대 1,266,144 KiB(한도 1280 MiB 대비 여유 약 43.5 MiB), 트리 1.82 GiB, guard 중지 없음, 저장공간 +0.38 GiB(22.24 GiB). 경고 41/31로 T226과 같고 새 경고 0(기존 코드 3곳만 줄 이동). 정적 포함 확인: v2·준비 관문·trace·G4 15개 시나리오·v1·L-4. 서명 유효, entitlement T226과 같음. 앱 `4d3603b3…`, dylib `328c40fb…`. 증거 `Results/SpExportE4d-V2Build-T230-01/`(manifest `3b9acaec…`, 93개). 실행 0. [설계 §0.58](PREVIEW-INTEGRATION-DESIGN.md#058-blankrepro-v2-guarded-debug-빌드-task-230-2026-12-07-build_succeeded--새-경고-0--실행-0--acceptance_pending) |
| v2 검증(231) | task 230 수락. G1 v2 1회(T230 앱, 3.1초): 창 준비 조건은 모두 참, V 탐침 `PROBE_FAILED` → **G1 v2 FAIL**, 40/40 NOT_RUN. trace상 탐침 키는 KeyRouting `localMonitor`에서 consumed됐다. 확인 코드가 timestamp를 Double 비트로 정확히 비교했고, 이벤트 값이 정수 ns로 반올림돼 1 ULP 차이로 놓쳤다(DEBUG 검증 도구 결함, 판정 유지, v2·G4 모든 키에 같은 비교 사용). 게이트 미충족 → fixture·G4 NOT_RUN. 증거 `Results/SpExportE4d-V2Verify-T231-01/`(manifest `bee5d632…`, 65개). [설계 §0.59](PREVIEW-INTEGRATION-DESIGN.md#059-blankrepro-v2조건부-g4-검증-task-231-2026-12-07-g1-v2-failprobe_failed--게이트-미충족--fixtureg4-not_run) |
| 키 대조 수정(232) | task 231 수락(G1 FAIL 유지). DEBUG 전용 수정: `KeyboardReadiness.swift` `0ade353a…`, `BlankReproV2SelfTest.swift` `fb8071f0…`, `CoverContinuitySelfTest.swift` `048ab9b7…`, 새 `KeyMatchRegression.swift` `b38b7b5d…`(고정 목록 18). 보낸 쪽은 이벤트 자신의 timestamp, 양쪽 정수 ns 정규화(허용 오차 없음), 코드·수정 키·작업 id·순서·재사용 금지로 귀속한다. 회귀 사례 35줄(미실행)은 준비 관문 전에 실행되고, 실패 시 `MATCHER_REGRESSION_FAILED`. 정적 검토 PASS. guarded 빌드 1회 **BUILD_SUCCEEDED**: 오류 0, 경고 41/31로 T230과 같음, RSS 1231.3 MiB, 213초, +0.39 GiB. 앱 `228599c7…`, dylib `875fd644…`. 증거 `Results/SpExportE4d-KeyMatchBuild-T232-01/`(manifest `c673bb87…`, 120개). 실행 0. [설계 §0.60](PREVIEW-INTEGRATION-DESIGN.md#060-키-이벤트-대조-수정과-guarded-debug-빌드-task-232-2026-12-07-debug-구현--정적-검토-pass--build_succeeded--회귀-사례-미실행--실행-0) |
| 키 대조 검증(233) | task 232 수락. G1 v2 1회(T232 앱, 32.7초): 회귀 35/35 PASS, 준비 READY, 탐침 consumed 귀속. **G1 v2 FAIL**: 23/40 NOT_REPRODUCED, 17/40 INCOMPLETE(`KEY_NOT_ROUTED: missing`), Space 실패 11. 원인은 검증 도구 결함이다(기록은 ns 버림, 대조기는 반올림. 소수 부분 0.67인 키 17개 모두 1 ns 차이, 실제로는 consumed되고 편집도 적용됨). 제품 기록 40/40: 빈 표본 0(T223 224), 정확한 +2, g0+2 재구성 1회, `ready`, timeout 0, 순서 유효, 이전 deadline은 모두 staleToken. G3(ms, v2/T223): P1 명령→완료 75.65/75.61, legacy 75.93/75.17. 게이트 미충족 → G4 NOT_RUN. 증거 `Results/SpExportE4d-KeyMatchVerify-T233-01/`(manifest `31ffc8f4…`, 64개). [설계 §0.61](PREVIEW-INTEGRATION-DESIGN.md#061-키-대조기-회귀와-조건부-preview-검증-task-233-2026-12-07-회귀-3535-pass--준비-ready--g1-v2-fail검증-도구--게이트-미충족--g4-not_run) |
| 버림 규칙 수정(234) | task 233 관측 수락(G1 v2 FAIL 유지). 말뭉치: 쌍 42개(T231 탐침, T233 탐침, Split/Undo 23 수락·17 거부), Space 20개(기록만, 보낸 값은 미보존). 전달 변환 `trunc(t×1e9)` 42/42, 기록 `Double(N)/1e9` 62/62. `KeyMatch`: 보낸 쪽 버림, 기록 쪽 정확 표현만 받음. 회귀 v2 109행(미실행). 빌드 1회 성공(210초, 컴파일러 1232.1 MiB, 경고 41/31로 T232와 같음). 실행 파일 `7e5b724d…`, dylib `98bf9b2c…`. 증거 `Results/SpExportE4d-KeyMatchTruncBuild-T234-01/`(manifest `582605c7…`, 132개). [설계 §0.62](PREVIEW-INTEGRATION-DESIGN.md#062-timestamp-버림-규칙-수정과-실제-이벤트-회귀-task-234-2026-12-07-debug-구현--말뭉치-일관--정적-검토-pass--build_succeeded--회귀-v2-109행-미실행--실행-0) |
| 대조기·Preview 검증(235) | task 234 수락. 회귀 v2 109/109 ×2, READY ×2. **G1 v2 PASS**: 40/40 NOT_REPRODUCED, 키 입력 40/40(2/3 분류 11개 포함), 빈 표본 0, 세션 실패 0. G2 PASS, G3 RECORD(P1 명령→완료 75.56/75.61 ms). 게이트 통과 → 번호 fixture 생성 1회, 검증 36/36 PASS. G4: PASS 11, FAIL 2(S3b 이전 프레임 덮개가 탐색 뒤 표시, 두 경로; S5 해제 이유 ready≠audioOnly), INCOMPLETE 1(S2b), RECORD 1(S11). 디코드 번호 일치 14/14. uptime 위험 구간 밖. 증거 `Results/SpExportE4d-KeyMatchTruncVerify-T235-01/`(manifest `9f2304a7…`, 123개). [설계 §0.63](PREVIEW-INTEGRATION-DESIGN.md#063-실제-이벤트-대조기와-조건부-preview-검증-task-235-2026-12-07-회귀-109109-2--g1-v2-pass--게이트-통과--번호-fixture-pass--g4-pass-11--fail-2--incomplete-1--record-1) |
| 덮개 경합 설계(236) | task 235 관측 수락. 읽기 전용. S3b 원인: `seek(to:)`의 덮개 해제 조건이 `stillReleaseGeneration != nil`뿐이라 디코드 중 덮개가 남고, 완료 때 token만 확인해 frame 90 덮개가 표시된다(소스 확인, 화소 미관측). 같은 계열이 S2b에도 있다(Undo 뒤 Split 덮개 표시). 제안: 상한 1회 재목표, 두 번째는 기존 seek 버림. S5: planner가 등록된 영상 미디어로 검정 영상을 만들어 `hasVideo=true` → `ready`. 검사 가정 불일치이며 audioOnly 분기 미도달(S5a/S5b 분리 제안). S2b: Undo가 직접 재구성 경로라 INCOMPLETE를 유지한다(Split→Delete와 DEBUG 디코드 보류 제안). S9/S10은 회복만, S11은 RECORD. 증거 `Results/SpExportE4d-CoverRaceDesign-T236-01/`(manifest `72918d69…`, 29개). [설계 §0.64](PREVIEW-INTEGRATION-DESIGN.md#064-덮개-경합-교정-설계와-g4-실패-분석-task-236-2026-12-07-읽기-전용--설계-제안--구현-없음) |
| 덮개 경합 교정(237) | task 236 설계 수락. 제품: `ProjectStore.swift` `ab7016f0…`(덮개 요청 소유 `CoverRequest`, 활성화 직전 재검증, begin 전 요청 번호 증가, 상한 1회 재목표, `cover.fallback`, `coverFollowSeek`), `InteractivePreview.swift` `a9ee8ce4…`(DEBUG `decodeHoldForTest`, 기본 nil). 검증: `CoverContinuitySelfTest.swift` `dbc2c03f…`(`covercontinuity-v3`, 18개 시나리오, 보류 ≤ 400 ms, `deliberateDelay`는 G3 제외). ContentView는 그대로. 정적 검토 PASS. guarded DEBUG 빌드 1회 **BUILD_SUCCEEDED**: 216초, RSS 최대 1,259,968 KiB, 경고 41/31(새 0), 실행 파일 `7a24d70b…`, dylib `63b641dd…`. 실행 0. git status 26(+InteractivePreview). 위험: 디코드 상한 없음, fallback 노출, 직접 재구성 선설치 가능, 재생 시작은 fallback. S2b `undoUndo` 추가는 소유자 수락 대상. 증거 `Results/SpExportE4d-CoverRaceBuild-T237-01/`. [설계 §0.65](PREVIEW-INTEGRATION-DESIGN.md#065-덮개-경합-교정-구현과-guarded-debug-빌드-task-237-2026-12-07-소스-구현--정적-검토-pass--build_succeeded--새-경고-0--실행-0--acceptance_pending) |
| 교정 실행 검증(238) | task 237·`undoUndo` 수락. T237 앱 세션 2회(G1 36.2 s, G4 45.0 s, guard 정지 0). 대조기 109/109 ×2, READY ×2. **G1 v2 PASS**: 40/40 NOT_REPRODUCED, 키 40/40, blank 0, ready 40, timeout 0, 교정 경로 요청·활성화 40·거부/다시 만들기/fallback 0. G2 PASS. G3 RECORD(P1 완료 75.78 ms vs T235 75.56). 게이트 통과. **G4 v3**: 검사 299(PASS 226, RECORD 70, INCOMPLETE 2, NOT_RUN 1, FAIL 0); 시나리오 PASS 15 / INCOMPLETE 2(S2b, S5b) / RECORD 1(S11). S3b PASS(frame 200만 활성화, 디코드 200). S3c fallback PASS·blank 7/2(부정 증거). S2b splitDelete PASS, undoUndo 대체 PASS·latestFrame INCOMPLETE ×2. S5a PASS, S5b NOT_RUN(경로 `legacyFlagDisabled`, 검사 기대 불일치). 디코드 번호 16/16. T235 fixture 검증 수 34/34로 정정 기록. 증거 `Results/SpExportE4d-CoverRaceVerify-T238-01/`. [설계 §0.66](PREVIEW-INTEGRATION-DESIGN.md#066-덮개-경합-교정-실행-검증-task-238-2026-12-07-대조기-109109-2--g1-v2-pass--게이트-통과--g4-v3-pass-15--incomplete-2--record-1--fail-0) |
| 연속성 설계(239) | 읽기 전용(소스·빌드·실행 0). S3c 원인: 같은 차례 연속 탐색 → 상한 1 fallback → 덮개 없는 교체 → 새 항목 준비 전 blank. S3는 의도한 정확성 우선 버림. 권장(제안) 최신 요청 합치기. S2b 공백 원인 = frame 130 fixture 검정 구간. S5b = 검사 사전 조건 오류(소리만 계획은 P1 선택 건너뜀 → `legacyFlagDisabled`), audioOnly 해제는 소스상 도달 가능(미실행). S11 기준 선택 근거 없음(색 첨부 미기록). T235 34/34 재확인. T238 G4 준비 중 입력 있음. 저장공간 27,822,104 KiB. 증거 `Results/SpExportE4d-ContinuityDesign-T239-01/`. [설계 §0.67](PREVIEW-INTEGRATION-DESIGN.md#067-반복-탐색-연속성과-남은-g4-증거-설계-task-239-2026-12-07-읽기-전용--설계-제안--구현-없음) |
| 합치기 구현·빌드(240) | task 239 수락. `ProjectStore.swift`: 같은 차례 탐색 합치기(main queue 재목표 하나, 실행 때 소유 재확인)와 타임라인 변경 즉시 재검증. 상한 1·fallback·S3·1000 ms 유지, 새 시간 정책 없음. `CoverContinuitySelfTest.swift`: G4 v4 19개(S3c 합치기, S3d 다른 차례, S2b/S2c 즉시 재검증, undoUndo frame 100, S5b 사전 조건, S11 색 첨부, S9/S10 레이어 전이). 정적 검토 PASS. 빌드 1회 **BUILD_SUCCEEDED**, 219 s, 컴파일러 최대 1,268,176 KiB, 새 경고 0. 실행 파일 `9ce30a1b…`, dylib `6b10c277…`. 실행 0. 증거 `Results/SpExportE4d-CoalescedSeekBuild-T240-01/`. [설계 §0.68](PREVIEW-INTEGRATION-DESIGN.md#068-같은-차례-탐색-합치기와-g4-v4-검증-정교화-task-240-2026-12-07-구현--정적-검토-pass--build_succeeded--새-경고-0--실행-0--acceptance_pending) |
| 합치기 실행 검증(241) | task 240 수락. 사전 점검 PASS(T240 앱·소스 336·manifest T192–T240·G4 v4 19개, T240 manifest 제외 감사). G1 준비 관문: 소유자 확인 뒤 20초 지연, 60초 안에 HIDIdleTime 최대 8.17초(기준 ≥ 20초) → **PREPARATION_FAILED**, 앱 실행 0, 재시도 없음, HID 출처 추정 없음. 대조기·G1–G4 NOT_RUN. 저장공간 28,582,648 KiB. 증거 `Results/SpExportE4d-CoalescedSeekVerify-T241-01/`. [설계 §0.69](PREVIEW-INTEGRATION-DESIGN.md#069-같은-차례-탐색-합치기-실행-검증--준비-관문-미충족-task-241-2026-12-07-preparation_failed--앱-실행-0--matcherg1g4-not_run) |
| 합치기 실행 재시도(242) | T241 결과 수락. 사전 점검 PASS(T240 앱·소스 336·manifest T192–T241, G4 v4 19개). fixture: T241 복사본 읽기 전용 재사용 불가 판단(sandbox 범위·결과 쓰기 위치) → T223 원본에서 새 복사(+325,956 KiB). 준비 관문: 시작 시 idle 8.36초, 20초 지연 뒤 77회 관측, 최대 10.10초, 재시작 19회 → **PREPARATION_FAILED**, 앱 실행 0, 재시도 없음. 대조기·G1–G4 NOT_RUN. 저장공간 28,908,604 KiB. 증거 `Results/SpExportE4d-CoalescedSeekVerify-T242-01/`. [설계 §0.70](PREVIEW-INTEGRATION-DESIGN.md#070-합치기-실행-검증-재시도--준비-관문-재미충족-task-242-2026-12-07-preparation_failed--앱-실행-0--matcherg1g4-not_run) |
| 합치기 실행 검증(243) | HIDIdleTime 관문 폐지(참고 기록만), 묶음 개발 방식 승인. T240 앱 2세션: 대조기 109/109 ×2, G1 v2 PASS(40/40, blank 0), G2 PASS, G3 COMPLETE, 진행 PASSED. G4 v4 검사 355개(PASS 262, RECORD 87, INCOMPLETE 2, FAIL 4), 시나리오 PASS 17·S2b FAIL(도구 기준 시각 결함; 원시 trace는 즉시 재검증·덮개 선행·blank 0)·S11 RECORD. S3c 합치기 PASS(blank 0), S3d fallback PASS·연속성 부정 7/2, S3 노출 10/4, S5b audioOnly PASS, undoUndo 디코드 100. 저장공간 29,882,572 KiB. 증거 `Results/SpExportE4d-CoalescedSeekVerify-T243-01/`. [설계 §0.71](PREVIEW-INTEGRATION-DESIGN.md#071-합치기-실행-검증--g1-pass-g4-v4-실행-task-243-2026-12-0708-g1-pass--g4-17-pass--s2b-도구-결함-fail--s11-record--acceptance_pending) |
| 연속성 마무리 묶음(244) | T243 수락, 상한 2회 승인, 일상 결함 자율 수정·최종 G4 계속 승인. 빌드 1차 FAILED(actor 격리, 보존) → 2차 SUCCEEDED → 3차 SUCCEEDED(S2b 도구 수정). 2차 앱 G4: 412검사, S2b P1 `deleteAnchor` 도구 결함 FAIL 1(보존). 3차 앱 2주기: G1 PASS, G4 ACTIVATION_FAILED(보존). **최종 G4(T244-03 앱, 실행 1회, 회복 실행 미사용): READY, 대조기 109/109, 413검사 PASS 318·RECORD 95·FAIL 0·NOT_EXERCISED 0, 19/19.** S2b P1·legacy PASS, S3 blank 0/205, S3d blank 0/121, exhaustion 상한 2·fallback·디코드 300(blank 6/2 RECORD), 디코드 22/22. 저장공간 33,651,584 KiB(30 GiB 초과, 35 GiB 미만). 증거 `Results/SpExportE4d-ContinuityPackage-T244-01/`~`-04/`. [설계 §0.72](PREVIEW-INTEGRATION-DESIGN.md#072-연속성-마무리-묶음--최종-g4-v5-1919-실행-완료-s2b-정정s3s3d-연속성-확인-task-244-2026-12-08-g1-pass-2--최종-g4-fail-0--이전-failactivation_failed-보존--acceptance_pending) |
| 브랜치 축소(248 계속) | 활성 브랜치는 `main`과 `feature/export-integration` 두 개다(로컬·원격). `feature/spectrum-effects`(`198e821`)는 `feature/export-integration`의 조상이고 빠진 커밋이 0개임을 확인한 뒤 로컬(비강제)·원격에서 삭제했다. `feature/spectrum-preview-controls`(`8c84134`, 다른 곳에 없는 WIP 1커밋)는 주석 태그 `archive/spectrum-preview-controls-wip`로 원격에 보존하고, 태그가 그 커밋을 가리키는 것을 확인한 뒤 삭제했다. 로컬 삭제는 git이 병합되지 않은 브랜치로 판단하므로 `-D`를 썼다. main 병합·이력 재작성은 없다. 아래 행의 브랜치 목록은 당시 기록이다. |
| 기준(248 마무리) | 작업 브랜치는 `feature/export-integration`(`198e821`에서 시작, upstream `origin/feature/export-integration`)이다. `feature/spectrum-effects`는 `198e821`에 고정. 원격 브랜치는 main, feature/spectrum-effects, feature/spectrum-preview-controls(WIP 백업 `8c84134`), feature/export-integration 네 개다. local main `44943ea`는 갱신하지 않았다. `.claude/settings.json`은 커밋하지 않은 로컬 설정이다. |
| 정리 실행(248) | **정리 실행(소유자 승인 2026-12-08, 같은 task 248):** 승인된 목록 613항목을 삭제 직전에 다시 확인했다(경로·크기·해시·남는 사본·심볼릭 링크·열린 파일·프로세스). 제외된 항목은 0이다. D-059 원장을 먼저 기록하고 A 78·S 39·X 3·B 430·C 63을 모두 삭제했다. 관리 예산 합산은 33.36→13.56 GiB, Archives는 23.78→14.88 GiB, 볼륨 사용량은 25.12 GiB 줄었다(실측). 과거 manifest는 고치지 않았다. 기준선에서 OK였던 항목 중 승인된 퇴역은 294개(manifest 47개)이고 예상 밖 새 실패는 0개다. 이전부터 있던 MISSING·MISMATCH는 그대로다. B4 앱 해시·서명, canonical fixture(T223·T235), 실미디어 A/B, runner 원본, tone 원본, 남는 사본 26개가 모두 일치했다. 병합된 브랜치 5개를 로컬(비강제)·원격에서 삭제했고, `feature/spectrum-preview-controls`를 원격에 백업했다. `feature/export-integration`을 `198e821`에서 만들어 push하고 upstream을 설정했다. main은 그대로다. 증거는 `Results/Maint-T248-02/`(cleanup-ledger-T248-final.tsv)에 있다. [설계 §0.77](PREVIEW-INTEGRATION-DESIGN.md#077-task-248--저장소-체크포인트와-저장공간-정리-제안-2026-12-08) |
| 저장소 체크포인트·정리 제안(248) | 소유자가 Task 247과 D-057·D-058을 수락했다. 커밋은 `5b15453`(B4 소스 57개, `SharedFramePreview.swift` 끝 빈 줄만 제거)과 `caf929e`(task 148–247 문서)다. 이 문서 갱신 커밋과 push 결과, 원격 SHA는 `Results/Maint-T248-01/`에 기록한다. `.claude/settings.json`은 커밋하지 않았다. 저장공간은 조사만 했다(관리 33.33 GiB, Archives 23.78 GiB). 삭제 목록은 등급 A/B/C/S/X, 정리 원장 정책은 D-059다. 브랜치 감사 결과 고유 커밋이 있는 브랜치는 이 브랜치와 `feature/spectrum-preview-controls`(원격 없음)이고, 병합된 5개는 삭제 후보다. 빌드·실행·새 시험은 없다. [설계 §0.77](PREVIEW-INTEGRATION-DESIGN.md#077-task-248--저장소-체크포인트와-저장공간-정리-제안-2026-12-08) |
| 끊김 없는 소리·영상 편집(247) | D-057(정확히 이어지는 소리 조각 한 구간 계획, D-054 개정)·D-058(⌘K 대상 규칙 ①–⑤, Spectrum 선택 보완) 구현(소스, 커밋 없음). Engine E4 134 실패 0·E6 10/10(E1 컴파일·E2 조사·E3·E5 시험 결함 보존). PCM 대조 재현 5 동일·판정 불가 2. 빌드 B1–B4(계획 2 + 교정 2) 성공(최종 실행 파일 `ea033b34…`, debug.dylib `c01878e6…`, 경고 41 = 이전 집합). Split 자체 검사 58/58 ×2, 회귀 PASS(앱 자체 검사 B1 61/62 계약 변경 보존 → B2 63/63), G1 PASS, G4 FAIL 0. 10i NOT_RUN(진단 구성 미컴파일). 소유자 수동 20/20 PASS → R-52 검증 범위 안 수락, R-55 수락. Engine 캐시 13개 삭제(소유자 승인), 관리 저장공간 33.37 GiB. 미디어 사본 해시 동일. 증거 `Results/SpExportE4d-SeamlessAV-T247-*/`·`SpExportE4d-Manual-T247-M/`(manifest-T247). [설계 §0.76](PREVIEW-INTEGRATION-DESIGN.md#076-task-247--소리-포함-끊김-없는-split과-cmd-k-대상-선택-소유자-수동-20-pass-2026-12-08) |
| 246 계속·수동 수락 | D-056(끝 위치 Preview = 마지막 유효 프레임) 구현, P1 Split 시험 결함 수정. Engine E7(설계 결함·구현 결함 1, 보존)→E8 115(알려진 기존 실패만)·E9 114/114. 빌드 B4·B5(교정 1/2) 성공(최종 실행 파일 `2d11e001…`, debug.dylib `b227be7c…`, 경고 41 = 이전 집합). 앱 endframe P1·legacy 7/7(B4 a1 6/7 측정 공백 보존), Split 30/30 ×2, 회귀 PASS, G1 PASS, G4 FAIL 0(이전 FAIL 2 보존). 소유자 수동 legacy·P1 각 3 PASS/1 FAIL(소리 있는 영상 재생 중 Split FAIL). R-52 부분 충족, R-53·R-54 범위 안 수락, R-55 ⌘K 후보. 미디어 사본 해시 동일, 원본 재확인 NOT_RUN. 관리 저장공간 32.37 GiB. 증거 `Results/SpExportE4d-Integrated-T246-*/`·`SpExportE4d-Manual-T246-M/`(manifest v2). [설계 §0.75](PREVIEW-INTEGRATION-DESIGN.md#075-task-246-계속--끝-위치-표시-교정-r-52-부분-수락-r-53r-54-범위-내-수락-소유자-수동-6-pass--2-fail-2026-12-08) |
| 통합 편집 경험 개선(246) | R-52·R-54·R-53 구현(소스, 커밋 없음). 소유자 결정: 소리 걸린 Split은 기존 경로(D-054), E3 추가 실행 1회. D-053(D-020 끝 길이 개정)·D-055(Analog Both, 형식 12). 빌드 B1–B3 성공(최종 실행 파일 `9a0c926a…`, debug.dylib `34956490…`, 경고 41 = 이전 집합). Engine E3 181/181·E5 115(건너뜀 11, 기존)·E6 123/123. 앱: Split legacy 30/30·P1 29/30(시험 결함 1 INCOMPLETE), 회귀 PASS, 자체 검사 62/62, G1 PASS, G4 FAIL 2(S2b 끝 위치 표시, 열린 발견). 소유자 수동 재시험 대기. 증거 `Results/SpExportE4d-Integrated-T246-*/`(manifest `d511c2b7…`). [설계 §0.74](PREVIEW-INTEGRATION-DESIGN.md#074-통합-편집-경험-개선--r-52-영상-split-유지소리-split-기존-경로-r-53-끝-길이-자동-정리-r-54-analog-both형식-12-task-246-2026-12-08-구현--자동-검증--g4-끝-위치-fail-2--소유자-수동-대기) |
| 통합 회귀·실제 영상 확인(245) | T244 수락. **G5 7/7 PASS**(T244-03 앱, 각 1회, 독립 검증기 4 PASS, 자막 suite NOT_RUN). 수동(소유자 영상 격리 사본 2개): **M1(P1) 9 PASS / 1 FAIL, M2(legacy) 8 PASS / 1 FAIL / 1 NOT_TESTED(자막)**. FAIL은 그룹 2 Split 덮개 구간의 위치 이동(두 경로)과 밝기 증가(P1만)다. DEBUG 측정 빌드 2회(1차 측정 도구 결함 보존, 2차 20사례): 층 배치·렌더 내용 위치 (0,0)·프레임 동일. 재생 중 Split 정지는 기존 `pauseForEdit`. 원인 미확정, 제품 변경 없음. 저장공간 33.85 GiB. 증거 `Results/SpExportE4d-G5Manual-T245-01/`, `…-GeometryProbe-T245-B1/`·`-B2/`. [설계 §0.73](PREVIEW-INTEGRATION-DESIGN.md#073-통합-회귀와-실제-영상-preview-확인--g5-77-pass-수동-m1-91-m2-811-split-덮개-증상-원인-미확정-task-245-2026-12-08-g5-pass--수동-fail-1씩--교정-acceptance_pending) |
| UI 다듬기(249) | **종료(소유자 최종 검토 2026-12-08).** 수락: UI-04·UI-05·UI-06(검증 범위 안), UI-03 접근성 교정(M4). D-062 압축 파형 15 pt(보통 배율 24 pt 유지). 남은 의무: B4 `waveform.readableAtMinimum` FAIL(이전 계약, 보존) → 바뀐 계약으로 다음 승인 빌드에서 재실행. UI-01 자동 검증까지만, UI-07 NOT_REPRODUCED. 향후: R-58 높이 급변, R-56 영역 선택. 이전 기록: **UI-03 교정 B4(빌드 예산 소진): 7단계 창 높이 재현 통과, LaneZoom `waveform.readableAtMinimum` FAIL(D-061과 기존 파형 기준 충돌, 소유자 결정 필요), M4 재시험 대기.** **소유자 M3 6/6 PASS: UI-06 수락(검증 범위 안), UI-07 정상 동작·점 흔적 NOT_REPRODUCED.** **소유자 M2 6/6 PASS: UI-04·UI-05 수락(검증 범위 안).** UI-03 최소 배율 0.7 → 0.55 승인. **소유자 M1: UI-03 FAIL**(작은 창에서 아래 오디오 레인 접근 불가, 재시험 전까지 FAIL, 교정은 M2·M3 뒤 남은 빌드로). 소유자 승인 묶음. `feature/export-integration` @ `da9aa8c` 위의 커밋하지 않은 앱 계층 변경이다(Engine·Export·형식 불변). 구현: UI-01 기본 65/35(D-060), UI-02 타임라인 맞춤(단추·메뉴·슬라이더 왼쪽 끝), UI-03 크기 변화 재맞춤·모두 맞춤 뒤 맨 위로, UI-04 재생 헤드 따라가기(기본 켬, 사용자 스크롤·확대 때 그 재생 동안 멈춤), UI-05 `F 번호 / 전체`(0 기준, 끝 위치는 "끝"), UI-06 `InspectorScrubField`(Transform)와 Spectrum Option 미세 조정. 빌드는 B1 컴파일 실패, B2·B3 통과(새 경고 0)이고 최종 앱은 `DerivedData/UIPolish-T249-B3`(`88b87389…`)다. 자동 검사는 9개 묶음 실패 0이다. UI-07은 재현 안 됨. R-56 영역 선택은 기록만 했다. 소유자 수동 확인은 대기 중이다. 증거 `Results/UIPolish-T249-B1/B2/B3/R/M`. [설계 §0.78](PREVIEW-INTEGRATION-DESIGN.md#078-task-249--ui편집-워크플로-다듬기-자동-검증-통과-소유자-수동-대기-2026-12-08) |
| Export 기반(250) | 기준 `282f799`. 감사: 제품 Preview·Export = 같은 `CompositionPlanner.plan` + 기본 합성기, 갈라지는 곳은 표시·자막 합성·인코더·색 태그. 제품 경로에 CIContext 없음, P1·정규화·실험 합성기는 DEBUG 전용. 공유 composition 계약 검사 `ExportContractSelfTest`(DEBUG) C1–C5 실패 0. 독립 I_PCM 단계 진단(RECORD): SD709 패치 내부 0/≤1, 시각 비트 정확. **SD601 → 두 Export 경로 모두 709 태그에 601 코드(의도한 색과 최대 21 코드값), 미수정.** R-57 LaneZoom 28/28. 빌드 B1(`9b3c43ae…`)·C1(`12e107a9…`, 시험 도구 결함 교정), 영향 묶음 7개 실패 0. manifest `61f67661…`(196). 관문 불변. [설계 §0.79](PREVIEW-INTEGRATION-DESIGN.md#079-task-250--export-통합-기반-처리-경로-감사-공유-composition-계약-원본-충실도-단계-진단-2026-12-09) |
| 다음(250 뒤) | 제안: (1) Export 색 정책 소유자 결정(601 원본 709 변환 또는 태그 유지, 표기 없는 SD 계약 D-041 포함). (2) 두 Export 경로 구현과 단계 진단의 수락 시험 확장(표기 없는 SD·HD 고정 영상 생성 별도 승인). (3) 확대 가장자리 결함 3개. (4) 화면 표시 Preview 색 확인. 남은 T250 빌드 예산: 계획 1·교정 1. |
| Export 색(251, 진행 중·미커밋) | 기준 `ae3491a`(Task 250 커밋 `9430d33`·`ae3491a` 게시). 소유자 승인(2026-12-09): 기존 사용자 정의 합성기 연결, 원색까지 변환(SMPTE-C·EBU → Rec.709), 선언 메타데이터 우선·표기 없는 SD = 601 계열·HD 이상 = 709, D2(전달 함수) **OPEN**. 구현(미커밋): `ProductFrameCompositor`(`SourceColorNormalizer` 재사용, NON_SHARED CIContext) → Preview 항목·두 Export 경로가 `renderingVideoComposition` 사용, 구조용 composition은 그대로(DEBUG 도구·P1 어댑터). 렌더링 composition에 709 출력 선언(없으면 세션 Export가 601 행렬로 기록됨 — C2에서 교정). 가장자리 교정(`fullRectangleEdges`): 2999/2519/1499 DEFECT_ABSENT(제품), 기본 합성기는 여전히 DEFECT_PRESENT. 빌드 예산 소진(B2 `f807d80a…`, C2 `e30c72a8…`). 자동: color 203/203, contract 69/69, LaneZoom 28/28, Transform 11/11, EditFix **27/30**(창 비활성 상태 3 FAIL 미해결), Engine E6 64/0 실패, 기록상 E2 간헐 실패 2개. 독립 참조(감마 1.961 원색) 대비 SD601 사전 인코딩 0.54·디코드 1.50, 출력 태그 709/709/709. 증거 `Results/ExportColor-T251-*`. |
| 소유자 수동(251 M1) | C2 실행. **SD601 Preview 충실도 FAIL, SD601 원본 → Export 시각 충실도 FAIL**(외장 Odyssey G52A·내장 XDR 모두 Export가 원본보다 어두움, 중간 회색·색 패치가 어둡고 흑·백은 비슷). **추가로 외장 모니터에서만 Preview가 Export보다 어두움**(내장에서는 같음). 재생 시작·정지·재개·탐색·프레임 이동·선택에 따른 변화 없음(상태 의존 가설 미지지). E7 진단(Engine 시험 1회, 승인): 이미지 생성기·ColorSync 기준으로 제품 합성 = 원본 해석 = Export(평균 0.04/0.05/0.01) — 이는 ICC 해석 측정일 뿐 **물리적 화면 충실도의 증거가 아님**. 확인: 중립 회색 코드값은 원본·Export에서 같고 전달 함수 코드도 같음(1); 다른 것은 원색·행렬 태그(6/1/6 → 1/1/1). 가설(미확인): 시스템 영상 표시가 6/1/6과 1/1/1 영상에 다른 톤 곡선을 적용(A), QuickTime 대 일반 AVPlayerLayer의 외장 SDR 표시 처리 차이(B), 색 패치의 D2 의존. M1 나머지·M2·M3 **보류**. C2 앱(launch2)은 실행 중으로 둠. 기록 `Results/ExportColor-T251-M/NOTE-*.txt`. |
| 재개 진단(251, 2026-12-09) | 읽기 전용(빌드·소스 변경·앱 실행·화면 캡처 없음). 무결성: HEAD `ae3491a`, 미커밋 Task 251 변경 보존, fixture·소유자 Export 해시 확인 OK, C2 실행 파일 `e30c72a8…` 그대로. **launch2 프로세스는 더 이상 실행 중이 아님**(이 세션이 종료하지 않음, 종료 시점 미상). Fixture: `IndColor-20261127-01/full/SD601.mp4`(`af41d4d7…`, 6/1/6)·`SD709.mp4`(`5f82fe02…`, 1/1/1), 640×480·30프레임·video range, 디코드가 독립 기준 yuv와 비트 일치, 회색 p0 16·p5 125·p10 235·배경 68·Cb=Cr=128 동일. **소유자 Export 디코드:** session은 자동 `S.SD601-session`과 30프레임 화소 완전 일치, writer는 3초(프레임 30–89 검정)이며 0–29 패치 내부가 자동 writer와 0.05 이내. 두 파일 모두 중립 회색 코드 = 원본 코드. 확인: 회색에는 행렬 무관·범위 동일·원색 6/1 같은 D65 백색점·전달 코드 동일 → 표준 해석으로는 회색 밝기 차이가 나오지 않음; E7(ICC 경로)도 같음. 미확인: H-A1 표시 경로의 태그 의존 톤 처리, H-A2 색 패치의 D2 의존, **H-C(새) 보기 조건 혼입**(창 크기·확대·검정 필러박스·평균 밝기에 따른 모니터 밝기 변화·동시 대비), H-B1/B2 미변. 증거 `Results/ExportColor-T251-M/resume-20261209/`. |
| QuickTime Q1/Q2(251, 2026-12-09) | 소유자 스크린숏 4장(G52A 2·XDR 2, 창 위치 교체), 리뷰어 표본(17×17 중앙값): G52A 배경 (70,70,70)·회색 (139,139,139), XDR 배경 (69,69,69)·회색 (139,139,139) — SD601·SD709·session Export 세 영역 모두 같음. **RECORD: 두 모니터에서 Q1·Q2 중립 회색 일치. H-A1은 이 실험으로 지지되지 않음.** 화면 캡처 RGB일 뿐 물리 휘도 아님. 색 패치는 fixture 설계상 달라 색 충실도 판정 없음(H-A2·D2 OPEN). 이전 소유자 관찰 FAIL(Preview 충실도, 원본 → Export 시각 충실도)은 기록 유지. Preview 경로 코드: 일반 AVPlayerLayer(resizeAspect), EDR·색 공간 설정 없음, 출력 버퍼 태그 709/709/709 = Export와 같은 값·태그 → Preview 대 Export 차이는 표시 경로 문제. 새 가설 H-B3(창을 다른 모니터로 옮긴 뒤 이전 모니터 기준 색 맞춤 유지), H-B4(보이는 크기·주변 UI). C2 재실행(launch3, 같은 명령, `e30c72a8…` 확인, pid 7071, 05:06:48Z). 증거 `resume-20261209/NOTE-T251-Q1Q2-results-and-preview-plan.txt`. |
| Preview 표시 원인 분석(251, 2026-12-09) | 소유자 스크린숏(14.10.49 G52A, 14.11.04 XDR, 리뷰어 표본): 원본·Export 배경 69–70·회색 139, **Preview 배경 50·회색 120(두 모니터 모두)** → Preview 어두움 재현(캡처 RGB, 물리 휘도 아님). "외장만" 가설은 이 관찰과 모순(이전 관찰은 역사로 보존). 모니터 왕복 시험 NOT_RUN. 정량 일치(맞춤 변수 없음): 지수 1.961 디코드 → sRGB = 69.1/138.1(QuickTime), **2.4(BT.1886) → 49.9/119.9(Preview)**; BT.709 역 OETF(ITU-709.icc) 75.9, 2.2는 58.0, 비관리 60.5로 불일치. 사실: Preview 버퍼 420v·709/709/709·화소 = Export(세 키만 기록, 전체 첨부 미기록); 합성기는 HDTV(≈1.961) 공간으로 렌더하고 문자열 태그 세 개만 붙임; Task 251이 Preview를 기본 합성기 → 제품 합성기로 바꿈; 2026-11-26 G4 감사에서 기본 합성기 Preview 창 캡처는 1.961 → sRGB(RMS 0.65)와 일치; E7은 이미지 생성기(ColorSync)라 레이어 표시를 볼 수 없음. **뒷받침되는 원인: 제품 합성기 출력 버퍼를 AVPlayerLayer가 2.4 곡선으로 표시(버퍼는 1.961 공간으로 만들어짐).** 기제 미증명: M1 첨부 차이(CGColorSpace 등) 또는 M2 화소 형식 경로. 증거 `resume-20261209/NOTE-T251-preview-display-root-cause.txt`. C2 launch3(pid 7071)는 이후 실행 중이 아님(에이전트가 종료하지 않음). |
| S1 진단 빌드 D1(251, 2026-12-09) | 소유자 승인 1회. DEBUG 전용 `PresentationDiagnosticT251.swift` + `OnTheFrameApp.swift` DEBUG 진입점(제품 파일 12개는 C2 후보와 해시 동일). PREFLIGHT PASS, BUILD SUCCEEDED 245 s, GATE OK, 컴파일러 최대 1,270,720 KiB·트리 1,919,200 KiB·컴파일러 1개·저장공간 23.4 GiB, 새 경고 0, 앱 `1095a35d…`(C2 `e30c72a8…` 보존). 실행 2.3 s, 가드 정지 없음, 앱(pid 12663) 소유자 스크린숏용으로 실행 유지. **측정:** A(기본 합성기)·N0(디코더) 버퍼에는 `CGColorSpace` 첨부(HDTV/Composite NTSC, γ1.9609)가 있고 B(제품)·B′에는 없음; 화소값(Y 16/125/235/68, Cb=Cr=128)·형식(420v)·세 태그는 SD709 A와 B가 동일. C′(렌더 공간 HDTV 첨부, A·N0와 ICC 바이트 동일), C(SD709는 CGColorSpace 복사, SD601은 공간이 달라 복사 안 함), D(BGRA, 0/127/255/61). 인과는 소유자 스크린숏 전 미확정. 증거 `Results/ExportColor-T251-D1/NOTE-T251-S1-results.txt`. |
| S1 판정·S2 교정 C3(251, 2026-12-09) | 소유자 S1 스크린숏(14.38.38 XDR·14.38.52 G52A, 캡처 RGB): N0·A·C′ 69–70/139, B·B′·D 50/120, C는 SD709만 회복 → **통제 실험으로 렌더 색 공간 첨부 유무가 표시 곡선을 바꿈을 확인**(형식 변경 D는 무효). S2: `ProductFrameCompositor`에서 출력 버퍼마다 `kCVImageBufferCGColorSpaceKey = normalizer.destinationSpace`(HDTV γ1.961, ICC `a1096ca4`) 한 줄. C3 빌드 1회(가드 이내, 새 경고 0, 앱 `5f6459c1…`, C2·D1 보존). 자동: color 203/203, contract 69/69, Transform 11/11, LaneZoom 28/28, **EditFix 30/30**(key·active true; C2의 3 FAIL 기록 보존). 진단: B 버퍼에 첨부, 화소 불변. **Export 22개 디코드 화소 C2와 비트 동일**, colr·VUI 1/1/1. 렌더 1.20 → 1.21 ms. 열린 RECORD: Preview 탭 4개 fixture `ColorPrimaries#2` 표시(화소 동일, Export 무관). Engine 단위 시험 미재실행. 소유자 비교용 C3 앱 실행(pid 20178). 증거 `ExportColor-T251-C3/NOTE-T251-S1-owner-and-S2-C3-results.txt`, [설계 §0.80](PREVIEW-INTEGRATION-DESIGN.md#080-task-251--제품-합성기-연결-preview-표시-밝기-진단s1과-렌더-색-공간-첨부-교정s2-2026-12-09). |
| C3 소유자 수락(251, 2026-12-09) | 소유자 C3 스크린숏 4장(14:54:43·14:55:03 SD601, 14:55:19·14:55:28 SD709; 리뷰어 11×11 중앙값, 캡처 RGB·물리 휘도 아님): 원본·Preview·Export 배경 69–70·회색 139, **중립 회색 차이 0**. **C3 Preview 밝기 교정 수락(검증한 스크린숏 범위: 중립 회색·SD601/SD709·사용한 두 모니터·앱 `5f6459c1…`).** 색 패치 충실도 판정 아님(D2 OPEN). 보존: C2 시각 FAIL 기록(Preview 50/120 포함), ColorPrimaries#2 RECORD, Engine 취소·생명주기 재시험 의무, C2 EditFix 3 FAIL·C3 30/30 PASS. 빌드 추가 승인 없음. |
| C3 M1(251, 2026-12-09) | 소유자 스크린숏 11장(홀수 XDR·짝수 G52A, 리뷰어 11×11, 캡처 RGB): SD601 session·writer, 태그 없는 SD·HD, SD709 모두 배경 69–70·회색 139, 화면 안 차이 0. 소유자: SD601 session·writer·SD709 PASS, 태그 없는 SD·HD 시각 PASS, Preview 끌기(EditFix) PASS. 에이전트 확인: 소유자 Export 4개 1/1/1(colr·VUI)·video range; session 3개(SD601·SD709·UHD) 디코드 = 자동 Export 비트 동일; writer는 자막 띠 밖 중립 패치·배경 동일. **태그 없는 SD는 소유자 Export 파일 없음 → 원본 대 Preview 시각 비교 범위만, 소유자 Export NOT_TESTED.** **M1 수락(검증한 시각·조작 범위).** 색 충실도 판정 아님(D2 OPEN), ColorPrimaries#2 RECORD. 증거 `ExportColor-T251-C3/M/NOTE-T251-C3-M1-results.txt`. |
| C3 M2(251, 2026-12-09) | 소유자 실제 영상(세로 1080×1920, 30 fps, 308 s) 100·225·300·600 % Export 4개: 1920×1080 H.264, 9240프레임, 영상·오디오 308 s(0에서 시작), 1/1/1·video range, AAC 48 kHz 스테레오. 활성 폭이 맞춤 폭 × 배율과 일치(가운데). 가장자리 표본 16개(4 배율 × 10/50.2/150/300 s)에서 바깥 열·행 대 인접 비 ≥ 0.980, 어두운 테두리 없음. 오디오: 스트림·디코드 해시는 다르지만 길이 같음, 지연 0, 차이 RMS ≤ 0.25 LSB(인코더 수준) → **정확한 오디오 동일성 주장 안 함**. 원본 무결성은 에이전트 미확인(경로 미제공, 개인 폴더 탐색 안 함). **M2 제한된 시각·표본 가장자리 PASS**(전 프레임 검증 아님). 증거 `ExportColor-T251-C3/M/NOTE-T251-C3-M2-results.txt`. |
| C3 M3(251, 2026-12-09) | 소유자 9/9 PASS(G52A·XDR, QuickTime): 겹침·층 순서, 축소 클립 크기·위치·가장자리, 두 영상 색·밝기, 자막 모양·시작/끝, 동기, 끝 프레임, Preview/Export 시각 일치 → **소유자 검증 범위 안 수락.** 에이전트 파일 확인: `C3-M3.mp4`는 영상만(17.167 s, 515프레임, 1/1/1), **오디오 없음**, 층 하나, 축소 층·자막 미발견 → 항목 1–3·5–7은 이 파일로 독립 확인 안 됨. 요청 밖 `C3-M4.mp4`(308 s, 오디오 포함, 1/1/1)에 28.0–44.5 s 축소 16:9 층, 자막 미검출(배제 아님). 두 번째 원본 정보 미제공. **소유자 정정(2026-12-09, 원래 9/9 제출은 보존):** 실제 M3 결과물은 `C3-M4.mp4`(`92749313…`, 308 s, 9240프레임, AAC 48 kHz 스테레오, 1/1/1, 축소 층 28.0–44.5 s)이며 자막은 넣지 않았다(의도 없음, 자막 누락 결함 아님). **정정 결과: 01–04 PASS, 05–06(자막) NOT_TESTED, 07–09 PASS → 7 PASS·0 FAIL·2 NOT_TESTED, 이 범위 안 수락.** 여러 영상 + 자막 통합 수동 검증은 남은 의무다. 증거 `ExportColor-T251-C3/M/NOTE-T251-C3-M3-results.txt`. |
| 종료 정리(251, 2026-12-09) | DECISIONS D-063(SDR 정책)·D-064(제품 합성기, D-041 조정)·D-065(S2 첨부), PRODUCT R-51(미충족 유지), ROADMAP 갱신, [설계 §0.80](PREVIEW-INTEGRATION-DESIGN.md#080-task-251--제품-합성기-연결-preview-표시-밝기-진단s1과-렌더-색-공간-첨부-교정s2-2026-12-09) 종료 정리(빌드·회귀 이력, 가장자리·표기 없는 SD 개별, 성능 RECORD). 후보 소스 14개 해시 = `candidate251c3.sha256`, 보호 fixture 16/16·M1 원본 8/8·T250 manifest 196/196 확인. 관리 저장공간 24.61 GiB. 관문 불변(P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, L4 MEASURED_RECORD, 성능 PENDING, CIContext NON_SHARED, Preview correction ACCEPTANCE_PENDING, blackout 원인 UNCONFIRMED, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED). manifest `ExportColor-T251-C3/manifest-T251-final.sha256`. |
| Task 256(2026-12-09, 미커밋, 소유자 검토 전) | 기준 `8df556b`(Task 255 checkpoint 게시, D-073–D-076). D-075 정리 실행: 동결 목록 91개만 삭제(실패 0), 32.61 → 22.62 GiB(9.97 GiB 회수), 보존 증거·fixture·앱 번들 확인. EditFix 30/30(잠기지 않은 콘솔, key·active true). P2 판정 행렬 작성. P3 선행 조건(P2 수락)이 소유자 결정이라 P3·Spectrum 후보 통합·Spectrum D-067은 NOT_RUN(BLOCKED_BY_OWNER_DECISION). 빌드 없음. P3 실행 묶음과 Spectrum Export 경로 점검 준비. 관문 불변. [설계 §0.87](PREVIEW-INTEGRATION-DESIGN.md#087-task-256--저장공간-정리-실행p2-판정-행렬editfix-재실행p3-선행-조건-판단-2026-12-09) |
| Task 257(2026-12-09–10, 소유자 수락·게시, 검증 범위 안, 결정 D-079·D-080) | 기준 `d242018`(Task 256 checkpoint 게시, D-078). 최적화(-O) 하네스로 Spectrum Export 처리 속도 측정: 10/60/300초 모든 작업 7.1–8.9×, 4초 5.5–7.3×(D-078 목표 ≥ 3.0× 충족). Task 256 느림의 원인 = `-Onone` 스칼라 반복(제품 작업), 계측 부담 무시 수준. 제품 코드 변경 없음. D-067 render·seek 기준 안, Export 비율 NOT_VERIFIED, 메모리 기준선 정의는 소유자 결정. Export pump 정지 1회 관찰(INCONCLUSIVE, 재현 270주기 0). P3 SD709 dY 25는 P1·Export 합성기 경계 차이로 확인(원인 설명은 미입증), 공식 P3 수락 미선언. 빌드 예산 소진. 관문 불변. [설계 §0.88](PREVIEW-INTEGRATION-DESIGN.md#088-task-257--spectrum-export-최적화-빌드-처리-속도계측-부담p3-sd709-차이-진단-2026-12-0910) |
| Task 260(2026-12-10, 소유자 승인으로 게시, D-086–D-088 구현) | 기준 `16d9763`(Task 259 checkpoint 게시).<br>**D-086:** 일반 자막 Export에 원본 영상 프레임 읽기당 30초 단계 시한(개별 읽기만 제한, 전체 Export 시간·모든 단계 제한 아님)(기존 Spectrum 호출자 값, Spectrum 제품 기본값은 없음 — 불일치 기록). 읽기가 돌아올 때마다 다시 시작, 전체 시간은 보지 않음, 만료는 r3 경로. 범위 밖: 렌더 중·디코더·마무리·`AVAssetExportSession` 경로.<br>**D-087:** 실제 Export 동안만 `.userInitiatedAllowingIdleSystemSleep` 활동, 한 번 해제(겹침 안전, 시스템 잠자기·지속 설정 변경 없음).<br>**자동 검증:** Engine E1 A1/A2 실패(활동 계수·시험 시각 결함, 보존) → 교정 E2 Task260Tests+Task259Tests 12/12. 통제 시계로 3시간 분량 진행 중 거절 없음(실제 3시간 Export 아님). G1 74(6 skip) 실패 0, G2 18/18, G3 30/30, G4 18/18. 앱 T260-B1(`2a454c28…`, `-O`) r3 7/7, 활동 획득 7 = 해제 7.<br>**60초 실행 조건별 관찰(실행 인수 기록, `-NSAppSleepDisabled` 없음):** 활성화 실행 8.11–8.92×, `open -g -j` 실행 8.24–8.90×, 활동을 끈 `open -g -j` 대조 8.18–8.80×. 앞 화면·숨긴 창 상태가 유지되지 않아 통제된 전경·배경 비교가 아니다. 모든 세션에서 App Nap 비활성(`active:N`) → D-087 수명은 검증, 성능 효과는 INCONCLUSIVE. App Nap 재현은 유예(checkpoint 선행 조건 아님).<br>**D-088:** 읽기 전용 후보 TSV 165개 3.59 GiB(삭제·이동 없음, 정리 미승인). E4-d NO-GO, 공개 Spectrum Export BLOCKED.<br>**빌드:** 계획 2/2, 교정 1/2(1회 미사용). 저장공간 33.43 GiB(`otf_managed_kib`).<br>**증거:** `Results/ExportSafety-T260-ER/`(`NOTE-T260-results.txt`, `NOTE-T260-attempts.txt`, `inventory/`). 소유자 수동 확인 없음(보이는 동작 변화 없음). 관문 불변. |
| Task 259(2026-12-10, 소유자 수락·게시, 검증 범위 안, 결정 D-084–D-088) | 기준 `e630ced`(Task 258 checkpoint 게시, D-083).<br>**r3(D-084):** 오류 때 세션 소유 합성기의 렌더 전 요청을 기존 실패 경로로 한 번 끝낸다. 동시 `cancelReading`은 없다. Engine Task259Tests 7/7, 앱 T259-B1 r3 7/7. 범위 밖: 렌더 중 정지, 디코더 정지, `AVAssetExportSession` 경로, 자막 Export 시한 부재. H8은 INCONCLUSIVE.<br>**회귀:** G1(정정 단정 첫 실행) 실패 0, G2 18/18, G3 30/30, G4 18/18.<br>**앱 T259-B1**(`7f4b845b…`, `-O`): 7.91–8.91×, render·seek 기준 안, D-080 −133.0 MiB. 60초 1차 w3 0.90·0.47×는 App Nap(INCONCLUSIVE, 환경). 앱 P3 영향 회귀(잠금 해제 뒤, 같은 B1): parity 55/55·55/55, preview 5/5·5/5, endframe 1/1·1/1, speclife 25/25·25/25, life 11/11·11/11, switch 15/15·18/18(OFF·ON, 실패 0, 선택 경로는 T256/T258과 같음, switch는 기존처럼 240초 상한 종료). 처음 시도는 잠김으로 시작 안 함(보존).<br>**저장공간:** 25.95 GiB는 범위가 좁은 측정(정본 `otf_managed_kib` 사용).<br>**수락(D-085):** 위 검증 범위 안. 모든 Export 정지 해결이 아니다(렌더 중·디코더 수준 정지 미해결, `AVAssetExportSession` 경로 r3 밖). parity ON은 `legacyIneligible`(새 `sharedFrameP1` Spectrum parity 아님). 10세션 자체 종료, switch 2세션은 하네스 SIGTERM.<br>**승인된 향후 정책(미구현):** D-086 자막 Export에 기존 Spectrum 단계 시한 적용, D-087 Export 동안만 `ProcessInfo` 활동 assertion, D-088 D-059 후보 읽기 전용 조사(삭제·이동 없음).<br>**증거:** `Results/Reliability-T259-ER/` — 원래 manifest 632개 `908a50c5`, P3A 보충 248개 `9323ad70`, 저장소 v2 11개 `feebd7a2`(원래 `0ba88597`은 P3A 뒤 문서 3개 수정으로 불일치, 보존). 마무리 기록은 `NOTE-T259-closeout.txt`.<br>**Task 260 시작:** 기준은 이 checkpoint의 문서 커밋. Task 259 교정 빌드 2회는 이월하지 않는다. 범위: D-086·D-087 구현과 검증 의무, D-088 읽기 전용 조사. 빌드·앱 실행 계약은 `app/README.md`(G4 v3·0.5초 감시, 600초 세션, `otf_managed_kib`)와 Task 259 runner(`Results/Reliability-T259-ER/runsuite259*.zsh`, `p3run259.zsh`)를 따른다. |
| Task 258(2026-12-10, 소유자 수락·게시, 검증 범위 안, 결정 D-081–D-083) | 기준 `727cacc`(Task 257 checkpoint 게시, D-079·D-080).<br>**Export 정지:** 합성기 요청 무응답이 reader를 막는 기제를 재현했다. 동시 `cancelReading` 교정은 시험을 통과했지만 한 번 프로세스를 무너뜨려(PRODUCT_FAILURE) **철회**했다. `SubtitleExport.swift`는 HEAD와 같다. 대체 설계 r3는 제안이고, 과거 사건은 INCONCLUSIVE다.<br>**P1 경계(D-081):** 원인 확인(기본 경계 7196바이트, 경계 띠만) 뒤 교정해 P1 = Export 0바이트가 됐다.<br>**P3(D-082):** 한정 기술 수락.<br>**최적화 DEBUG 앱 T258-B1**(`98d3be07…`, `-O` 확인): 앱 Spectrum Export 10/60/300초 7.37–8.75×(D-078 목표 충족), render·seek 기준 안, D-080 메모리 유지 증가 −129.1 MiB(충족). Export 비율 NOT_VERIFIED.<br>**소유자 화면 확인:** 대기. 실행: `Results/Reliability-T258-ER/owner/launch-T258-owner.zsh`.<br>빌드 예산 소진. 관문 불변. [설계 §0.89](PREVIEW-INTEGRATION-DESIGN.md#089-task-258--export-정지-진단p1-경계-정렬p3-한정-수락최적화-debug-앱-실측-2026-12-10) |
| Task 256 계속(2026-12-09, D-077, 미커밋) | P2 한정 기술 수락(D-077, A-010·F1 열림). P3 OFF/ON 23개 suite 실행: 제품 결함 0(Spectrum playback 1차 준비 실패 → 2차 203/203, contract·color ON은 OFF 전제 검사만 실패 = ON_NOT_APPLICABLE, switch 시한은 알려진 하네스). DEBUG Spectrum Export: 제품 코드 변경 없이 기존 경로(제품 합성기 + writer overlay) 확인, `Task256Tests` S1–S6 통과(S1·S2·S4는 2차), 기존 Spectrum oracle 42/42. D-067 Spectrum: render·seek·메모리 기준 안, Export 비율 NOT_VERIFIED, Spectrum Export는 4초에 약 26초(DEBUG, 발자국 단계). 공개 Spectrum Export BLOCKED·E4-d NO-GO. **마무리(소유자 수락):** Task 256을 검증 범위 안에서 수락. P3 ON 검사 8개 항목별 검토, 대체 증거 확인. ON SD709 표본 1개 dY 25 공백 때문에 P3 정식 수락은 선언하지 않음. D-078 Spectrum 처리 속도 기준(최소 1.0×·권장 2.0×·목표 3.0×) 기록. [설계 §0.87](PREVIEW-INTEGRATION-DESIGN.md#087-task-256--저장공간-정리-실행p2-판정-행렬editfix-재실행p3-선행-조건-판단-2026-12-09) |
| Task 255(2026-12-09, 소유자 수락·게시, 검증 범위 안, 마무리 결정 D-073–D-076) | 기준 `73585d3`(Task 254 checkpoint 게시). 프로젝트 전환 뒤 이전 항목 유지의 원인은 시험 하네스의 강한 참조였다(weak 참조만 쓴 전환 시험 15/15·18/18, 제품 변경 없음, T254 K4 FAIL 보존). A14 writer 반복 프레임: 현재 소스에서 `testMixedFpsGapsAndEndThroughR` 통과와 동반 판정(session·writer 395프레임)으로 AUTOMATICALLY_VERIFIED(fixture 범위). Q7: 제품 탐지기가 `cICP`가 든 Display P3 PNG를 거부해 단계 측정 NOT_RUN(RECORD). 오프라인 독립 모델과 Q7 기준·범위 밖 색 정책은 제안이다. G4 직접 실행: 결과 폴더 인수 검증 4/4 PASS, 자체 검사는 App Sandbox로 BLOCKED, `open` runner 유지. EditFix는 잠긴 콘솔로 INCONCLUSIVE. 정리 TSV `e7d5fcd4…` 검증(실행 승인 없음). 빌드 B1 컴파일 실패(하네스) → C1 교정(G4 중지 없음, 소스 스냅숏 gate 실패는 Engine 시험 파일 편집 때문이며 앱 입력이 아님). 저장공간 32.60 GiB. 관문 불변. [설계 §0.86](PREVIEW-INTEGRATION-DESIGN.md#086-task-255--프로젝트-전환-preview-유지-원인a14-writer-현재-소스-실행q7-정지-이미지g4-직접-실행p3spectrum-의존-분류-2026-12-09) |
| Task 254(2026-12-09, 소유자 수락·게시, 검증 범위 안) | 기준 `cddb810`(Task 253 checkpoint 게시). D-071 편집기 닫기 Preview 정리 구현·자동 검증(닫기 6시나리오 94/94, 유지 16/17, 회귀 A7 19/19·수명 주기 11/11·EditFix 30/30). RECORD: 새 프로젝트 전환 뒤 이전 항목 유지(기존 경로, 원인 미확인). R-51 Q1–Q6 통제 fixture 범위 통과(UNFULFILLED 유지). A14 writer 재실행 NOT_RUN(예산). G4 앱 세션 직접 실행은 문서 전달 실패로 미통합. 정리 후보 91개 9.98 GiB(승인 대기). 저장공간 31.18 GiB. 빌드 B1·C1(교정) 모두 G4 v3 중지 없음. 관문 불변. [설계 §0.85](PREVIEW-INTEGRATION-DESIGN.md#085-task-254--편집기-닫기-preview-정리d-071r-51-q1q6-적용저장공간-정리-제안g4-앱-세션-검토-2026-12-09) |
| Task 253(2026-12-09, 소유자 수락) | 마무리 결정 D-069(R-51 Q1–Q6, 통제 SDR 검증용), D-070(Spectrum Export 먼저, FHD 밖 제품화 유예), D-071(편집기 닫기 때 Preview 정리), D-072(R-60 제거 정책). 아래 결과를 검증 범위에서 수락. |
| Task 253(2026-12-09, 미커밋) | A7 연속 대체 AUTOMATICALLY_VERIFIED(19/19). 수명 주기 11/11(제품 버리기 경로는 Preview 항목을 떼지 않음, RECORD). A-010(새 항목 16/16 정상)·F1(6/6 프레임 1 요청)은 재현 0, 열림 유지. A14는 승인된 종료 유지, 합성 reader 판별 RECORD(E3 시험은 시험 코드 가정으로 2회 HARNESS_FAILURE, 예산 소진). FHD 밖 탐침 4크기 통과(DEBUG 시험 크기, 공개 gate 불변). 혼합 레이어 충실도 RECORD, R-51 기준은 제안. 빌드 B1·Engine 2회 모두 G4 v3 아래 중지 없음. 관리 저장공간 30.11 GiB(조사 기준 초과, 읽기 전용 조사). R-59·R-60 향후 요구 기록. 관문 불변. [설계 §0.84](PREVIEW-INTEGRATION-DESIGN.md#084-task-253--export-통합-준비-a7-연속-대체a-010f1수명-주기fhd-밖-해상도혼합-레이어-충실도-2026-12-09) |
| 종료(252, 2026-12-09) | 소유자 M2 화면 확인(2026-12-09, T252-F `0a71f81e…`, SD601): G52A → XDR → G52A 스크린숏 3장 모두 PASS(눈으로 비교), 어두운 Preview 재발 없음. 시각 범위에서만 수락하며, 수치 RGB 동일·물리 휘도·같은 프레임 동일성은 주장하지 않는다(자동 M2 19/19는 별도). Task 252를 남은 의무와 함께 종료(소유자 수락). G4 v3 재현: `app/scripts/g4-suite.zsh <Results 아래 새 폴더>`(합성 17개), 빌드는 app/README의 감싸는 명령으로 선택 적용. 커밋 3개로 게시. 관문 불변. [설계 §0.83](PREVIEW-INTEGRATION-DESIGN.md#083-task-252-마무리--m2-교정-시도a7-선택-계층화면-시각-계측g4-v3-운영-통합-2026-12-09) |
| 다음(Task 253 기준) | 브랜치 `feature/export-integration`, Task 252 게시 커밋이 기준. 남은 의무: A7 연속 대체(NOT_EXERCISED), A14, A-010, F1, 화면 scan-out 계측, 엄격한 hard 상한, 앱 세션 G4 통합, `ColorPrimaries#2`·USD576 RECORD, FHD 밖·4K, 독립 원본 충실도(R-51). 승인 전 Task 253 시작 안 함. |
| 마무리(252, 2026-12-09) | D-068: D-066·D-067 수락, 측정 FHD 결과는 그 작업량 범위에서 수락(전체 성능 수락 PENDING), 자동 M1·M3는 Engine·합성 범위에서 수락. 교정 빌드 T252-F 1회(DEBUG 갈고리 + `T252FinalSelfTest`, Release 텍스트 HEAD와 동일)를 G4 v3 운영 통합으로 실행(정지 0, 감시 CPU 1.6%). A7 선택 계층 단일 대체 폐기 19/20(실패 1 = 연속 대체 하네스 결함, NOT_EXERCISED). M2 19/19: 창 [3,1,3], 프레임 동기, 버퍼·첨부 일치, 화면 표시는 소유자 확인 대기. PF: 144 Hz vsync 정렬 출력 355/357(건너뜀 2), scan-out NOT_VERIFIED. 관문 불변. [설계 §0.83](PREVIEW-INTEGRATION-DESIGN.md#083-task-252-마무리--m2-교정-시도a7-선택-계층화면-시각-계측g4-v3-운영-통합-2026-12-09) |
| 다음(252 마무리 후) | 소유자 검토 뒤 Task 252 커밋 여부 결정. 소유자만 할 수 있는 것: M2 모니터 왕복 화면 비교(스크린숏 3장). 남은 의무: A7 연속 대체, A14, A-010, F1, 화면 scan-out 계측, 엄격한 hard 상한(기반 변경 필요), FHD 밖·4K, 독립 색 충실도(R-51). Task 253 시작 안 함. |
| 확장(252, 2026-12-09) | 소유자 결정: D2 정책 승인(D-066, Apple HDTV/CoreMedia709 약 1.961, 공식 BT.709 OETF·BT.1886 아님), P1 기준 검증용 승인(D-067, 성능 수락 PENDING), `ColorPrimaries#2`·USD576 RECORD 유지, G4 강화 설계·A7 하네스·M1–M3 자동 실행 승인. 변경: DEBUG 전용 `ProductFrameCompositor.testHooks`(Release 텍스트 HEAD와 동일) + `Task252ExtensionTests.swift`. guarded X1(5/5)·X2(M2 교정, 하네스 FAIL)·X3(영향 회귀 90, 실패 0). A7 강제 분기 3개 내부 관측·완료 1회(오래된 선택 폐기는 NOT_EXERCISED). P1 (1)–(4) 측정값 충족, (5) 화면 표시 NOT_VERIFIED. 자동 M1·M3 통과(M3 자막 90–209 실제 출력 확인), 자동 M2는 창 전환만 확인. G4 원형 합성 검증(엄격한 상한 아님, 운영 미적용). 관문 불변. [설계 §0.82](PREVIEW-INTEGRATION-DESIGN.md#082-task-252-확장--결정-반영a7-내부-분기p1-기준-측정자동-m1m3g4-강제-설계-2026-12-09) |
| 다음(252 확장 후) | 소유자 검토. 소유자 결정 대기: G4 강화의 운영 runner 적용, A7 남은 하위 항목(선택 계층 폐기) 처리, P1 성능 수락 판단, M2 화면 표시 확인(소유자 스크린숏 필요). 소유자 확인이 필요한 것만: M2 모니터 왕복 화면 비교, 실제 영상 여러 개 + 자막 시각 확인(선택). Task 252 커밋·게시 없음, Task 253 시작 안 함. |
| 검증(252, 2026-12-09) | 무인 실행. 제품 소스 변경 없음(시험 전용 `Task252ValidationTests.swift` 추가, 후보 C3 유지). guarded Engine 4회(E1·E2 컴파일 오류, E3 하네스 결함·0프레임 비교 무효, **E4 6/6**), C3 앱 색 검사 재실행 203/203. 취소·실패·임시 파일·대상 보호 18/18·장부 미완료 0·합성기/normalizer/CIContext 해제 확인(AUTOMATICALLY_VERIFIED), A7 강제 실행은 부분. E2 Split·컷 프레임 0 재현 안 됨(과거 FAIL 보존, A-010 OPEN). `ColorPrimaries#2` Engine 0/48·앱 재실행 0/8 → 비결정적 진단 표기(RECORD, 화소·Export 무영향). 독립 색: 중립 0.00, 색 패치 1.961 모델 최근접(SMPTE-C 0.55·EBU 0.43), 중복 변환 없음. 성능 RECORD: 단일 레이어 읽기 1.8–1.9배, 다중 레이어는 제품이 더 빠름, Export 시간 동일. 4K는 Core Image 단독 탐침만. G4: hard 한도 별도 강제 없음(guard 불변). 관리 저장공간 26.53 GiB. 관문 불변. [설계 §0.81](PREVIEW-INTEGRATION-DESIGN.md#081-task-252--export-안전색성능-검증-2026-12-09) |
| 다음 | Task 252 보고 소유자 검토. 소유자 결정 대기: D2 정책(제안 A 현행 1.961 유지), P1 성능 수락 기준(제안), `ColorPrimaries#2` 종결 여부, G4 hard 한도 처리, A7 내부 진단 하네스. 소유자 수동 M1·M2·M3(MANUAL_READY, NOT_RUN): `Results/ExportValidation-T252-M/NOTE-T252-manual-guide-ko.txt`. Task 252 스테이징·커밋·게시 없음, Task 253 시작 안 함. |
| Task 251 종료(2026-12-09) | 소유자가 검증 범위 안 종료를 수락하고 커밋 2개·일반 push를 승인했다. C3 자동 341/341(color 203·contract 69·Transform 11·LaneZoom 28·EditFix 30), M1 수락(표기 없는 SD 소유자 Export NOT_TESTED), M2 제한 PASS(표본 가장자리, 원본 무결성 미확인), M3 정정 7 PASS·2 NOT_TESTED. 보존: C2·E2 과거 실패. 남은 의무: D2, `ColorPrimaries#2`, Engine 취소·생명주기 재시험, E2 간헐 실패, P1 성능 수락, 여러 영상 + 자막 수동 검증, 독립 색 충실도, 1080p가 아닌 크기·4K 합성기 범위. 관문 불변. 정정 manifest `ExportColor-T251-C3/manifest-T251-final-v2.sha256`. |
| 다음 | Task 252는 소유자 승인 전 시작하지 않는다. 이전(보존): 최종 보고 소유자 검토 대기. 검토 뒤 Task 251 커밋(별도 승인), Task 252 시작 금지. 이전(보존): 같은 C3 앱으로 M3 소유자 수동. 이전(보존): 같은 C3 앱으로 M2·M3 소유자 수동. 이전(보존): 같은 C3 앱(pid 20178, 설정 묶음 t251.manual3)으로 남은 M1(SD601 색 패치 관찰·두 Export 경로, 태그 없는 SD/HD, SD709 대조군)·M2(실제 영상 확대 가장자리·색)·M3(다른 실제 영상 겹치기·자막·소리·끝 프레임) 소유자 수동. 출력 `ExportColor-T251-C3/M/output/`. 남은 문서 의무: DECISIONS(SDR 정책·합성기 구조·S2·D2 OPEN), PRODUCT·ROADMAP 행렬, manifest. 이전(보존): 소유자 C3 Preview 수락 대기: SD601·SD709를 QuickTime 원본·Export와 두 모니터에서 비교. 수락 뒤 M1/M2/M3 재개. 남은 문서 의무: DECISIONS(SDR 정책·합성기 구조·S2·D2 OPEN), PRODUCT·ROADMAP 행렬, manifest. 이전(보존): 소유자 스크린숏 대기(D1 창 2개, 모니터마다). 판정 뒤 S2 제안(별도 승인). 이전 제안(보존): S1 DEBUG 전용 진단 빌드 1회(제품 변경 없음) — 같은 계획의 구조용(기본)·렌더링(제품) composition 항목에서 원래 형식 그대로 화소 형식·전체 첨부 사전 기록, 두 AVPlayerLayer 나란히 표시 → 소유자 스크린숏. S2(별도 승인) 교정: 화소값을 바꾸지 않고 출력 버퍼가 실제 인코딩(렌더한 색 공간)을 시스템이 1.961로 표시하는 방식대로 기술하도록 맞춤, Export 화소·태그 동일성 재검증. 임의 감마·밝기 보정·모니터별 우회 없음, D2 OPEN. 이전 단계(보존): 소유자 같은 프레임 비교 대기: P1 모니터마다 QuickTime SD601·QuickTime session Export·C2 Preview(SD601)를 일시정지·같은 4:3 그림 높이로 나란히, 위치 교체 후 반복. P2 G52A에서 캡처 → C2 창을 XDR로 옮겼다가 되돌린 뒤 다시 캡처(H-B3). 판정: 셋 모두 같음 → 통제 조건에서 Preview FAIL 재현 안 됨; G52A에서만 다르고 P2로 바뀜 → H-B3; 바뀌지 않음 → H-B1/B2(표시 경로), 측정 근거 있는 표시 변경 제안. 이전 단계(보존): 소유자 QuickTime 전용 비교 대기(앱 재실행 불필요): Q1 SD601 대 SD709 같은 크기(H-A1 직접 시험), Q2 SD709 대 소유자 session Export 같은 내용 크기(태그·코드 같음 → 차이는 H-C), Q3 좌우 교체·다른 모니터 반복. 판정: Q1 차이 → H-A1 지지; Q1 같고 Q2 차이 → 보기 조건 혼입; 둘 다 같음 → 원 관찰 재현 안 됨. QuickTime은 상대 비교 도구일 뿐 절대 색 기준이 아님. 이전 제안(보존): 소유자 검토 대기. 제안(각각 승인 필요): ① 앱 없이 QuickTime만으로 독립 fixture SD601(6/1/6)과 SD709(1/1/1)의 같은 회색 코드 비교(빌드 없음). ② 승인 시 자기 창만 화면 캡처해 표시 곡선 측정(6/1/6 대 1/1/1, AVPlayerLayer 대 QuickTime, 모니터별). ③ 그 뒤 D2·출력 정책 결정과 Preview 표시 변경을 별도 승인 빌드로. 임의 감마·밝기 보정, 모니터별 우회, 원본 충실도를 희생한 Preview·Export 일치는 하지 않는다. 남은 문서 의무: DECISIONS(SDR 정책·D-041 정합·합성기 구조·D2 OPEN), 설계 §0.80, PRODUCT·ROADMAP 행렬, 새 manifest, `git diff --check`, 기본 합성기 가정 DEBUG parity 도구(L1·FullPreviewParity) 재기준 필요 기록. Task 251 스테이징·커밋·게시 없음. |
| 다음 | 승인 필요(task 248 뒤, 제안): `feature/export-integration`에서 첫 Export 통합 묶음. 현행 내보내기 경로와 P1 Preview 합성의 차이를 감사하고, E4-d NO-GO 원인(알려진 화소·색 실패 4개)과 공개 Spectrum Export 차단 해제 조건(R-51/D-052)을 정리한 뒤 Preview/Export 동일 composition 계약 시험을 설계한다. main 병합은 유보. UI 다듬기는 task 249로 종료했다(위 행). 그 묶음의 첫 승인 빌드에 바뀐 LaneZoom 시험 계약(D-062) 재실행을 포함할 것을 제안한다. [설계 §0.77](PREVIEW-INTEGRATION-DESIGN.md#077-task-248--저장소-체크포인트와-저장공간-정리-제안-2026-12-08) |
| 다음(task 247 당시, 역사) | 승인 필요(제안, task 247 뒤): 원래 제품 개발 로드맵으로 복귀. UI 다듬기 단계로 유보: 기본 작업 공간 비율, 세로 레인 확대·Fit All Tracks. 미구현. 이전 제안(task 246 뒤: 소리 포함 Split·연속 재생·⌘K 대상)은 task 247로 수행했다. [설계 §0.76](PREVIEW-INTEGRATION-DESIGN.md#076-task-247--소리-포함-끊김-없는-split과-cmd-k-대상-선택-소유자-수동-20-pass-2026-12-08) |
| 다음(task 245 당시, 역사) | 승인 필요(제안, 각각 별도): ① R-52 끊김 없는 Split(엔진 정규형으로 PlayerItem 유지 + 정규형이 같은 편집은 재생 유지, 내보내기 동등성 증명, 새 D 결정). ② R-54 Analog "교차" 면 옵션(형식 버전 결정)과 프리셋. ③ R-53 "타임라인 끝을 내용 끝에 맞추기" 명령(D-020 불변). ④ 다른 편집의 덮개 증상 D-1·C-1 측정(색 첨부 기록, 소유자 A/B 또는 화면 기록 승인). 구현 전에 저장공간 정리 결정이 필요하다(33.85 GiB, 35 GiB 정지선). 남은 위험: 해제 대기 단계 상한 소진 경로 미실행, 소진 뒤 fallback blank, 디코드 시간 상한 없음, 긴 미디어·자막 수동 NOT_TESTED. DEBUG 측정 파일은 작업 트리에 남아 있다. |
| 판단 | P1 조건부 기술 수락(215), P2 미완료(L-4 측정 기록 수락 — 219, 성능 수락 PENDING, CIContext 비공유 유지 — 220), P3 미시작. legacy C7 **FAIL**, E4-d **NO-GO**, 공개 Spectrum Export 차단. 재생 헤드 자동 스크롤 제안 유지. |

## 2026-11-30 현행 인계 · SP-EXPORT-E4D P2 계측 앱 실행 확인 (task 171)

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다. 아래 168–170 절의 "다음" 행은 이 절로 대체한다.

| 항목 | 기록 |
| --- | --- |
| 기준 | `feature/spectrum-effects` @ `f5b4209`, 원격 `795ebaf`, 7개 앞섬. P1 구현·시험, 계측, 문서 갱신은 커밋하지 않은 변경이다. |
| 실행(171) | task 170 앱으로 실행 2회(계측 켬, P1 꺼짐/켜짐), 표본 수집 없음. 소유자 수동 확인 모두 정상, 정상 종료, guard 중지·충돌 없음. 증거 `Results/SpExportE4d-P2Runtime-T171-01/`(manifest `552f35bc…`). [설계 §0.12](PREVIEW-INTEGRATION-DESIGN.md#012-p2-계측-앱-실행-확인-task-171-2026-11-30-확인--부분) |
| 경로 | A 14건 `legacyFlagDisabled`. B: 09-monochrome·SD709 `sharedFrameP1` 38건, SD601 `legacyIneligible(unsupportedPrimaries)`, 혼합은 겹치면 `multipleLayers`, 순차면 계획 전체 fallback. |
| 수명 주기 | 합성기 38개 모두 생성→분리→해제, 요청 11,673건 모두 반환, 미완료·중복 완료·렌더 실패·이상 징후 0, 취소 373회 최대 2.97 ms, 이벤트 66개 버림(카운터 온전), RSS 최대 217 MiB. |
| 미검증 | 재진입, 동시 취소·수락, provablyEntered, 취소 쪽 완료, 늦은 완료, 활성 P1 상태 종료는 발생하지 않음(NOT_EXERCISED). CIContext 해제는 증거 불충분 → 자원·메모리 감사로 미룸. 장부 시험은 보조 증거일 뿐이다. |
| 관찰 | 표본 수집 없이 오디오 끊김 재현 안 됨(인과 미확인). 재생 헤드 자동 스크롤 UI 과제(제안)는 유지. |
| 다음 | task 172: 활성 P1 상태 종료 확인 실행 1회. 그 뒤 Preview/Reader 바이트 비교(별도 작업). |
| 판단 | P1 수락 아님. legacy C7 **FAIL**, E4-d **NO-GO**, 공개 Spectrum Export 차단, D2 조건부, D6 최종 OPEN. |

## 2026-11-30 현행 인계 · SP-EXPORT-E4D P2 진단 계측 Engine 검증 (task 168–169)

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다. 아래 166–167 절의 "다음" 행은 이 절로 대체한다.

| 항목 | 기록 |
| --- | --- |
| 기준 | `feature/spectrum-effects` @ `f5b4209`, 원격 `795ebaf`, 7개 앞섬. P1 구현·시험, task 167–169 계측·시험, 문서 갱신은 커밋하지 않은 변경이다. |
| task 168 | guarded Engine 실행 1회. 계측 첫 컴파일. **54/55**: 동시 스냅숏 시험이 변하는 `outstanding`까지 비교한 시험 설계 결함으로 실패. 원래 52개 통과. 증거 `Results/SpExportE4d-P2Engine-T168-01/` |
| task 169 | 스냅숏 시험 보정, DEBUG 초기화 seam(`init(diagnosticsEnabled:)`), 진단 ON 시험 7개, 취소 반환 대상 분류(반환됨/완료 호출 안/미해결 + 이상 징후 로그), 합성기 없는 항목 분리 명시 기록. guarded Engine 실행 1회 **62/62 통과, 건너뜀 0**(52 + 3 + 7). 렌더링 바이트 동일 유지. 새 경고는 시험 소스의 미사용 변수 1개(정리 미승인). 증거 `Results/SpExportE4d-P2Engine-T169-01/`(manifest `b2fd94c5…`). [설계 §0.10](PREVIEW-INTEGRATION-DESIGN.md#010-진단-계측-engine-검증-task-168169-2026-11-30-확인--장부-수준) |
| task 170 | guarded DEBUG 앱 빌드 1회 **BUILD SUCCEEDED**(exit 0, 새 경고 없음, guard 중지 없음, 컴파일러 RSS 최대 1238 MiB/한도 1280). 계측이 앱 구성에서 컴파일됨. 앱 `DerivedData/SpExportE4d-P2AppBuild-T170-01/Build/Products/Debug/OnTheFrame.app`, 실행 파일 `269376b1…`. 컴파일만이며 실행 검증 아님. [설계 §0.11](PREVIEW-INTEGRATION-DESIGN.md#011-p2-계측-포함-debug-앱-빌드-task-170-2026-11-30-확인--컴파일만) |
| 경계 | 가짜 요청 기반 장부 수준 증거. 완료 호출 진입과 반환은 구분한다. 앱 쪽 경로·분리 로그, 실제 AVFoundation 스레드·재진입·지연·늦은 완료, CIContext 해제(합성기 deinit만으로 주장하지 않음)는 **미검증**. |
| 유지 | 표본 수집 직후 오디오 끊김(의심, 미확인)과 재생 헤드 자동 스크롤 UI 과제(제안)는 아래 166–167 절 그대로다. |
| 다음 | (1) guarded DEBUG 앱 빌드(계측 포함 `ProjectStore` 컴파일). (2) `-OTFPreviewDiagnostics`를 켠 P1 꺼짐/켜짐 실행: SD709·SD601·소유자 실제 영상, seek, 항목 교체, 편집·Undo/Redo, 표본 수집 없는 일반 재생. 각각 별도 승인. Preview/Reader 바이트 비교는 별도 작업. |
| 판단 | P1 수락 아님, P2 runtime 검증 열림. legacy C7 **FAIL**, E4-d **NO-GO**, 공개 Spectrum Export 차단, D2 조건부, D6 최종 OPEN. |

## 2026-11-30 현행 인계 · SP-EXPORT-E4D P1 앱 실행 확인과 P2 진단 계측 (task 166–167)

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다. 아래 164–165 절의 "다음" 행은 이 절로 대체한다.

| 항목 | 기록 |
| --- | --- |
| 기준 | `feature/spectrum-effects` @ `f5b4209`, 원격 `795ebaf`, 7개 앞섬. P1 구현·시험, task 167 계측, 문서 갱신은 커밋하지 않은 변경이다. |
| 실행 확인(166) | 앱 실행 2회(P1 꺼짐/켜짐), 소유자 수동 확인 모두 정상. P1 합성기 활동은 stack 표본으로 간접 관측했다(SD709와 소유자 실제 영상, 편집 뒤 포함). SD601은 기존 경로. 설치 경로와 fallback 사유는 **관측 불가**, Preview/Reader 바이트 일치는 **미검증**. 증거 `Results/SpExportE4d-P1Runtime-T166-01/`. [설계 §0.8](PREVIEW-INTEGRATION-DESIGN.md#08-debug-앱-빌드와-실행-확인-task-165166-2026-11-30-확인) |
| 수집 한계·관찰 | 세션 A 로그 수집 실패(zsh 내장 `log`), B는 `/usr/bin/log`. 표본 수집 직후 짧은 오디오 끊김(두 세션, B에서 반복) — 간섭이 의심되지만 미확인. |
| 계측(167) | DEBUG `-OTFPreviewDiagnostics`일 때만: 설치 경로·사유 로그, 항목 분리 로그, 합성기·장부 생명주기 카운터·이벤트·이상 징후. **컴파일·실행하지 않았다.** [설계 §0.9](PREVIEW-INTEGRATION-DESIGN.md#09-p2-생명주기-진단-계측-task-167-2026-11-30-구현-미컴파일미실행) |
| UI 과제(제안) | 재생 헤드 자동 스크롤(헤드를 화면 가운데 부근에, 눈금자·레인 함께, 직접 스크롤은 방해하지 않음). 미구현. |
| 다음 | (1) 52개 Engine 회귀. (2) guarded DEBUG 빌드. (3) 계측을 켠 P1 꺼짐/켜짐 실행: 적격·부적격 fixture, seek, 항목 교체, 편집·Undo/Redo, 표본 수집 없는 일반 재생. 각각 별도 승인. Preview/Reader 바이트 비교는 별도 작업. |
| 판단 | P1 수락 아님. legacy C7 **FAIL**, E4-d **NO-GO**, 공개 Spectrum Export 차단, D2 조건부, D6 최종 OPEN. bit depth 표기 없음·ramp 순회 한계는 열린 항목. |

## 2026-11-30 현행 인계 · SP-EXPORT-E4D P1 취소 장부 구현과 DEBUG 앱 빌드 (task 164–165)

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다. 아래 159–163 절의 "취소 안전"과 "다음" 행은 이 절로 대체한다.

| 항목 | 기록 |
| --- | --- |
| 기준 | `feature/spectrum-effects` @ `f5b4209`, 원격 `795ebaf`, 7개 앞섬. P1 구현·시험과 문서 갱신은 커밋하지 않은 변경이다. |
| 취소 장부 | task 164: `SharedFrameRequestLedger` 구현(설계 §0.7). guarded Engine 실행 1회 **52/52 통과, 건너뜀 0**. 증거 `Results/SpExportE4d-P1Engine-T164-01/`(manifest `b8a0ff51…`). 장부 수준 증거이며 AVFoundation 계약 준수의 증거가 아니다. [설계 §0.7](PREVIEW-INTEGRATION-DESIGN.md#07-취소-장부-구현과-engine-검증-task-164-2026-11-30-확인--소스-근거) |
| 앱 빌드 | task 165: guarded DEBUG 앱 빌드 1회. 증거는 `Results/SpExportE4d-P1AppBuild-T165-01/`. 앱은 실행하지 않았다. |
| 빌드 결과 | **BUILD SUCCEEDED**, `xcodebuild` exit 0, 오류 0, guard 중지 없음, 207.95초. `ProjectStore.swift`와 Engine `SharedFramePreview.swift`가 앱 구성에서 처음 컴파일됐다. 새 경고 없음(39개 집합이 task 155와 같음). 컴파일러 RSS 표본 최대 1225.4 MiB, getrusage 최대 1234.1 MiB(한도 1280 MiB, 여유 작음). 앱: `/Volumes/Data/ON-THE-FRAME-Builds/DerivedData/SpExportE4d-P1AppBuild-T165-01/Build/Products/Debug/OnTheFrame.app`, 실행 파일 SHA-256 `64336759…`. 컴파일 성공일 뿐 runtime 검증이나 제품 수락이 아니다. |
| P2 필수 | 실제 취소 호출 스레드, 동시 수락·취소, 같은 큐·다른 스레드 재진입, `provablyEntered`와 실제 반환, 재진입 취소 뒤 접근자 사용, 취소 스레드의 `finishCancelledRequest`, 지연·UI 응답, item 교체·늦은 완료, CIContext 수명. |
| 다음 | 앱 실행(fixture, P1 꺼짐/켜짐)은 별도 승인. 그다음 P2 runtime 측정. |
| 판단 | P1 수락 아님. legacy C7 **FAIL**, E4-d **NO-GO**, 공개 Spectrum Export 차단, D2 조건부, D6 최종 OPEN. bit depth 표기 없음·ramp 순회 한계는 열린 항목. |

## 2026-11-30 현행 인계 · SP-EXPORT-E4D P1 Engine 검증과 취소 안전 검토 (task 159–163)

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다. 아래 158 절의 "다음" 행은 이 절로 대체한다.

| 항목 | 기록 |
| --- | --- |
| 기준 | `feature/spectrum-effects` @ `f5b4209`, 원격 `795ebaf`, 7개 앞섬. P1 구현(`SharedFramePreview.swift`, `ProjectStore.swift`, `SharedFramePreviewTests.swift`)과 `ProductionContentSafetyTests.swift` 정정은 커밋하지 않은 변경이다. 이 문서 갱신도 커밋하지 않았다. |
| Engine 검증 | task 162: guarded `swift test` 1회, **42/42 통과, 건너뜀 0**(P1 21, Normalizer 6, Export 회귀 15). 증거는 `Results/SpExportE4d-P1Engine-T162-01/`(manifest `615dcf96…`). 통제된 fixture의 Engine 범위에 한한다. |
| Reader 발견 | 시험의 기준 디코딩은 `alwaysCopiesSampleData = false`라야 독립 YUV와 정확히 같다. `true`는 CbCr가 다르다. 원인은 미확인이고, 제품 정책으로 일반화하지 않는다. [설계 §0.5](PREVIEW-INTEGRATION-DESIGN.md#05-engine-검증-결과-task-159162-2026-11-30-확인) |
| 취소 안전 | task 163 검토의 권고는 **B: 좁은 보정 구현 필요**. 하나의 lock 아래 수락·취소 장부를 두고, 대기 요청은 취소 호출 안에서 즉시 취소 완료한다. 구현하지 않았다. [설계 §0.6](PREVIEW-INTEGRATION-DESIGN.md#06-p1-취소-안전-검토-task-163-2026-11-30-소스-근거--제안) |
| 다음 | (1) 취소 장부 보정 구현과 결정적 단위 시험, guarded Engine 실행 1회. (2) guarded DEBUG 앱 빌드와 fixture 실행(P1 꺼짐/켜짐). (3) P2 runtime 생명주기 측정. 각각 별도 승인. |
| 판단 | P1 수락 아님. legacy C7 **FAIL**, E4-d **NO-GO**, 공개 Spectrum Export 차단, D2 조건부, D6 최종 OPEN. bit depth 표기 없음·ramp 순회 한계는 열린 항목. |

## 2026-11-30 현행 인계 · SP-EXPORT-E4D-P1-PRODUCTION-PREVIEW-MINIMAL-INTEGRATION-158 (P1 승인, 설계 갱신)

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다. 아래 155–157 절의 "다음" 행은 이 절로 대체한다.

| 항목 | 기록 |
| --- | --- |
| 기준 | `feature/spectrum-effects` @ `ab70a10`(작업 시작). 원격 `795ebaf`. 이 문서 커밋은 설계 문서와 결정·상태 기록만 담는다. P1 구현 소스와 시험 소스는 커밋하지 않은 변경으로 남는다. push 안 함. |
| 승인(D-051) | 경계 B2와 P1 범위(base 영상만, 기본은 기존 Preview, DEBUG 실행 인수로만 활성화, 계획 단계 fallback, 생명주기 안전은 필수). Release Engine 추출은 조건부. O-2·O-5·O-7은 미룸. [설계 §0](PREVIEW-INTEGRATION-DESIGN.md#0-소유자-승인과-p1-확정-사항-2026-11-30-kst-task-158-d-051) |
| 확인 | `cancelAllPending…`의 동기 비우기는 SDK 계약이라 유지하고 대기 시간만 줄인다. P1 composition은 Export에 도달하지 않는다(Export는 계획을 새로 만든다). |
| 다음 | P1 구현 검토. 이어서 엔진 컴파일·단위 시험, guarded DEBUG 빌드, fixture 실행(P1 꺼짐/켜짐)을 각각 별도 승인. |
| 판단 | 과거 판정 유지(155 `V3_REVIEW_REQUIRED` 포함). legacy C7 **FAIL**, E4-d **NO-GO**, 공개 Spectrum Export 차단, Cp13·x59 미해결, D2 조건부, D6 최종 OPEN. 독립 Export 수락 gate 정의는 찾지 못함(미해결 문서 항목). |

## 2026-11-30 현행 인계 · SP-EXPORT-E4D 155–157 (V3.2 런타임 1회, REVIEW 수용, 체크포인트, 제품 Preview 통합 설계)

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다. 아래 task 154 절의 "기준"과 "다음" 행은 이 절로 대체한다(그 절은 작성 당시에는 맞았다).

| 항목 | 기록 |
| --- | --- |
| 기준 | `feature/spectrum-effects`. 작업 시작 시 HEAD `3c019cf`, 원격 `795ebaf`. task 157에서 별도 로컬 커밋 2개를 만든다: A(v3.2 검증기·시험·문서, 이 문서 포함), B(DEBUG 계측 `SharedPlaybackProofSelfTest.swift`, 소스 SHA-256 `fe53a6c4…`). push 안 함. |
| 155 실행 | guarded DEBUG 빌드 1회 성공(179.74초, 컴파일러 RSS 표본 최대 1236.1 MiB / 한도 1280 MiB). 실행 1회(43.26초, 앱 트리 RSS 표본 최대 274 MiB). 체크포인트 14/14. 결과는 `Results/SpExportE4d-RuntimeV32-T155-01/`에 있다. |
| 155 판정 | **`V3_REVIEW_REQUIRED`(유지).** NO_FAULT_OBSERVED 13/14. REVIEW 1건(encodedDomain/S01 `LATE_CALLBACKS_OBSERVED`, render 1회). FAULT·INCOMPLETE·INPUT_INVALID 0. 실제 PLAY 표본 16/16은 기록된 SHA-256이 같고(직접 바이트 비교 아님), 정지 seek 10/10은 직접 바이트가 같다. |
| 156 검토 | 늦은 render의 요청 번호와 인과는 관측할 수 없다. 해당 시나리오의 닫힌 기록기에만 세어졌고, 늦은 획득·poll은 0이다. 재생 결함, 화소 결함, 다른 시나리오 오염, teardown 결함은 확립되지 않았다. [기록](DECISIONS.md#2026-11-30-task-155156-결과와-review-수용소유자-승인-sp-export-e4d-v32-checkpoint-and-production-preview-design-157) |
| 승인(D-050) | 권고 A: 불확실성을 유지한 채 제품 Preview 통합 *설계*로 진행한다. 무해하다는 증명이나 PASS가 아니며, 구현 승인도 아니다. PLAY 바이트 dump는 추가하지 않는다. |
| DEBUG 기술 부채 | `renderTraceComplete`가 hook 호출 수(렌더 후 취소 포함)와 finished 수를 비교해 거짓 "불완전"이 나온다(encodedDomain S01·S03·S04). 수정은 다음 승인된 계측 작업으로 미룬다. 앞 절의 `capturePreEncoderROI`·불필요한 `try` 항목도 그대로다(이번 빌드의 `try` 경고 위치는 59·737행). |
| 다음 | 제품 Preview 통합 설계 문서(task 157, 커밋 안 함, 소유자 검토 대기). 구현·빌드·실행은 각각 별도 승인. 앞으로 guarded 빌드 전에도 컴파일러·색인 프로세스 사전 점검이 필요하다. |
| 판단 | 과거 판정 유지. legacy C7 **FAIL**, E4-d **NO-GO**, 공개 Spectrum Export 차단, Cp13·x59 미해결, D2 조건부, D6 최종 OPEN, 실제 overlay 통합 미검증. |

## 2026-11-30 현행 인계 · SP-EXPORT-E4D-V3-STORAGE-RECOVERY-AND-RUNTIME-HARDENING-154 (저장공간 회수, v3.2 런타임 전 보강)

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다.

| 항목 | 기록 |
| --- | --- |
| 기준 | `feature/spectrum-effects` @ `3c019cf`. 원격 `795ebaf`보다 4커밋 앞서 있고 push 안 함. v3.2 검증기·문서와 DEBUG 계측은 커밋하지 않은 변경이다. |
| 저장공간 | 승인 목록 116개를 삭제했다(건너뜀 0). 관리 예산 22.20 → 12.10 GiB, 외부 볼륨 여유 +9.73 GiB(관측). 결과는 `Results/SpExportE4d-Hardening-T154-01/`에 있다. |
| v3.2 | S05 순차 완료 판정, 요구된 대체는 실제 취소가 있어야 충족, 종료 뒤 관측, 체크포인트·부분 실행([계약 §13](diagnostics/SHARED-PLAYBACK-V3.md), D-049). 시험 209개, mutation 28/28. 재연은 V3.1과 같다. 동결 후보는 `FROZEN-V3.2.*`(커밋 안 됨)이다. |
| 정정 | task 152 최종 mutation 기록은 import 오류로 무효였다. V3.1을 다시 점검한 결과는 16/16이다. |
| 다음 | 빌드 전에 편집기 색인(sourcekit-lsp·SourceKitService)을 멈춰야 한다. 빌드 1회와 실행 1회는 각각 별도 승인이 필요하다. 계측은 +651줄이라 컴파일러 RSS 위험이 크다. |
| 판단 | 과거 판정 유지. legacy C7 **FAIL**, E4-d **NO-GO**, 공개 Spectrum Export 차단, Cp13·x59 미해결. |

## 2026-11-30 현행 인계 · SP-EXPORT-E4D-SHARED-PLAYBACK-V3-FINALIZATION-AND-RUNTIME-PREP-152 (v3.1 정교화, 로컬 체크포인트, 런타임 준비)

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다.

| 항목 | 기록 |
| --- | --- |
| 기준 | `feature/spectrum-effects`. 작업 시작 시 HEAD `d8cafa0`, 원격 `795ebaf`. task 149 계측 커밋 `18b006c`를 만들었다. task 151·152 오프라인 체크포인트는 이 문서를 포함하는 별도 로컬 커밋이다. push 안 함. |
| 승인(2026-11-30) | v3.1 정교화 A·B·C(D-048), task 149·151 별도 로컬 커밋, DEBUG 계측 구현만 허용(컴파일·실행·커밋 아님), CLAUDE.md 문서 표 참조, push 없음. |
| 오프라인 | [계약 §12](diagnostics/SHARED-PLAYBACK-V3.md). 시험 163/163, mutation 16/16. 재연 TASK146·TASK149 = V3_INCONCLUSIVE(finding은 task 151과 같음). 동결 런타임 계획 §12.8과 `validate_runtime.py`. 결과는 `Results/SpExportE4d-RuntimePrep-20261130-01/`에 있다. |
| 런타임 준비 | 새 DEBUG 계측은 `SharedPlaybackProofSelfTest.swift`에 커밋하지 않은 변경으로 남는다. 컴파일·실행하지 않았고, 동결 hash와 diff는 결과 폴더에 있다. 빌드 1회·실행 1회는 별도 승인이 필요하다. |
| 열린 질문 | 계약 §11의 4(재생 중 seek 뒤 이전 버퍼 → 동결 규칙상 FAULT 가능)와 5(S01 표본 frame 0). |
| 판단 | 과거 판정 유지: 145 PASS(프레임 1개), 146 FAIL, 147 V2_INCONCLUSIVE, 149 DIAG149. legacy C7 **FAIL**, E4-d **NO-GO**, 공개 Spectrum Export 차단, Cp13·x59 미해결. 두 로컬 커밋은 제품 수락이 아니다. |

## 2026-11-30 현행 인계 · SP-EXPORT-E4D-SHARED-PLAYBACK-V3-OFFLINE-VALIDATOR-151 (계약·결정 문서화, 오프라인 검증기)

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다.

| 항목 | 기록 |
| --- | --- |
| 기준 | `feature/spectrum-effects` @ `d8cafa0`. 원격 `795ebaf`보다 2커밋 앞서 있고 push 안 함. 커밋 안 된 task 149 계측 `app/OnTheFrame/SharedPlaybackProofSelfTest.swift`(diff `bb7f513a`)는 보존했고, 커밋하려면 별도 승인이 필요하다. 이번 작업에서는 문서와 오프라인 도구만 추가했다(커밋 안 함). |
| 149–150 | 149: frame 0 중복의 특성을 밝혔다. 재생 명령 직후 다시 렌더된 같은 내용이었고, 요청은 frame 0 구간 안이었으며, 원인은 관측 불가다. DIAG149_NO_FAULT_OBSERVED_REPEAT_RECORDED. 150: 계약 개정 제안과 D2/D3/D6 패킷(읽기 전용). |
| 승인(2026-11-30) | v3 계약(D-044, STALE 허용 오차 0), D2 조건부 Apple γ1.961(D-045), D3 encodedDomain 방향(D-046), D6 잠정 안전 정책만(D-047, 최종은 열림). DEBUG 런타임은 별도 승인이 필요하다. |
| 151 오프라인 | [SHARED-PLAYBACK-V3.md](diagnostics/SHARED-PLAYBACK-V3.md). 검증기 `app/diagnostics/SharedPlaybackV3/`. 합성 시험 104/104 통과, mutation 9/9. 재연: TASK146_V3_OFFLINE_REPLAY = V3_INCONCLUSIVE(생명주기·요청 시각·해시 없음), TASK149_V3_OFFLINE_REPLAY = V3_INCONCLUSIVE(A·B OK, frame 0은 TRANSITION_REPEAT_COMPATIBLE. C는 end-of-item 미기록, D는 재생 Preview/Reader 표본 없음). 결과는 `Results/SpExportE4d-PlaybackV3-20261130-01/`에 있다. |
| 남은 런타임 항목 | end-of-item 알림, 일시정지 위치, 재생 Preview/Reader 표본 8개, 재개 재생, 빠른 전환, seek 대체, END_HOLD, 재시작, polling 범위 증거. |
| 판단 | 과거 판정 유지: 145 PASS(프레임 1개), 146 FAIL, 147 V2_INCONCLUSIVE, 149 DIAG149. legacy C7 **FAIL**, E4-d **NO-GO**, 공개 Spectrum Export 차단, Cp13·x59 미해결. |

## 2026-11-30 현행 인계 · SP-EXPORT-E4D 141–147 (DEBUG 증명·진단, 체크포인트)

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다. 외부 증거는 `/Volumes/Data/ON-THE-FRAME-Builds/Results/`의 `SpExportE4d-V1Validator-20261129-01`, `SharedCore-20261129-01`, `SharedPlayback-20261129-01`, `PlaybackV2-20261130-01`에 있다.

| 작업 | 기록 |
| --- | --- |
| 141 | 3영역(GEO-G / COLOR-F / GEO-E) 오프라인 검증기 프로토타입. ROI별 의존 규칙을 쓴다. task 139 재연 결과는 GEO-G INSUFFICIENT(x59), COLOR-F DISCREPANCY_OPEN(Cp13), GEO-E RECORDED다. 활성화하지 않았다. S2B FAIL 유지. |
| 142 | 소유자 결정 패키지(O-C7-17·2·14·15·5·16, D2/D3/D6 비교). Cp13 잔차 부호 정리: 관측 − 예측 = Cb −0.546, Cr −1.084. D2/D3/D6 **열림**. |
| 143 | 현재 Preview의 최종 합성(AVPlayerLayer + CALayer 오버레이)은 디스플레이와 무관한 오프스크린 관측이 **불가(NOT_OBSERVABLE)**하다. 제품 Export 오버레이는 Y′CbCr 코드값으로 합성하고, DEBUG S1은 선형광으로 합성한다(코드 확인). |
| 144 | Preview와 Export가 공유하는 프레임 합성기 설계 검토. 불변 snapshot을 instruction으로 전달하고, Preview는 AVPlayerItem.videoComposition, Export는 reader 어댑터를 쓴다. SDK 근거상 기술적으로 가능하다. |
| 145 | **Shared Frame Core DEBUG 증명 PASS(프레임 1개).** 같은 compositor가 Preview 경로(AVPlayerItemVideoOutput)와 Reader 경로(AVAssetReaderVideoCompositionOutput)에서 frame 10/30을 만들었고 바이트 단위로 같았다. 선형광 170/175, 인코딩 영역 126/152가 사전 기준과 정확히 일치했다. |
| 146 | 창 없는 재생에서 고유 프레임 90개(0–89)를 관측했고 신원·화소·seek가 정확했다. 다만 시작 frame 0이 두 번 전달되어 사전 규칙상 **PLAYBACK_TIMING_OR_PIXEL_FAIL**이며, 이 판정을 유지한다. **정정:** task 146 보고의 "seek 대상마다 두 번 렌더"는 틀렸다. seek 대상은 각각 한 번 렌더됐다(재생 중 렌더와 합쳐 센 오류). 두 번 렌더된 것은 frame 0뿐이다. |
| 147 | 중복 메커니즘은 **INCONCLUSIVE**다(seek→재생 인계가 가장 유력한 가설). 단계 인식 계약 `shared-playback-v2`를 제안했다(활성화 안 함). 합성 대조는 13/13 충족, task 146을 재연한 결과는 **V2_INCONCLUSIVE**다(단계·요청 시각·화소 해시·렌더 출처가 기록되지 않음). |
| DEBUG 기술 부채 | `capturePreEncoderROI`(136)는 더 이상 쓰이지 않는다. `SharedPlaybackProofSelfTest.swift:51`에 불필요한 `try` 경고가 있다. `PreviewOutputParityL1Patches.swift`(467줄)에 여러 진단이 섞여 있다. |
| 판단 | legacy C7 **FAIL**(134·136·139), E4-d **NO-GO**, 공개 Spectrum Export 차단, D2/D3/D6 열림. 관리 저장공간 조기 중지 39.25 GiB / hard 40 GiB. |

## 2026-11-29 현행 인계 · SP-EXPORT-E4D 색 정규화·기하 진단 113–140 (DEBUG, 문서 정리)

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다. 외부 증거 폴더는 `/Volumes/Data/ON-THE-FRAME-Builds/Results/` 아래의 `SpExportE4d-…` 이름으로 적는다.

| 대상 | 확인한 상태 |
| --- | --- |
| 기준 | `feature/spectrum-effects` @ `795ebaf`(원격과 같음). 커밋 안 된 DEBUG 변경 셋: `ExportService.swift`(내부 `exportSourceNormalizedDebug`), `SourceNormalizedComposition.swift`(새 파일, untracked, 136의 읽기 전용 출력 검사 hook 포함), `PreviewOutputParityL1Patches.swift`(S2B 장면, 136·139 캡처). 커밋하거나 되돌릴지는 결정 대기다. 115B(`d388046`), 116A(`1da8974`), 126 S1 normalizer(`795ebaf`)만 커밋됐다. |
| 113–128 | 113 L1 측정 계약 초안(제안, 미수락). 115A Preview·Export 패치 비교(탐색). 115B DEBUG L1 패치 기록기. 116A 관리 예산 결정. 117 독립 I_PCM fixture SD601/SD709(무손실, 해시 45개). 119 S0 MIXED 미실행. 121 S0C 동일성 gate STOP(패치 12 Cb 72→73). 123 S0E overlay 하위 실험 무효(행 원점 가정). 126 S1 `SourceColorNormalizer` 시험 5 PASS/1 FAIL(시험 설계 결함, 미재실행, NOT PASSED). 114·125는 작업 번호 대응을 확인하지 못했다. 118A·120·122·124·127–128은 기록은 있으나 이 인계에서 요약을 다시 확인하지 않았다. |
| 129 S2A | S1 정규화기를 실제 Export 경로(DEBUG)에 이었다. I601·I709 단일 소스 Export가 완료됐다(기술 연결, 임계값 없는 분석). **정정:** "compositor 원본 시각 = 출력 시각"은 QTMovieTime(=합성 시각)끼리 비교한 것이었다. 원본 PTS의 독립 증거가 아니다(131에서 확인). |
| 130 S2B 혼합 | **Export FAIL.** frame 10–13에서 `conflictingBufferMatrix`가 났다. `run130.zsh`의 "pass completed"는 Export 결과를 보지 않은 **거짓 완료 문구**다. 134부터 단계별 gate(validate134)로 판정한다. |
| 131–133 | 131: 한 합성 트랙에서 원본이 바뀌면 709 화소에 601 첨부가 남는다. 131의 `manifest.sha256`이 자기 자신을 목록에 넣어 자체 검사 1/22가 FAILED한다(증거는 그대로 둔다). 132: 트랙을 나눠도 같다. 133: 기본 설정에서 첨부는 첫 원본을 따르고, `canConformColorOfSourceFrames = YES`이면 각 선언과 같아진다. |
| 134 | canConform과 출처 검사를 넣었다. Export 완료 30/30. C1–C6·C8·C9 PASS, **legacy C7(기하) FAIL**(frame 20·21, x=240 겹침 경계). **S2B FAIL.** 분석기 결함 A·B는 공개했고, C7에는 영향이 없다. |
| 135–136 | 135: 경계 이동은 없고, 저대비 중점 판정이 취약하다. 136: 인코딩 전 x240 = 61로 legacy 규칙상 모두 통과했고, 디코딩 후 59·60으로 재현됐다 → **CLASS A**(차이는 compositor 인계 뒤, 하위 단계는 미구분). S2B FAIL 유지. |
| 137–138 | 기하 계약을 GEO-G(인코딩 전)와 GEO-E(인코딩 출력)로 나누는 제안(`s2b-geometry-v0`, 미활성)과 오프라인 프로토타입. 실제 판정은 INSUFFICIENT_EVIDENCE. 명칭: S2B C7(기하) ≠ G0 C7(출력 메타데이터). |
| 139 | 독립 CPU 기준(fixture 원본 화소, 선언 장면, γ1.961, 선형 합성 가정, bilinear, 리샘플링 가설 H1–H4)을 실행 전에 동결했다. 빌드 1회·Export 1회로 인코딩 전 30프레임을 모두 캡처했다. 측정한 짝 경계에서 공간 이동은 관찰되지 않았다(모델 없는 중심 ±0.023 px). **리샘플링 가설 H1(S-enc + fringe)**은 holdout 대부분과 일치했지만 **D 왼쪽 경계 x=59 화소는 불일치**(측정 24, H1 26.14, H2 16)다. H1은 완전히 검증된 것이 아니다. 사전 선언 규칙의 FAULT_DETECTED는 **Cp13 색차 잔차**(Cb 0.546, Cr 1.084) 때문이다. 디코딩은 legacy C7 FAIL(frame 20·21)을 재현했고, 디코딩 NV12는 134와 바이트 단위로 같다. |
| 140 | 오프라인 검토. ICC 곡선은 원본·목적지 모두 순수 γ1.9609375다(가정과 같음). ICC 원색 행렬(차이 2.7e-4), 원본 자르기, 출력 자르기로는 Cp13을 설명하지 못한다 → 원인 미확정. x59는 경계 모델이 불완전하다는 가설이다. 책임 분리 초안 `s2b-geometry-v1`(GEO-G / COLOR-F / GEO-E, 미활성). |
| 실험 상태 | S1 정규화기와 S2A·S2B 경로는 DEBUG 실험이다. 제품 Export, Preview, 공개 Spectrum Export는 바뀌지 않았다. γ1.961은 EXPERIMENTAL이고 opacity 0.5는 DEBUG 실험 값이다. |
| 열린 정책 | **D2**(Apple γ1.961 대 정식 BT.709 전달), **D3**(선형광 대 인코딩 영역 합성), **D6**(표기 없는·full range·지원 안 되는 원본) 모두 열려 있다. 기하 계약 결정 O-C7-1~16도 열려 있다. |
| 자원 | 관리 저장공간 조기 중지 **39.25 GiB**, hard **40 GiB**(2026-11-27 결정, 단일 기준 `app/scripts/storage-budget.sh`). 최근 측정 약 20.6 GiB. 아래 107 절의 "조기 중지 19.25"는 그때의 이전 값이다. |
| 판단 | **S2B FAIL**(legacy C7, 134·136·139). E4-d **NO-GO**. 공개 Spectrum Export 차단. |

**다음 승인(각각 별도).** `s2b-geometry-v1` 책임 분리 승인 여부 · COLOR-F Cp13 원인 조사 범위 · x59 경계 모델 조사 또는 제외 · DEBUG 변경 커밋/되돌림 · D2/D3/D6 정책

## 2026-11-27 현행 인계 · SP-EXPORT-E4D-DISPLAY-INDEPENDENCE-107 (문서 전용) / 103–106 기록

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다.

| 대상 | 확인한 상태 |
| --- | --- |
| 기준 | `feature/spectrum-effects` @ `d15bdf4`(원격 추적과 같음). 이번 작업은 문서만 바꿨고 커밋하지 않았다. 소스 91개 해시, G3-06 앱(`10ab8a22…`/`1b297e96…`, 서명 OK), G4-04 동결 모델 2개, runner v4 22/22, G5 fixture 팩 12/12, G5-01 증거 38/38, 106 증거 10/10을 다시 확인했고 모두 일치했다. |
| 103·104(외부 기록) | gray.mov 정본은 C1 `7cfa7790…`(세 후보는 한 fixture의 다른 세대). G5 fixture 팩은 `Results/SpExportE4d-G5FixturePack-20261126-01/`(12개, 읽기 전용 clone). |
| **105 G5-01** | **INCOMPLETE(1/22).** `C builtin`에서 gate가 "frozen CAL-B environment … differs"로 STOP했다(runner exit 5). 측정값은 backing scale 1, videoRect [237, 52, 960, 540]이고, G4-04 모델은 scale 2, [780, 104, 960, 540]이다. 앱이 모델을 스스로 거부해 보정 의존 판정 12개가 INCONCLUSIVE였다(거짓 PASS 없음). raw 관찰은 38 PASS, geometry NOT VERIFIED 6. 재시도와 aggregate는 하지 않았다. parity FAIL도 PASS도 아니다. |
| **106 scale 1 사전 점검** | **STOP BEFORE APP LAUNCH.** 내장 화면 하나, backingScaleFactor **1**, 2048×1330 pt @120 Hz(비 HiDPI). G5-01 사전 점검이 놓친 이유: system_profiler의 "3024 x 1964 Retina"는 현재 모드가 아니라 패널 원래 해상도였다. 외부 guard 합성 시험 14/14. 화면 설정은 바꾸지 않았다. |
| **G4-04** | scale 2 PASS는 **그 환경(내장 XDR, scale 2)에 한해 계속 유효하다.** 모델과 증거는 바꾸지 않았다. scale 1에서는 유효하지 않다. |
| **제품 요구사항(소유자 승인)** | [R-50 화면 독립성](PRODUCT.md#51-소유자-승인-추가-요구사항)과 [D-043](DECISIONS.md#2026-11-27-화면-독립성-제품-요구사항소유자-승인-sp-export-e4d-display-independence-107). 특정 모니터·해상도·HiDPI·scale·ICC 선택을 요구하지 않는다. 세부 A–I는 [DISPLAY-INDEPENDENCE.md](DISPLAY-INDEPENDENCE.md)에 있다. |
| **제품 대 진단** | 제품은 화면과 무관한 편집 의미와 내보내기다. 진단은 환경별 동결 CAL-B·RES-B다. 환경 불일치는 진단 전제 조건 실패이며 제품 비호환의 증거가 아니다. 출처·지문·G0 임계값·D-042 순서·첫 이상 정지는 그대로다. |
| 코드 감사(소스 읽기, 런타임 아님) | 제품 경로에서 scale 2 가정, 고정 해상도, 고정 Preview 크기, 화면 화소를 쓰는 내보내기, 모니터에 묶인 프로젝트 좌표를 **찾지 못했다**. 내보내기 입력은 스냅샷과 고정 `RenderSettings.m1`이다. 잠재 위험: 화면·배율 변경 처리 없음, 최소 창 크기를 한 번만 정함, 디스플레이 링크 빈도(60/120 Hz), 색 관리를 시스템에 맡김, scale 1의 0.5 pt 선. [§3](DISPLAY-INDEPENDENCE.md#3-제품-코드-감사-2026-11-27-소스-읽기) |
| scale 1 G4 준비(제안) | 소스·runner v4·gate·fixture에 막는 요인이 없다. 빌드도 필요 없다. 절차 공백은 새 G4용 실행 전 관찰이다(106 guard는 동결 모델이 있어야 동작하는 G5 전용). 순서: 환경 확인 → CAL-B → CAL-V → RES-B → RES-C(새 폴더, G4-04 보존) → PASS일 때만 그 모델로 G5. [§4](DISPLAY-INDEPENDENCE.md#4-진단-보정의-한계와-scale-1-g4-전략) |
| 다중 화면 행렬(제안) | A 내장 scale 1, B 내장 scale 2, C 외장 scale 1, D 외장 HiDPI, E 화면 사이 창 이동, F 편집 중 연결·분리, G 세션 사이 모드 변경. 첫 버전 필수: A·B·G, 그리고 소유자가 가진 외장 화면으로 C·E·F. 시험하지 않은 구성은 미검증. [§6](DISPLAY-INDEPENDENCE.md#6-다중-화면-검증-행렬-제안) |
| 열린 위험 | 화면 간 내보내기 동등성 런타임 증거 없음. 진단 지문은 프로필 이름만 비교함(ICC 바이트 아님). scale 1에서 videoRect가 실행 사이에 재현되는지 미검증. RES-B가 scale 1에서 INCONCLUSIVE일 가능성. 104의 G5 위험(previewEdge 허용 목록 등). |
| 자원 | 관리 저장공간 **18.36 GiB**(README 범위 재측정, 조기 중지 19.25), 보관본 19.26 GiB(따로 셈), 여유 692.63 GiB. |
| 판단 | G4: scale 2 PASS 유효, scale 1 미실행. G5: INCOMPLETE. E4-d **NO-GO**, 공개 Spectrum Export 차단. |

**다음 승인(각각 별도).**
- 새 G4용 실행 전 관찰 방식
- scale 1 G4-05 감독 실행
- 그 뒤 G5(scale 1 모델)
- 행렬 A 소유자 수동 점검
- 내보내기 비교기
- 외장 화면 진단

## 2026-11-26 현행 인계 · SP-EXPORT-E4D-RUNNER-V4-99 / G3-COLOR-V3-BUILD-100 / G4-COLOR-V3-RUNTIME-101

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다.

| 대상 | 확인한 상태 |
| --- | --- |
| runner v4(99, 소유자 승인) | 외부 `Results/SpExportE4d-G4G5RunnerV4-20261126-01/`(저장소 밖). gate.py v4는 G4 단계, G5 실행, AGG를 판정하고 handoff.py v4는 v3 내용 규칙을 쓴다. fixture 사전 검사를 하고, G5 뒤에 aggregate를 실행하며, INT/TERM이 오면 안전하게 멈춘다. **OFFLINE-READY**: gate 단위 시험 103/103 PASS, runner 전체 흐름 시험 33/33 PASS(합성 데이터, mock `open`). Swift가 쓴 golden 동결 모델로 binding 재계산이 일치하는지 확인했다. 오프라인 시험에서 **gate STOP이 runner에서 사라지던 결함**(`if … fi` 뒤에 `${pipestatus[1]}`을 읽음)을 찾아 고쳤다. 1차 기록은 보존했다. 이전 G1·v2·v3 runner는 바뀌지 않았다. |
| G3-06 빌드(100, 소유자 승인 "승인, 지켜봄") | 감독 Debug 빌드 1회(G3-05와 같은 명령, 출력 경로만 다름): **BUILD SUCCEEDED**, exit 0, 172 s, 오류 0. v3 파일 셋(ColorV3·G4V3·G5V3)과 수정한 Models·Judge·SelfTest가 처음으로 컴파일·링크됐다. 경고 집합은 G3-05와 같고 FullPreview 파일의 경고는 0이다. 서명 검증 OK, entitlements 동일. 앱 `10ab8a22…`, debug.dylib `1b297e96…`. 컴파일러 최대 RSS **1242 MiB**(한도 1280), 트리 1899 MiB. 컴파일 증거일 뿐 런타임 증거는 아니다. |
| G4-04 실행(101, 소유자 승인 "내장 화면에서 실행, 지켜봄") | G3-06 앱 + runner v4로 실제 G4 1회를 실행했다(`Results/SpExportE4d-G4-20261126-04/`). **CAL-B → CAL-V → RES-B → RES-C 모두 gate 통과, G4 PASS.** 화면: **내장 Liquid Retina XDR, backing scale 2**. 2:1 달성(480×270 pt = **960×540 px**, 물리 원점 [780, 104] 정수). 단계별 결과는 다음과 같다. CAL-B PASS(허용성 통과, 최대 \|M−I\| 0.00186, \|b\| 0.00101; 검증셋 ΔE00 lab.v2 평균 0.180·최대 0.333; 회색 단조). CAL-V 잔차 RECORDED(평균 0.345·최대 0.524), 샌드박스 앱이 `$RUN/frozen` clone을 읽었다. RES-B는 **area 확정**(검증 RMS **0.333**, 최대 **2.992**; 나머지 후보는 RMS 20–25). RES-C PASS(검증 RMS **0.674**, 최대 2.992; frame5.fidelity 509434/509436 ±6, managed 색 일치이며 raw 화소 일치가 아님). 동결 모델: CAL-B `b32fbe20812841c5`, RES-B area, v3 계약과 binding 유효. 프레임 신원과 캡처 신선도 PASS(오래된 표본·이전 세대 거부). 전체 화면 배치의 geometry 가장자리는 NOT VERIFIED(정해진 문구). fixture·앱·runner·저장소는 바뀌지 않았다. |
| 범위와 한계 | G4 PASS는 **이 Mac의 내장 XDR 화면(scale 2)에서 얻은 parity-color-v3 managed 판정**에 한정된다. G4-03의 외장 모니터(scale 1)에서는 재현을 확인하지 않았다(화면 이식성). **G5 NOT RUN.** G5 fixture 폴더(otf-TA·otf-TB·plate-red 수집, gray.mov는 서로 다른 판 셋 중 정본 결정 필요)와 **독립 표기 BT.709·SMPTE-C fixture**(G2 개정과 소스 변경)는 남아 있다. G5에는 같은 화면과 G4-04 동결 모델이 필요하다. |
| 판단 | E4-d **수락 안 됨(NO-GO)**, 실험 합성기 제품 통합 NO-GO, **공개 Spectrum Export 차단**. |

**다음 승인(각각 별도).**
- G5 fixture 준비(gray.mov 결정 포함)
- 독립 표기 fixture(G2 개정)
- G5 실행
- 필요하면 외장 화면에서 G4 재현

## 2026-11-26 현행 인계 · SP-EXPORT-E4D-COLOR-V3-G5-INTEGRATION-98

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다.

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects` @ `cff115c` 위의 **커밋하지 않은 변경**: 수정 9개(이번에 `FullPreviewParityJudge.swift`·`FullPreviewParitySelfTest.swift`·DECISIONS·HANDOFF)와 새 파일 3개(`FullPreviewParityColorV3.swift`, `FullPreviewParityG4V3.swift`, 이번에 추가한 `FullPreviewParityG5V3.swift`). |
| 97 상태 | G4 v3 연결 그대로(G4 시험 59/59 재실행 통과). SelfTest 컴파일은 여전히 NOT VERIFIED. |
| 98 구현(소유자 승인 "승인", DEBUG만) | 감사 결과 동결된 v3 매핑과 충돌은 없었다. 바꾼 곳은 다음과 같다. **managed 색**: previewVsExportColour와 C5.previewFollowsDeclaration가 보정된 캡처를 v3 예측(lab.v2)과 비교한다. Export쪽 C5(lab.v1)와 C5 적격 조건은 그대로이고, 97의 임시 보호 조치는 뺐다. **Preview 마스크**: 영역 검출에서만 기준값을 v3 forward로 같은 표현에 맞추며, 판정은 raw 기하로 남는다. **previewEdge**: 두 가설값을 재표본화한 뒤 forward를 한 번 적용한다(raw 가장자리 기하). **gapBlackPreview**: 보정된 캡처로 잰다(managed, v3 CAL-B가 없으면 INCONCLUSIVE). **C1/C2 previewPixels**: 같은 v3 CAL-B로 보정된 장면끼리만 비교한다(요약에 계약과 CAL-B 지문 추가). **C5.M2/M3**: 판정한 프레임마다 Export와 Preview 판정이 모두 있어야 PASS다. geometry·마스크·previewEdge의 표현은 values `representation.managedCalibrated`로 기록하며 detail은 바꾸지 않았다. D041 = C1 ∧ C3 ∧ C5, 임계값, 계약, 제품 코드, 실행기, gate.py는 변경 없음. |
| 검증 | 외부 `Results/SpExportE4d-ColorV3G5Integration-20261126-01/`. 순수 type-check는 첫 실행에서 하네스 식 1개 오류(저장소 파일 0) 뒤 `typecheck-pure-2`에서 0/0. 새 G5 시험은 첫 실행 52/2(K1·T1 하네스 기대값 오류, 기록 보존) 뒤 `run-g5v3-2`에서 **54 PASS / 0 FAIL**. 회귀는 G4 59/59, v3 핵심 131/131, geometry 17/17, stale 29/29, G1/G2 52/52(하네스 호출 3곳을 새 매개변수 이름으로 바꿈). 합성 PASS는 런타임 증거가 아니다. |
| runner v4 | 같은 폴더의 `runner-v4-requirements.md`(97 항목 1–5와 98 항목 6–11: 원장 식별자, 표현 값, 요약 필드, 합성 의미, 예상 INCONCLUSIVE, 정지 조건). 실행기는 구현하지 않았다. |
| 판단 | G4 INCONCLUSIVE(G4-03), RES-C NOT RUN, G5 차단, E4-d 수락 안 됨, 공개 Spectrum Export 차단. |

**남은 일(각각 별도 승인).**
- runner v4
- G2 독립 표기 fixture(BT.709·SMPTE-C, 이전과 다른 값, 검증 전용)
- 감독 G3 빌드: SelfTest와 앱 의존 연결의 첫 컴파일
- CAL-B부터 G4, 그 뒤 G5

## 2026-11-26 현행 인계 · SP-EXPORT-E4D-COLOR-V3-G4-INTEGRATION-97

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다.

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects` @ `cff115c` 위의 **커밋하지 않은 변경**: 기존 8개 파일 중 이번에 `FullPreviewParityModels.swift`·`FullPreviewParitySelfTest.swift`·DECISIONS·HANDOFF를 수정. 새 파일 `FullPreviewParityColorV3.swift`(95·96)와 `FullPreviewParityG4V3.swift`(97). |
| 구현(소유자 승인 "승인", DEBUG만) | **CAL-B**: 목표값을 v3 P(선언 행렬·디코딩 범위 → E-clip → γ1.96 → 원색 → G-clip → OETF)로 바꿨다. 제약·검증셋 ΔE00(lab.v2)·회색 단조를 각각 기록하고, 판정 순서(INCONCLUSIVE/FAIL/PASS)를 적용해 v3 식별자와 결합 지문을 담아 동결한다. **CAL-V**: v3 수락을 통과한 동결 CAL-B만 쓰는 managed 잔차(RECORDED)다. **RES-B**: E-clip 원본 휘도, 후보 6개를 인코딩 영역에서 재표본화한 뒤 v3 변환을 한 번 적용, 임계값 v1. **RES-C·frameK.fidelity**: 동결 v3 CAL-B와 RES-B만 쓴다. **모델 수락**: v1(계약 없음)·폐기 v2·틀린 지문·바뀐 결합값·행렬 손상·다른 CAL-B·환경 불일치는 거부하고, 이전 동결 파일은 이전·수정하지 않는다. **보호 조치**: M 장면의 v1 Preview 색 판정(C5 Preview, previewVsExportColour)에는 v3 CAL-B를 넘기지 않으며, C1–C7 통합 전까지 INCONCLUSIVE와 notes 기록이 남는다. Judge·캡처·제품 코드·임계값·후보 커널·geometry 문구는 변경하지 않았다. |
| 검증 | 외부 `Results/SpExportE4d-ColorV3G4Integration-20261126-01/`. 순수 파일 type-check(+ColorV3+G4V3, strict concurrency complete, `-DDEBUG`)는 첫 실행에서 오류·경고 0. 새 G4 시험은 첫 실행 58/1(S3는 하네스 설계 오류, 기록 보존) 뒤 `run-g4v3-2`에서 **59 PASS / 0 FAIL**. 회귀는 v3 핵심 131/131, geometry 17/17, stale 29/29, G1/G2 52/52. **`FullPreviewParitySelfTest.swift`(앱 의존)는 컴파일 NOT VERIFIED**(감독 G3 빌드 필요). 실제 Preview/Export parity 주장은 없다. |
| 결과 형식 | 결과에 `colorContract`가 추가됐고, 동결 CAL-B·RES-B 필드와 수락 note 형식이 바뀌었다. 현재 runner v3/gate.py는 v3 결과에서 멈춘다(예: `frozen CAL-B <지문>` 정확 비교). 요구 사항은 같은 폴더의 `runner-v4-requirements.md`에 있다. **G4 실행은 runner v4가 검증될 때까지 막힌다.** |
| 판단 | G4 INCONCLUSIVE(G4-03), RES-C NOT RUN, G5 차단, E4-d 수락 안 됨, 공개 Spectrum Export 차단. |

**남은 일(각각 별도 승인).**
- C1–C7 v3 통합: C5 Preview, previewVsExportColour, previewEdge, masks의 managed 표현
- runner v4/gate.py/handoff.py
- G2 독립 표기 fixture(BT.709·SMPTE-C)
- 감독 G3 빌드(SelfTest 첫 컴파일)
- CAL-B부터 G4, 그 뒤 G5

## 2026-11-26 현행 인계 · SP-EXPORT-E4D-COLOR-V3-CLOSURE-96

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다.

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects` @ `cff115c` 위의 **커밋하지 않은 변경**: 기존 8개 파일(이번에는 DECISIONS·HANDOFF만 추가 수정)과 `FullPreviewParityColorV3.swift`(이번에 수정). |
| CAL-B 경계(소유자 승인) | 허용성 검사를 뺄셈 방식에서 경계 포함 직접 구간 비교로 바꿨다: 대각 0.90 ≤ M ≤ 1.10, 비대각 −0.10 ≤ M ≤ 0.10, 오프셋 −0.04 ≤ b ≤ 0.04, 유한값만. 각 소수 경계는 가장 가까운 Double 상수이며 엡실론이 없다. 저장된 1.10은 이제 허용되고, 바로 다음 Double은 거부된다. 계약 v3(3,665바이트, `22521502dd4ea3e1`)와 임계값 v1(`b2cd7ba0367c680d`)은 그대로이고 새 버전이 아니다. |
| 판정 분류(소유자 승인) | `execution`은 실행 메타데이터다(SelfTest:54 실행 오류 NOT RUN, 색·화소 판정 아님). `C1`·`C2`·`C1.frameK`·`C2.frameK`는 합성(C1/C2 전제 조건 표식)이다: Judge:488–500에서 활성 층 2개 미만·ROI·기록 없음·공통 프레임 없음일 때만 나오는 INCONCLUSIVE/NOT RUN이다. 실제 하위 판정은 raw(exportPixels·patchDE)와 managed(previewPixels)로 따로 분류되어 있다. 상위 집계(FAIL 하나면 FAIL, 모두 PASS여야 PASS, 그 밖은 NOT RUN/INCONCLUSIVE)는 기존 그대로이며 Judge·SelfTest는 수정하지 않았다. |
| 검증 | 외부 `Results/SpExportE4d-ColorV3Closure-20261126-01/`. v3 시험 **131 PASS / 0 FAIL**: 95번 88개(기대값 둘 변경 — 대각 1.10 허용, `execution`·C1/C2 분류) + 새 경계 시험 43개(경계값 허용, 바로 밖 값 거부, NaN·무한대 거부, 판정 우선순위). 회귀 geometry 17/17, stale 29/29, G1/G2 52/52. 순수 type-check는 하네스 오류로 두 번 실패한 뒤(저장소 파일 오류 0, 기록 보존) `typecheck-pure-3`에서 0/0. 앱 컴파일은 하지 않았다. |
| 판단 | v3 런타임 통합은 비활성 상태다. G4 INCONCLUSIVE, RES-C NOT RUN, G5 차단, E4-d 수락 안 됨, 공개 Spectrum Export 차단. |

**남은 일(각각 별도 승인).**
- v3 런타임 통합: SelfTest·Judge·Models의 CAL-B·RES-B·RES-C·C5 Preview, 동결 모델의 `colorContract`, 실행기 v4/gate.py
- G2 독립 표기 fixture(BT.709·SMPTE-C, 이전과 다른 값, 검증 전용)
- G3 빌드
- CAL-B부터 G4, 그 뒤 G5

## 2026-11-26 현행 인계 · SP-EXPORT-E4D-ARTIFACT-ARCHIVE-94 / COLOR-V3-CORE-95

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다.

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects` @ `cff115c` 위의 **커밋하지 않은 변경**: 기존 8개 파일(이번에는 DECISIONS·HANDOFF만 추가 수정)과 새 파일 `app/OnTheFrame/FullPreviewParityColorV3.swift`. |
| Group A 보관(94, 소유자 승인 "승인 (세 폴더만)") | `DerivedData/SpExportE4d-G3-20261126-01·03·04`를 같은 APFS 볼륨 안에서 `/Volumes/Data/ON-THE-FRAME-Archives/derived-data-g3-groupA-20261126-01/`로 `mv -n` 이동했다. 삭제는 없다. 파일 3,141개(1,047개씩)의 SHA-256이 이동 전후 같고, 합계 1,078,644 KiB다. 복원 정보는 `…/derived-data-g3-groupA-20261126-01.meta/RESTORE.md`(덮어쓰지 않는 복원 명령과 점검), 이동 기록은 `Results/SpExportE4d-ArtifactArchive-20261126-01/`에 있다. 관리 저장공간은 18.83 → **17.81 GiB**이고, 물리 여유 공간은 693.21 GiB로 변화 없다. |
| 옛 절대 경로 의존 | 복원 전까지 다시 실행할 수 없음: G3-01·03·04의 `build.zsh`·`sample.zsh`, G4-01·02의 `g4.zsh`. 옛 경로를 적은 기록: 각 G3의 `build.log`·`app-binary.sha256`. 스크립트는 수정하지 않았다. |
| v3 핵심 구현(95, 소유자 승인) | DEBUG 전용 순수 계산 파일 하나다. 정준 문자열 46필드를 정본 파일에서 그대로 옮겨 Swift에서 **3,665바이트·SHA-256 `f45297f1…`·FNV-1a 64 `22521502dd4ea3e1`을 재현**했다. 그 밖에 BT.709·SMPTE-C 변환, γ 1.96, sRGB 곡선, E·G 자르기 기록, `lab.v2`, CAL-B v3(적용식, 원소별 허용성, 판정 우선순위), 모델 버전 거부, raw/managed 값 구분을 담았다. **호출하는 곳이 없으며** v1 실행 경로와 기존 parity 파일 9개는 바이트 단위로 그대로다. |
| 95 검증 | 감시 단계, 외부 `Results/SpExportE4d-ColorV3Core-20261126-01/`. 순수 파일 type-check(strict concurrency complete, `-DDEBUG`)는 첫 실행에서 하네스 오류 4건(저장소 파일 0)이 나와 하네스를 고친 뒤 0/0이 됐다. v3 시험 A–T **88 PASS / 0 FAIL**: Python 독립 참조 1e-12, 공개 IEC sRGB 행렬, ColorSync(CoreGraphics) 최대 차이 0.000043. 기존 회귀 geometry 17/17, stale 29/29, G1/G2 52/52. 최대 RSS 254 MiB. 앱 빌드는 하지 않았다. |
| 판단 | G4 INCONCLUSIVE, RES-C NOT RUN, G5 차단, E4-d 수락 안 됨, 공개 Spectrum Export 차단. |

**남은 일(각각 별도 승인).**
- v3 통합: CAL-B·RES-B·RES-C·C5 Preview 판정을 v3 함수로 바꾸고 동결 모델에 `colorContract`를 기록·검사하는 작업. 대상은 SelfTest·Judge·Models와 실행기 v4/gate.py이며, 판정 이름이 정해지지 않은 `execution`과 `C1/C2.frameK` 묶음의 기록부 소유도 정해야 한다.
- G2 독립 표기 fixture(BT.709·SMPTE-C) 개정
- G3 빌드(새 파일이 동기화 그룹으로 자동 포함된다)
- CAL-B부터 G4, 그 뒤 G5

## 2026-11-26 현행 인계 · SP-EXPORT-E4D-G0-COLOR-CONTRACT-93

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다.

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects` @ `cff115c` 위의 **커밋하지 않은 변경** 8개 파일(이번에는 DECISIONS·HANDOFF만 추가 수정). |
| 색 계약 | **현행 `parity-color-v3`, 지문 `22521502dd4ea3e1`**(3,665바이트, SHA-256 `f45297f1…`, Python·Perl 일치). `parity-color-v2` `bb41977d54f69e42`는 폐기(기록 보존). 소유자 승인 셋: C5 범위는 트랙 `FullRangeVideo` 명시만(버퍼 420v는 변환 전용), CAL-B `out = clamp01(M·capture + b)`와 원소별 제약(경계값 포함, 자르거나 다시 적합하지 않음), 판정 순서(제약 위반 INCONCLUSIVE → 검증 실패 FAIL → PASS, 검증 FAIL은 항상 기록). 임계값 v1 그대로. [결정](DECISIONS.md#2026-11-26-parity-색-계약-v3-재고정g0-개정-소유자-승인-sp-export-e4d-g0-color-contract-93) |
| 구현 | 없음. Swift에서 정준 문자열이 재현되는지는 미검증. |
| 판단 | G4 INCONCLUSIVE, RES-C NOT RUN, G5 차단, E4-d 수락 안 됨, 공개 Spectrum Export 차단. |

**다음 승인(각각 별도).** v3 소스 구현과 순수 시험 → G2 독립 표기 fixture 개정 → 필요하면 묶음 A 보관 이동(관리 18.83 GiB, 조기 중지 19.25) → G3 빌드 → CAL-B부터 G4.

## 2026-11-26 현행 인계 · SP-EXPORT-E4D-G0-COLOR-V2-FREEZE-91

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다.

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects` @ `cff115c` 위의 **커밋하지 않은 변경** 8개 파일(이번에는 DECISIONS·HANDOFF만 추가 수정). |
| G0 개정 | **확정(소유자 승인 2026-11-26):** DEBUG 진단 전용 `parity-color-v2`. 원색 709·SMPTE-C(D65), 전달 함수 `ITU_R_709_2`만, 행렬 709·601. 디코딩 → 인코딩 영역 공간 예측 → γ 1.96(가설) → 원색 행렬 → 선형 sRGB 채널별 자르기(기록, 제외 없음) → sRGB OETF → 제약 CAL-B v2(\|M−I\| ≤ 0.10, \|b\| ≤ 0.04). managed Lab `lab.v2`. v1 γ 2.4 Lab은 raw의 Export 쪽 C5에서만 쓴다. raw·managed 기록부와 C1–C7 소유를 정했다. v1 모델은 거부되고, 임계값 v1 `b2cd7ba0367c680d`는 그대로다. [결정](DECISIONS.md#2026-11-26-parity-색-계약-v2-고정g0-개정-소유자-승인-sp-export-e4d-g0-color-v2-freeze-91) |
| 구현 | 없음. 소스·fixture·빌드·실행 없음. 초안 지문 `bb41977d54f69e42`가 구현에서 재현되는지는 미검증이다. |
| 보관본 | 2026-11-23 ARTIFACT-CLEANUP-16 승인으로 삭제된 옛 DerivedData 보관본 둘은 설명되지 않은 누락이 아니다(아래 SP-EXPORT-E3-CHECKPOINT 기록). |
| 판단 | G4 INCONCLUSIVE, RES-C NOT RUN, G5 차단, E4-d 수락 안 됨, 공개 Spectrum Export 차단. |

**다음 승인(각각 별도).** v2 소스 구현과 순수 시험(수치 참조 포함) → G2 독립 표기 fixture(BT.709, SMPTE-C) 개정 → 필요하면 묶음 A 보관 이동(관리 18.83 GiB, 조기 중지 19.25) → G3 빌드 → CAL-B부터 G4.

## 2026-11-26 현행 인계 · SP-EXPORT-E4D-G4-TONE-TRIAGE-87

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다.

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects` @ `cff115c` 위의 **커밋하지 않은 변경** 8개 파일. |
| G3-05 | PASS(컴파일·링크·서명). 앱 `2aa2e7ef…`/`84c1fd31…`. |
| G4 세 번째 실행 | 2:1 달성(960×540, 정수 원점, 실행 증거). CAL-B·CAL-V CONTINUE. RES-B STOP: `RES-B.model` INCONCLUSIVE(area 검증 RMS 4.01·최대 8.96, 한도 2/8). RES-C NOT RUN. **G4 INCONCLUSIVE.** |
| 색조 감사 | 공간 표본화는 거의 맞고(고정 감마 1.961 → sRGB 가정에서 RMS 0.63), 남은 오차는 아핀 CAL-B가 화면 경로의 비선형 색조를 나타내지 못하는 데서 온다는 것이 뒷받침되는 가설이다. 실제 내부 변환은 미검증. [기록](DECISIONS.md#2026-11-25-전체-preview-대-export-parity-1단계-설계제안-g0-승인-대기)의 G4 세 번째 실행 항목. |
| 판단 | G5 차단, E4-d 수락 안 됨, 공개 Spectrum Export 차단. |

**다음 승인.** CAL 색조 모델에 대한 소유자의 G0 결정(고정 변환 추가 / 모델 확장 / 현재 계약 유지). 임계값 완화는 선택지가 아니다.

## 2026-11-26 현행 인계 · SP-EXPORT-E4D-G4-GEOMETRY-FIX-84

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다.

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects` @ `cff115c` 위의 **커밋하지 않은 변경** 8개 파일. 이번 정정은 `FullPreviewParityLayout.swift`(순수 `TwoToOne`)와 `FullPreviewParitySelfTest.swift`(`attemptTwoToOne`). |
| 진단(83) | 2:1 창 시도가 비례 보정과 반올림으로 871 ↔ 869를 오가 시작 크기로 끝났다(계산 재구성, 실행 미기록). 계산상 창 870이면 960×540·정수 원점. |
| 정정(84) | DEBUG만: 측정 오차 방향의 물리 픽셀 단위 조정, 매번 다시 측정, 무반응·제약·세 번째 같은 크기·8회에서 중지, 마지막 변경 뒤 확인, 시도별 기록. 2:1은 선택 사항 그대로. 기하 시험 17/17, 기존 29/29·52/52 PASS. 앱 의존 컴파일 NOT VERIFIED. [기록](DECISIONS.md#2026-11-25-전체-preview-대-export-parity-1단계-설계제안-g0-승인-대기)의 2:1 항목. |
| 판단 | G4-02 INCONCLUSIVE 그대로, G5 차단, E4-d 수락 안 됨, 공개 Spectrum Export 차단. |

**다음 승인.** 새 G3 Debug 빌드 1회(감시), 그 뒤 새 결과 폴더에서 CAL-B부터 G4.

## 2026-11-26 현행 인계 · SP-EXPORT-E4D-G4-RESB-TRIAGE-82

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다.

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects` @ `cff115c` 위의 **커밋하지 않은 변경** 8개 파일(정정 소스 6개와 문서). |
| G3-04 | PASS(컴파일·링크·서명). 앱 `e466995c…`/`529a210e…`. |
| G4 두 번째 실행 | CAL-B CONTINUE, CAL-V CONTINUE, RES-B STOP(`RES-B.model` INCONCLUSIVE, 후보 6개 모두 검증 RMS 20–27·최대 118–134로 한도 2/8 초과), RES-C NOT RUN. **G4 INCONCLUSIVE.** 오래된 캡처 거부와 동결 CAL-B 샌드박스 읽기는 실행으로 확인됐다. |
| RES-B 원인 | 확인됨: 기하·색 순서·압축은 원인이 아니고, Preview 비율 0.500926(2:1 미달성)에서 화면 경로의 1-px 선 응답(0–246)을 축소 때 넓혀지는 승인 후보 6개로는 나타낼 수 없다. 뒷받침되는 가설: 넓히지 않은 이중선형 표본화. 미검증: 정확한 2:1에서의 결과, 2:1 시도가 실패한 이유. [기록](DECISIONS.md#2026-11-25-전체-preview-대-export-parity-1단계-설계제안-g0-승인-대기)의 G4 두 번째 실행 항목. |
| 판단 | G5 차단, E4-d 수락 안 됨, 공개 Spectrum Export 차단. |

**다음 승인.** 2:1 창 시도 실패의 읽기 전용 조사, 그 뒤 DEBUG 시험 장치의 정확한 2:1 정정(새 빌드)과 RES 단계 2:1 필수 여부(G0 변경)에 대한 소유자 결정.

## 2026-11-26 현행 인계 · SP-EXPORT-E4D-G4-STALE-CAPTURE-FIX-79

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다.

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects` @ `cff115c` 위의 **커밋하지 않은 변경**: 이전 정정(Color·IO·Judge·SelfTest)과 이번 시험 장치 정정(`FullPreviewParityLayout.swift`·`FullPreviewWindowCapture.swift`·`FullPreviewParitySelfTest.swift`). |
| G4 첫 실행 | G3-03 앱과 실행기 v3로 1회. CAL-B에서 `frame15.previewIdentity` FAIL로 중지(Preview가 frame 5). CAL-V·RES-B·RES-C NOT RUN. 이 실행의 동결 CAL-B는 쓰지 않는다. |
| 원인 | 확인됨: 받아들인 frame 15 표본 세 개가 모두 `seek(15)` 요청 전에 그려진 프레임(캡처 대기열 밀림)이었고, 안정성 규칙이 새 표본인지 확인하지 않았다(시험 장치 결함). AVPlayerLayer 표시 시점은 미검증. |
| 정정 | DEBUG 시험 장치만: 탐색 완료 확인 뒤 mach 틱 경계, 경계 이후 displayTime만 수락, grab 세대 분리, v1 안정성 그대로, 코드 있는 fixture는 요청한 코드일 때만 수락(다르면 기록·시간 초과 때 식별 FAIL). 순수 시험 29/29, 기존 52/52 PASS. 앱 의존 파일 컴파일 NOT VERIFIED. [기록](DECISIONS.md#2026-11-25-전체-preview-대-export-parity-1단계-설계제안-g0-승인-대기)의 G4 첫 실행 항목. |
| 판단 | G4 미완료, 샌드박스 동결 모델 읽기 미검증, G5 차단, E4-d 수락 안 됨, 공개 Spectrum Export 차단. |

**다음 승인.** 새 G3 Debug 빌드 1회(감시), 그 뒤 새 결과 폴더에서 G4를 CAL-B부터 다시 실행.

## 2026-11-26 현행 인계 · SP-EXPORT-E4D-G4-GATE-FIX-72

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다.

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects` @ `cff115c`(원격과 같음) 위의 **커밋하지 않은 변경**: G2 색 선언 정정(Color·IO·Judge)과 G4 의존 사유 정정(`FullPreviewParitySelfTest.swift`). |
| G3 | PASS — 단, G4 정정 **이전** 소스 스냅숏에 대해서만. 새 SelfTest 변경은 그 바이너리에 없다. |
| G4 정정 | 판정할 수 없는 충실도가 실제로 공급된 동결 모델과 이번 실행에서 맞춘 모델을 구분해 기록(구조 필드 `dependency.*`). 외부 실행기 v2와 `gate.py`는 단계·이름·구조 필드가 정확히 맞는 예상 의존 INCONCLUSIVE만 진행시킨다. 오프라인 34/34 PASS(인공 JSON). SelfTest 컴파일은 NOT VERIFIED. [기록](DECISIONS.md#2026-11-25-전체-preview-대-export-parity-1단계-설계제안-g0-승인-대기)의 G3/G4 항목. |
| G4 실행 | NOT RUN. |
| 판단 | E4-d 수락 안 됨, 실험 합성기 제품 통합 NO-GO, 공개 Spectrum Export 차단. |

**다음 승인.** 새 G3 Debug 빌드 1회(감시), 그 뒤 G4 단계 묶음 실행.

## 2026-11-26 현행 인계 · SP-EXPORT-E4D-G2

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다.

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects` @ `cff115c`(원격과 같음) 위의 **커밋하지 않은 변경**: `FullPreviewParityColor.swift`, `FullPreviewParityIO.swift`, `FullPreviewParityJudge.swift`(색 선언 해석 정정). |
| G2 | PASS(소유자 수락). otf-dev 빌드·fixture 8개 생성 1회, SHA-256 8/8 검사 전후 일치. 표기 fixture는 네 속성 + `FullRangeVideo` false 명시, SDU·HDU는 트랙 선언 없음(디코딩 버퍼에는 디코더 기본 첨부). fixture: `/Volumes/Data/ON-THE-FRAME-Builds/Results/SpExportE4d-G2-20261126-01/fixtures/` |
| 정정 | 선언은 트랙에서만, 디코딩 버퍼 값은 관찰(채우지 않음, 모순은 기록), 420v 범위는 변환 속성. 순수 점검 52/52 PASS, v1 지문 `b2cd7ba0367c680d`. `FullPreviewParityIO.swift` 컴파일은 G3 전 NOT VERIFIED. [기록](DECISIONS.md#2026-11-25-전체-preview-대-export-parity-1단계-설계제안-g0-승인-대기)의 G2 항목. |
| 판단 | E4-d 수락 안 됨, 실험 합성기 제품 통합 NO-GO, 공개 Spectrum Export 차단. |

**다음 승인.** 정정의 커밋 여부, 그 뒤 G3(감시하는 앱 Debug 빌드).

## 2026-11-26 현행 인계 · SP-EXPORT-E4D-G1-CLOSURE

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다. 바로 아래 G1 정정 인계에 이어진다.

| 대상 | 확인한 상태 |
| --- | --- |
| 소유자 결정 | Option A → [D-042](DECISIONS.md#18-전체-preview-parity-진단의-보정-의존-계약-소유자-결정-2026-11-25): CAL-B → RES-B → RES-C 한 방향 의존, 동결 지문·출처 검증, 실패 전파, 독립 판정 유지. |
| 보완 | CAL-B 지문 저장·검증, RES-C의 CAL-B 지문 일치 확인, RES-B 사용에 CAL-B 유효 요구, 동결 RES-B에 CAL-B 출처 기록, 동결 파일 덮어쓰기 방지, `export.dimensions` 추가. 알고리즘 변경 없음. |
| 검증 | 순수 파일 type-check 오류·경고 0, 순수 계산 점검 36/36 PASS, v1 지문 `b2cd7ba0367c680d`. 앱 의존 파일(G3)·fixture 생성기(G2) 컴파일 NOT VERIFIED. |
| G1 | 소스 수준 마감(컴파일러 검증 완료 아님). E4-d 수락 안 됨, 실험 합성기 제품 통합 NO-GO, 공개 Spectrum Export 차단. |

**다음 승인.** G2: 감시하는 엔진 패키지 빌드로 otf-dev 만들기, `otf-dev parity-fixtures` 1회, 색 표기·명시 범위·해시 확인.

## 2026-11-26 현행 인계 · SP-EXPORT-E4D-G1-CORRECTION

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다. 바로 아래 G1 인계에 이어진다.

| 대상 | 확인한 상태 |
| --- | --- |
| 소유자 결정 다섯 | (1) otf-TA 보존 + otf-PAR 추가, (2) 화소 지문 안정, (3) 별도 캡처 파일 유지, (4) 범위 추정 금지, (5) RES-B는 의존이 입증되지 않으면 독립. |
| 반영 | (1)–(4) 구현·문서화. 안정(지문)과 원본 판별을 따로 판정. 범위는 명시 선언만, 디코딩 420v 범위는 형식 속성으로 분리. |
| **멈춤** | (5) RES-B가 CAL-B 행렬을 실제로 사용한다(데이터 의존 입증). 규칙은 바꾸지 않았고 소유자 결정 대기. [기록](DECISIONS.md#2026-11-25-전체-preview-대-export-parity-1단계-설계제안-g0-승인-대기)의 G1 정정 항목. |
| 검증 | 순수 파일 type-check 오류·경고 0, 순수 계산 점검 33/33 PASS, v1 지문 `b2cd7ba0367c680d`. 앱 의존 파일·fixture 생성기 컴파일 NOT VERIFIED. G4/G5 실행기(첫 이상 자동 중단) 준비만. |
| 판단 | G1 완료 아님(5번 미결). E4-d 수락 안 됨, 실험 합성기 제품 통합 NO-GO, 공개 Spectrum Export 차단. |

**다음 승인.** RES-B/CAL-B 의존 방향((가) 의존 승인 / (나) 고정 변환 / (다) 톤 무관 비교), 그 뒤 G2.

## 2026-11-25 현행 인계 · SP-EXPORT-E4D-G1

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다.

| 대상 | 확인한 상태 |
| --- | --- |
| G0 | 승인(단계 묶음 승인 + 첫 이상 자동 중단, 2:1 시도·필수 아님, H 제외, 2단계 보류). |
| G1 | DEBUG 진단 구현 완료(소스 수준). 앱 새 파일 9개 + 엔진 개발 도구 fixture 생성기, 진입점 두 곳 수정. 제품 코드 변경 없음. |
| 정적 검증 | 순수 계산 파일 단독 type-check 오류·경고 0(하네스 수정 후). 앱 의존 파일과 fixture 생성기는 **컴파일 NOT VERIFIED**(G3·G2 필요). |
| 확인 필요 | otf-PAR(C–F 균일 배경), 코드 없는 구간 안정 규칙, 별도 캡처 파일, 범위 판독 규칙, RES-B의 CAL-B 의존. [기록](DECISIONS.md#2026-11-25-전체-preview-대-export-parity-1단계-설계제안-g0-승인-대기)의 G1 항목. |
| 판단 | E4-d 수락 안 됨, 실험 합성기 제품 통합 NO-GO, 공개 Spectrum Export 차단. |

**다음 승인.** 위 확인 항목과 G2(fixture 생성) 승인.

## 2026-11-25 현행 인계 · SP-EXPORT-E4D-FULL-PREVIEW-PARITY-DESIGN

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다. 바로 아래 D-041 인계에 이어진다(커밋하지 않은 변경 목록은 같고, 이번에 문서 둘만 고쳤다).

| 대상 | 확인한 상태 |
| --- | --- |
| 설계 | 전체 Preview 대 Export parity 1단계 최종 설계안(**제안, G0 승인 대기**): 실제 창 캡처, 고정 보정, 축소 모델의 결정적 선택, 사례마다 새 프로세스, M1–M6(M6 = 실제 여러 활성 층), D-041 적합성 C1–C7, 허용 오차 판 v1. [기록](DECISIONS.md#2026-11-25-전체-preview-대-export-parity-1단계-설계제안-g0-승인-대기) |
| 실행 | 구현·fixture 생성·빌드·실행 없음. 예상 앱 실행 26회(G4 4 + G5 22) + 실제 미디어 별도. |
| 판단 | E4-d 수락 안 됨, 실험 합성기 제품 통합 NO-GO, 공개 Spectrum Export 차단, O-04 열림. |
| G0 정리 | C5는 선언된 색 해석 전체(원색·전달 함수·행렬 계수·화소 범위)로 판정한다. 조건부 실패: CAL-B 실패 → CAL-V와 보정 의존 판정 INCONCLUSIVE, RES-B 미확립 → RES-C 충실도와 모든 충실도 INCONCLUSIVE, 다른 모델 대체·검증 데이터 재학습 없음, 전제가 살아 있는 원본 판별·Export 시각·Export 마스크·Export 끝 열·행·층 수 확인은 계속. M1–M6, C1–C7, v1 값, 26회 계획, 사례별 새 프로세스, 개인정보·자원 한도는 바뀌지 않았다. D-041 범위와 O-04는 그대로. |

**다음 승인.** G0: 설계와 허용 오차 판 v1, 승인 단위, 실제 미디어(H) 범위.

## 2026-11-25 현행 인계 · SP-EXPORT-E4D-COLOR-POLICY-DECISION

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다. 바로 아래 parity 재실행 인계에 이어진다(커밋하지 않은 변경 목록은 같고, 이번에 문서 둘만 고쳤다).

| 대상 | 확인한 상태 |
| --- | --- |
| 소유자 결정 | **[D-041](DECISIONS.md#17-영상-합성-렌더링-방향-소유자-결정-2026-11-25), Option B:** 영상 합성을 레인 수와 무관하게 통일하고, 실험 합성기 `fullRectangle` 동작을 목표 기준으로 한다. 표기 없는 SD 색의 여러 레인 쪽 해석과 축소 때 색차 재표본화를 받아들이고, 원본 색 메타데이터를 보존하며 BT.709를 강제하지 않는다. 기존 한 레인 프로젝트가 다르게 보일 수 있다. 영상 합성만 해당(정지 이미지·이미지 배경 Spectrum Export 제외). |
| 승인 범위 | 방향 승인뿐이다. 실험 합성기의 보통 제품 사용, 공개 Spectrum Export 차단 해제, 프로젝트 형식·제품 렌더링 코드 변경, 빌드·시험·커밋·push는 승인되지 않았다. |
| 채택 전 관문 | ① 전체 화면 Preview 대 Export 같은 프레임 비교(실제 영상 화소, Digital·Analog Spectrum, 자막) ② 원본 색 메타데이터·표기 없는 원본 해석의 원본 종류별 검증 ③ 메모리·취소·성능·장시간, non-DEBUG·Release ④ 엔진 회귀·앱 회귀 7묶음·실험 패키지 의존 시험 ⑤ 제품 통합 설계와 되돌림. 모두 미완료. [기록](DECISIONS.md#2026-11-25-영상-합성-렌더링-방향-결정option-b-sp-export-e4d-color-policy-decision) |
| 따로 미해결 | F1(두 합성기 공통의 재생 시작 프레임 1 미표시, 원인 UNKNOWN), S3, S6 화소 충실도, 사용자 안내 문구, 내보내기 색 처리·HDR 정책 전체(O-04). |
| 판단 | E4-d 수락 안 됨, 실험 합성기 제품 통합 NO-GO, 공개 Spectrum Export 차단. |

**다음 작업(제안).** 관문 ①: 전체 화면 Preview 대 Export 같은 프레임 비교를 DEBUG 진단으로 준비한다 — 창 캡처로 실제 Preview 영상 화소를 읽고, Analog Spectrum 층과 프레임 번호가 그려진 원본을 포함하며, builtin과 corrected를 같은 조건으로 비교한다. 구현·빌드·실행은 각각 소유자 승인 뒤에 한다.

## 2026-11-25 현행 인계 · SP-EXPORT-E4D-PARITY-RESUME

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다. 바로 아래 시작 비교 인계에 이어진다(커밋하지 않은 변경 목록은 같고, 이번에 문서 둘만 더 고쳤다).

| 대상 | 확인한 상태 |
| --- | --- |
| E4-d parity | 빌드 없이 START-COMPARISON-67 Debug 앱으로 각 1회. builtin 53/55(실패 2 = 확대 영상 끝 열·행 기준선 결함, 예상 밖 실패 0), corrected fullRectangle 56/56. |
| 시험 범위 | 멈춘 프리뷰의 Spectrum·자막 층 대 인코딩된 MP4, 그리고 내보낸 배경(끝 열·행 포함). 프리뷰 영상·창 전체·Analog Spectrum·원본 프레임 판별은 이 시험에 없다. |
| 판단 | 이 fixture·비교 대상에서 실험 합성기가 기준선 결함을 고치고 나머지 단정은 같았다. E4-d 수락 안 됨, 실험 합성기 제품 통합 NO-GO, 공개 Spectrum Export 차단, 색 정책 미정. F1·S3 따로 미해결. |
| 빌드 산출물 | 관리 산출물 약 16.75 GiB. 지운 것은 없다. |

**다음 승인(제안).** 가장 작은 다음 관문: 소유자의 색 정책 결정과 함께, 전체 화면 Preview 대 Export 프레임 비교(창 캡처 기반의 같은 프레임 비교, Analog 층 포함)를 DEBUG로 준비. 그 뒤 관련 엔진 회귀와 앱 회귀 7묶음. 범위는 소유자가 정한다.

## 2026-11-25 현행 인계 · SP-EXPORT-E4D-F1-START-COMPARISON

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다. 바로 아래 분류기 인계에 이어진다.

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects` @ `5809fce`(원격과 같음) 위의 **커밋하지 않은 변경**: `CompositorF1Classifier.swift`(새 파일), `CompositorPilotSelfTest.swift`(분류기 호출, 조건 A 모드 `-f1direct`), DECISIONS, 이 인계. 모두 DEBUG 진단이다. |
| 빌드 | 일반 Xcode Debug 빌드 PASS. 분류기·고친 시범·캡처 파일 컴파일, 경고 0. 컴파일러 최대 RSS 1226 MiB(조기 중지의 96%). non-DEBUG NOT RUN. |
| F1 시작 비교 | A1·A2(바로 시작), B1·B2(26 → 0), 각 1회: 네 사례 모두 창이 0 → 2, 프레임 1 미관찰(NOT OBSERVED WITH ADEQUATE EVIDENCE, 간격 15.6~17.8 ms). corrected는 두 조건 모두 프레임 1 요청 없음. 앞선 탐색에 달린 현상이 아니고 두 합성기 공통이다(이번 조건). 원인 UNKNOWN, 패널 증거 아님. |
| 판단 | 제안: F1을 공통 재생 시작 동작으로 따로 추적하고 E4-d parity(고친 시험)를 재개. E4-d 수락 안 됨, 실험 합성기 제품 통합 NO-GO, 공개 Spectrum Export 차단. S3는 따로 미해결. |
| Debug 앱 | `/Volumes/Data/ON-THE-FRAME-Builds/DerivedData/SpExportE4d-F1StartCompare-20261125-01/Build/Products/Debug/OnTheFrame.app` |
| 빌드 산출물 | 관리 산출물 약 16.75 GiB(조기 중지 19.25 GiB). 지운 것은 없다. |

**다음 승인(제안).** 이 변경의 커밋 여부, 고친 E4-d parity 시험(기본 55행·실험 합성기 56행 예상)과 앱 회귀의 감시 실행, 재생 시작 프레임 1 미표시를 제품 문제로 다룰지. 범위는 소유자가 정한다.

## 2026-11-25 현행 인계 · SP-EXPORT-E4D-F1-CLASSIFIER

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 상태를 다시 조회한다. 바로 아래 체크포인트 인계에 이어진다.

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects` @ `5809fce`(원격과 같음) 위의 **커밋하지 않은 변경**: `CompositorF1Classifier.swift`(새 파일, DEBUG), `CompositorPilotSelfTest.swift`(분류 호출), 이 인계와 DECISIONS. |
| 분류기 | 재생 −100 ms부터 보던 이전 분류가 재생 전 프레임 26을 "처음 ≥2"로 골랐다. 창을 `F1.clock` 표식(0 탐색 → 멈춤, 최대 재생 + 1 s)으로 정하도록 고쳤다. PASS 판정은 없다. |
| 오프라인 재생 | 분류기 파일만 `swiftc` 컴파일(오류·경고 0)해 저장된 두 캡처에 다시 돌렸다: 두 방식 모두 NOT OBSERVED WITH ADEQUATE EVIDENCE(독립 분석과 같음). 인공 경계 사례 13/13 기대와 같음. 첫 시도는 하네스 파일 이름 때문에 컴파일 실패. |
| 검증 경계 | 고친 `CompositorPilotSelfTest.swift`는 컴파일하지 않았다(앱 빌드 미승인). 새 창 캡처 없음. F1 열린 문제(원인 UNKNOWN). |
| 판단 | E4-d parity 수락 안 됨, 공개 Spectrum Export 차단, 실험 합성기 제품 통합 NO-GO. |

**다음 승인(제안).** 감시하는 Debug 빌드 1회로 고친 파일을 컴파일하고, 프레임 번호가 그려진 원본으로 A "프레임 0에서 바로 재생"과 B "26 → 0 → 재생"을 같은 조건으로 비교해 첫 표시 프레임 누락이 앞선 탐색에 달렸는지 본다. 범위·횟수는 소유자가 정한다.

## 2026-11-25 현행 인계 · SP-EXPORT-E4D-CHECKPOINT

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 브랜치·HEAD·원격 상태를 다시 조회한다. 바로 아래 두 인계(2026-11-24)는 같은 조사의 앞선 기록이다. **E4-d 완료 체크포인트가 아니다.**

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects`, `391436a` 위의 체크포인트 커밋(실험 합성기 조사·DEBUG 통합 시범·F1 창 캡처 증거). 정확한 SHA는 Git으로 조회한다. |
| 변경 파일 | 엔진: `ExperimentalCompositor.swift`, `ExportService.swift`(DEBUG 전용 Spectrum 내보내기의 선택 인자). 앱(DEBUG): `OnTheFrameApp.swift`(실행 인수), `SpectrumParitySelfTest.swift`, `CompositorPreviewDiagnostic.swift`, `CompositorPilotSelfTest.swift`, `CompositorWindowCapture.swift`. 엔진 시험 둘, 이 인계와 DECISIONS. 보통 프리뷰·내보내기·계획·`ProjectStore` 재생·탐색·프로젝트 형식·권한 변경 없음. |
| 빌드 | 일반 Xcode Debug 앱 빌드 PASS(바뀐 DEBUG 파일 경고 0, 컴파일러 최대 RSS 1227 MiB = 조기 중지의 96%). **non-DEBUG·Release 검증 NOT RUN.** 손으로 다시 만든 프런트엔드 타입 검사는 BNNS 모듈 오류로 막혀 그만두었다. |
| F1 | 실험 합성기의 프레임 1 요청 누락 다섯 번 관찰. 창 캡처(권한 요청 없이 `currentProcess`, builtin·corrected 각 1회): 두 방식 모두 창이 0 → 2로 바뀌었고(약 58 표본/s, 33 ms 넘는 빈틈 없음) 보통 길이의 프레임 1은 보이지 않았다. 표본 간격보다 짧은 표시는 배제 못 함. corrected만의 회귀는 확인 안 됨. 원인 UNKNOWN. 실제 패널 출력 증거 아님. |
| F1 진단 결함 | 앱 안의 자동 분류가 재생 전 프레임 26 때문에 INCONCLUSIVE라고 잘못 적었다. 결과는 원시 JSON을 따로 처리한 것이다. 자동 분류는 PASS가 아니며 DEBUG 전용 수정이 필요하다. |
| S5 · S6 · S3 · J | S5 시험한 DEBUG 장면에서 실험 합성기가 끝 열·행 덮음(기본 합성기는 아래 영상 노출), 사각형 밖 PASS. S6 여섯 표본 원본·시각 PASS, 화소 충실도 미해결. S3 #20 대 #5 미해결(32/32 재현 안 됨, 해결 아님). J 시험 범위 PASS. |
| 판단 | E4-d parity 수락 안 됨, 공개 Spectrum Export 차단, 보통 제품 합성기 변경 없음, 실험 합성기 제품 통합 NO-GO, 색 정책 미정, 최근 앱 회귀 미실행. |
| 사용 가능한 Debug 앱 | `/Volumes/Data/ON-THE-FRAME-Builds/DerivedData/SpExportE4d-F1NativeBuild-20261125-01/Build/Products/Debug/OnTheFrame.app`(이 체크포인트 소스). 이전 Debug 앱은 보존. |
| 빌드 산출물 | 관리 산출물 약 16.28 GiB(조기 중지 19.25 GiB, 상한 20 GiB). 지운 것은 없다. |

**열린 문제.** F1 프레임 1 미표시·요청 누락의 원인, 자동 분류 결함, S3, S6 화소 충실도, 색 정책, 확대 영상 끝 열·행 누락(기본 합성기), non-DEBUG 검증, E4-d parity·회귀 미실행, 컴파일러 RSS 여유(약 50 MiB), 그리고 아래 인계들의 열린 문제. 기록: [DECISIONS](DECISIONS.md#2026-11-24-실험-합성기-debug-통합-시범과-실행-결과sp-export-e4-d-미해결)의 2026-11-25 항목.

**다음 승인.** 소유자가 정한다: F1 자동 분류 수정(DEBUG 전용)과 반복 캡처 여부, 재생 시작 프레임 1 미표시를 제품 문제로 다룰지, non-DEBUG 컴파일 검증, 고친 parity 시험·앱 회귀 실행, 가장자리·색 정책.

## 2026-11-24 현행 인계 · SP-EXPORT-E4D-PILOT

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 브랜치·HEAD·원격 상태를 다시 조회한다. 바로 아래 SP-EXPORT-E4D-INVESTIGATION 인계는 같은 날 앞선 기록이다.

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects` @ `391436a` 위의 **커밋하지 않은 작업 트리 변경**. 이 인계와 [시범 기록](DECISIONS.md#2026-11-24-실험-합성기-debug-통합-시범과-실행-결과sp-export-e4-d-미해결)도 커밋되지 않았다. |
| 변경 파일 | 엔진: `ExperimentalCompositor.swift`(실험 합성기 선택 항목·진단 기록·DEBUG 계획 사본), `ExportService.swift`(DEBUG 전용 Spectrum 내보내기의 선택 인자 하나). 앱(DEBUG): `OnTheFrameApp.swift`(실행 인수), `SpectrumParitySelfTest.swift`, `CompositorPreviewDiagnostic.swift`, `CompositorPilotSelfTest.swift`. 엔진 시험: `CompositionEdgeCoverageTests.swift`, `ExperimentalCompositorEdgeModeTests.swift`. 보통 프리뷰·내보내기·계획·프로젝트 형식은 바뀌지 않았다. |
| 실험 합성기 | **제품 채택 NO-GO.** 통합 시범에서 확대 가장자리를 덮었고(S1·S2), 프리뷰와 내보내기가 맞았다(S1~S4). 보통 재생 흐름에서 재생 시작 프레임 1의 요청이 네 번 모두 오지 않았다(F1, 열린 문제). 화면 표시는 확인하지 않았다(창 캡처 검사 준비, 실행 안 함). DEBUG 전용이다. |
| S5 | **시험한 DEBUG 겹침 장면에서 확인.** 클립 ID로 고른 회색 클립이 계획의 맨 위 레이어이고 원본과 맞았다(81점). 프레임 25·50, 프리뷰·내보내기에서 실험 합성기는 끝 열·행 1492화소를 모두 덮었고 기본 합성기는 모두 아래 영상을 드러냈다(대조군). 사각형 밖 넘침 없음. 이전 실행의 S5 결과(위치 번호 결함)는 증거가 아니다. |
| S6 | 29.97 fps 원본의 프레임 4·5·6·89·90·91에서 Preview·Export 모두 정확한 원본 표본을 보였다(두 방식, 그려진 원본 번호로 판독). 표시 시각·디코딩 PTS는 정확히 k/30. 화소 충실도(99%) 차이는 남았고 표본 문제가 아니다(압축·렌더링 질문). |
| S3 프리뷰 | 작업 53에서 두 방식 모두 한 번씩, 프리뷰 비디오 출력이 표시 시각 정확히 5/30으로 otf-TA **#20**(기대 #5)을 내줬다. 수명 진단(빌드 1회, 두 방식 각 A·B 8회)에서는 **32/32 처음 받아들인 버퍼가 #5**였다. 탐색 직후 이전 프레임 버퍼(#0·#20)가 나왔지만 자기 원래 표시 시각을 달고 있어 거부됐다. "5/30이 붙은 #20"은 **재현되지 않음(미해결)**. 탐색 완료는 보지 못했다(UNKNOWN). 소유자 창 관찰: corrected A·B 멈춤 f=5 안정, builtin은 관찰 없음. 정확한 표시 시각은 원본 프레임 판별의 근거가 아니다. |
| E4-d parity | **수락되지 않음.** 마지막 실행은 52 PASS / 2 FAIL(54행). 고친 시험(55행, 실험 합성기 56행)은 실행하지 않았다. |
| 색 정책 | 미정. 비교 쪽: `/Volumes/Data/ON-THE-FRAME-Builds/Results/SpExportE4d-ColorReview-20261124-01/index.html` |
| 사용 가능한 Debug 앱 | `/Volumes/Data/ON-THE-FRAME-Builds/DerivedData/SpExportE4d-S5Validate-20261124-01/Build/Products/Debug/OnTheFrame.app`(수명 진단 모드 전 소스). 수명 진단 앱 `SpExportE4d-LifecycleValidate-20261124-01`(F1 창 캡처 전 소스). 그 전 앱 둘(`SpExportE4d-S5S6Validate-…`, `SpExportE4d-PilotValidate-…`)도 보존. |
| 빌드 산출물 | 관리 산출물 약 15.61 GiB(조기 중지 19.25 GiB, 상한 20 GiB). 지운 것은 없다. |

**열린 문제.** 확대 영상 끝 열·행 누락(공통 내보내기 결함), 실험 합성기의 재생 시작 프레임 요청 누락(네 번 관찰)과 실제 화면 표시, S3 프리뷰 프레임 불일치(원인 미확정), S6 화소 충실도 차이, 색 정책, E4-d parity·엔진·앱 회귀 미실행, 그리고 [이전 인계](#2026-11-24-현행-인계--sp-export-e4d-investigation)의 열린 문제.

**다음 승인.** F1 창 캡처(`-OTFCompositorPilot <builtin\|corrected>-f1capture`, 준비됨·실행 안 함): 빌드 1회, 두 방식 각 1회. 자기 창만 `SCShareableContent.currentProcess`로 잡고 화면 기록 권한을 요청하지 않는다. 각각 소유자가 범위를 정해 승인한다.

## 2026-11-24 현행 인계 · SP-EXPORT-E4D-INVESTIGATION

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 브랜치·HEAD·원격 상태를 다시 조회한다. 그 아래 이전 ‘현행’은 각 작성 시점 기준이다.

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects` @ `391436a` 위의 **커밋하지 않은 작업 트리 변경**. 커밋·push는 소유자 승인 뒤에만 한다. 이 인계와 [조사 기록](DECISIONS.md#2026-11-24-확대-영상-가장자리-결함-조사와-실험-합성기-관문sp-export-e4-d-미해결)도 커밋되지 않았다. |
| 변경 파일 | 앱(Debug 전용): `OnTheFrameApp.swift`(실행 인수 둘), `SpectrumParitySelfTest.swift`, `CompositorPreviewDiagnostic.swift`. 엔진: `ExperimentalCompositor.swift`(앱은 쓰지 않는 실험 합성기의 선택 항목·진단 기록). 엔진 시험: `CompositionEdgeCoverageTests.swift`, `ExperimentalCompositorEdgeModeTests.swift`. 계획·내보내기·`ProjectStore`·프로젝트 형식 변경 없음. |
| E4-d parity | **수락되지 않음.** 1회 실행 52 PASS / 2 FAIL(54행). 점 줄 단정은 시험 결함이라 고쳤으나 다시 실행하지 않았다. 기준 프레임 균일성 실패는 실제 출력 차이(아래 결함)다. 독립 배경 검사를 더했으나 실행하지 않았다(55행 예상). 앱 회귀 7묶음 미실행. |
| 공통 내보내기 결함 | **미해결.** 기본 합성기가 영상 층을 2배 넘게 확대하면 기대 사각형의 오른쪽 끝 열·아래 끝 행 1 px이 그려지지 않는다. E4-a·b·c의 MP4와 Spectrum 없는 자막 내보내기에도 있다. 1920×1080 원본을 제 크기로 쓰는 경우는 보이지 않았다. |
| 실험 합성기 | **제품 통합 NO-GO, 채택 미승인.** `fullRectangle` 모드는 엔진 시험에서 끝 열·행을 채웠다(5/5). 색·보간이 기본 합성기의 한 레인 결과와 다르고, 첫 재생 프레임의 표시가 실제 Preview에서 확인되지 않았다. |
| 색·보간 | **정책 없음.** 기본 합성기가 영상 레인 수(composition 구조)에 따라 같은 클립을 다르게 그린다. 실험 합성기는 두 레인 쪽에 가깝다. 소유자용 비교: `/Volumes/Data/ON-THE-FRAME-Builds/Results/SpExportE4d-ColorReview-20261124-01/index.html`. |
| 빌드·시험(2026-11-24) | Debug 앱 빌드 2회 성공(`SpExportE4d-Parity-20261124-01`, `SpExportE4d-RealPreview-20261124-01`, 컴파일러 최대 RSS 약 1232·1234 MiB), 엔진 전용 Debug 빌드 1회 성공(`SpExportE4d-CompositorGate-20261124-01`). 엔진 집중 시험: 제품 경로 가장자리 5개 중 3 FAIL(알려진 결함)·2 PASS, 실험 합성기 가장자리 5/5 PASS, 겹친 레인·빈 구간 시험 PASS(세 방식), SD 색 일치 시험 FAIL(예상된 차이). 실제 창 진단 3회(기본·이전 모드·고친 모드). 그 밖은 읽기 전용 메모리 측정이다. |
| 사용 가능한 Debug 앱 | `/Volumes/Data/ON-THE-FRAME-Builds/DerivedData/SpExportE4d-RealPreview-20261124-01/Build/Products/Debug/OnTheFrame.app`(현재 작업 트리와 같은 소스) |
| 빌드 산출물 | 마지막 실행 뒤 관리 산출물은 약 11.92 GiB(조기 중지 19.25 GiB). 이 조사에서 지운 것은 없다. |

**열린 문제.** 확대 영상 끝 열·행 누락의 처리 방향 미정, 실험 합성기 채택 미승인, 색·보간 정책 미승인, 헤드리스에서 재현되는 첫 재생 프레임 2 요청 누락과 실제 창에서의 표시 미확인, 보통 `ProjectStore` 재생 흐름에서의 실험 합성기 동작 미검증, Preview/Export의 전체 일치 미입증, 실험 SwiftPM 패키지 의존 시험(`CompositorEquivalenceTests`·S1b) 미실행, 소유자의 E4-a MP4 육안 확인 대기, 그리고 [이전 인계](#2026-11-23-현행-인계--sp-export-e4-checkpoint)의 열린 문제. 컴파일러 최대 RSS 여유는 약 46 MiB다.

**다음 승인.** 소유자가 정할 것: ① 가장자리 결함의 처리 방향(사용자 정의 합성기 / 원본 정규화 / 알려진 제한으로 기록), ② 색·보간 기준(한 레인 모습 유지 / 두 레인 쪽으로 통일 / 지금처럼 구조에 따라 다르게), ③ 실제 창에서 video output을 붙인 추가 진단 여부, ④ 고친 parity 시험의 재실행과 앱 회귀. 범위·빌드·시험은 소유자가 정해 승인한다.

## 2026-11-23 현행 인계 · SP-EXPORT-E4-CHECKPOINT

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 브랜치·HEAD·원격 상태를 다시 조회한다. 그 아래 이전 ‘현행’은 각 작성 시점 기준이다.

| 대상 | 확인한 상태 |
| --- | --- |
| 구현 체크포인트 | `feature/spectrum-effects`, 부모 `7f01bbe`. E4-a: DEBUG 전용 내부 진입점으로 Spectrum 프레임 공급기를 제품 쓰기 경로에 잇고 실제 H.264 MP4를 만들어 디코딩하는 엔진 시험 13개. E4-b: 그 경로의 DEBUG 전용 단계 시간 집계. E4-c: 최적화를 켠 DEBUG 엔진으로 한 번 측정(소스 변경 없음). 엔진 다섯 파일과 엔진 시험 세 파일. 프로젝트 형식·앱 소스 변경 없음. [결정 기록](DECISIONS.md#2026-11-23-debug-전용-spectrum-mp4-내보내기-연결과-단계-시간-계측sp-export-e4-abc). 이 인계를 담은 커밋이 체크포인트다. |
| 상태 | DEBUG 전용 제품 경로 Spectrum MP4 내보내기가 시험한 fixture 범위에서 검증됐다. E4 단계 전체가 끝난 것은 아니다. **공개 Spectrum Export는 계속 막혀 있다.** 128 MiB 예산과 30초·300초 시간 한도는 시험용 값이다. |
| 게시 | 커밋·push는 소유자 승인 뒤에만 한다. 실제 결과는 원격 조회로 확인한다. |
| 빌드·시험 | E4-b 외부 Debug `SpExportE4b-Profile-20261123-01`(exit 0, 컴파일러 최대 RSS 약 1231 MiB): 엔진 시험 한 실행 72/72(Spectrum MP4 13, E3 14, E2 21, E1 17, 자막 펌프 7), 일반 자체 검사 62/62, 이미지 내보내기 사전 차단 검사 4개, 이미지 내보내기 8/8, Spectrum overlay 65/65·playback 203/203·lifecycle 25/25 PASS. 공개 Spectrum 검사는 첫 실행 INCOMPLETE, 소유자가 따로 승인한 재실행에서 28개 PASS. E4-c 엔진만의 최적화 빌드 `SpExportE4c-Optimized-20261123-01`(`-O`, `-DDEBUG`, `-enable-testing` 확인): Spectrum MP4 13/13 PASS. E4-a의 이력(첫 실행 71 PASS·1 FAIL, 시험 기대값 정정 뒤 13/13)은 결정 기록에 있다. |
| 측정(한 번의 실행, 2초 fixture) | 최적화 없는 Debug: 내보내기 11.34·22.32·44.30·12.55초(Digital과 자막·Analog·두 층·옮긴 소스와 무음), 발자국 생성이 층·프레임당 약 296 ms. 최적화 켠 DEBUG 엔진: 0.63·1.27·1.75·0.69초, 발자국 생성 약 3.4 ms. Release 성능이 아니다. |
| 소유자 수동 확인 | **대기 중:** 내보낸 MP4의 육안 확인. 파일은 `/Volumes/Data/ON-THE-FRAME-Builds/Results/SpExportE4c-Optimized-20261123-01/work-spectrum/`의 `digital-subtitle/`, `analog/`, `two-layers-offset/`, `moved-silence-15/` 아래 `out.mp4`(같은 장면이 `SpExportE4b-Profile-20261123-01/`, `SpExportE4a-Tighten-20261123-01/`에도 있다). |
| Release 검증 | 없음(엔진 non-DEBUG 조건 타입 검사만). 내부 진입점은 Release에서 컴파일되지 않는다. |
| 사용 가능한 Debug 앱 | `/Volumes/Data/ON-THE-FRAME-Builds/DerivedData/SpExportE4b-Profile-20261123-01/Build/Products/Debug/OnTheFrame.app` |
| 빌드 산출물 | 이 조각 뒤 관리 산출물은 약 8.59 GiB(조기 중지 19.25 GiB)다. 이 조각에서 지운 것은 없다. E4-c의 설정 조회 때 `app/Engine/.swiftpm/configuration` 빈 폴더(Git이 무시하는 경로)와 시스템 임시 폴더의 작은 오류 결과 묶음 하나가 생겼고 그대로 두었다. 삭제·이동은 소유자가 경로별로 승인한 뒤에만 한다. |

**열린 문제.** 소유자의 MP4 육안 확인 대기, Preview와 내보낸 프레임의 직접 비교 미검증, 긴 내보내기·실제 미디어·실제 Release 성능 미검증, Instruments 누수 점검 대기, 제품 메모리 예산과 시간 한도 정책 미정, 이미지 배경 Spectrum 내보내기 범위 미승인, 공개 Spectrum 자체 검사의 시작 단계 무응답 1회(원인 불명, 재실행은 통과했으나 미해결), 최적화 없는 빌드에서의 실행 간 시간 차이와 CPU 시간이 벽시계의 약 2배였던 이유, 그리고 [이전 인계](#2026-11-23-현행-인계--sp-export-e3-checkpoint)의 열린 문제. 발자국 생성 코드의 좁은 최적화는 보류했다.

**다음 승인.** 후보는 Preview와 Export의 직접 비교 조각: 앱의 Preview가 실제로 올린 Spectrum 그림과 같은 프레임의 내보낸 화소를 비교한다. 앱의 DEBUG 자체 검사가 내부 내보내기 진입점을 부르게 되므로(지금은 앱에서 호출하는 곳이 없다) 범위와 경계는 소유자가 정해 승인한다. 그 밖에 긴 재료와 실제 미디어 측정, Release 측정 방법, 제품 예산·시간 한도·안내 글. v1.0 최종 수락 전에는 Instruments로 메모리 누수와 안정성을 점검한다.

## 2026-11-23 현행 인계 · SP-EXPORT-E3-CHECKPOINT

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 브랜치·HEAD·원격 상태를 다시 조회한다. 그 아래 이전 ‘현행’은 각 작성 시점 기준이다.

| 대상 | 확인한 상태 |
| --- | --- |
| 구현 체크포인트 | `feature/spectrum-effects`, 부모 `fab6674`. Spectrum 프레임 공급기의 발자국 메모리 예산(할당 전 검사, 층을 하나씩 처리)과 내보내기 자격 분류·한국어 안내 글(앱에 이어지지 않음). 엔진 세 파일과 엔진 시험 다섯 파일. 프로젝트 형식·앱 소스·쓰기 펌프 변경 없음. [결정 기록](DECISIONS.md#2026-11-23-spectrum-발자국-메모리-예산과-자격-분류sp-export-e3-엔진-전용). 이 인계를 담은 커밋이 체크포인트다. |
| 상태 | 내부 발자국 예산과 자격 판정 장치가 시험한 한도 안에서 검증됐다. **공개 Spectrum Export는 계속 막혀 있다.** 128 MiB는 시험용 값이며 제품 한도가 아니다. |
| 게시 | 커밋·push는 소유자 승인 뒤에만 한다. 실제 결과는 원격 조회로 확인한다. |
| 빌드·시험 | 외부 Debug `SpExportE3-Validate-20261123-01`(exit 0, 컴파일러 최대 RSS 약 1236 MiB): 엔진 시험 59/59(E3 14, E2 21, E1 17, 자막 펌프 7), 일반 자체 검사 62/62, 공개 Spectrum 검사 28개, 이미지 내보내기 사전 차단 검사 4개, 이미지 내보내기 8/8, Spectrum overlay 65/65·playback 203/203·lifecycle 25/25 PASS. |
| 소유자 수동 확인 | 이 조각에는 없다(사용자에게 보이는 변화 없음). |
| Release 검증 | 없음(엔진 non-DEBUG 조건 타입 검사만). |
| 사용 가능한 Debug 앱 | `/Volumes/Data/ON-THE-FRAME-Builds/DerivedData/SpExportE3-Validate-20261123-01/Build/Products/Debug/OnTheFrame.app` |
| 빌드 산출물 | 마지막 시험 뒤 관리 산출물은 17.50 GiB였다. 2026-11-23 소유자 승인(ARTIFACT-CLEANUP-16)으로 정확한 경로 28개를 지웠다: 보관된 옛 DerivedData 두 묶음, 대체된 활성 DerivedData 넷(`SpPublicOpenImport-Validate`·`SpPublicSelfTest-Validate`·`SpExportE1-Validate`·`SpExportE2-Validate`), 복사 방식 시험용 더미, 옛 Results의 컴파일러 모듈 캐시 열아홉, 검증된 tar와 해시가 같은 selftest-work 스냅샷 중복 사본 둘. 정리 뒤 관리 산출물은 13.20 GiB(조기 중지 19.25 GiB), 되찾은 물리 공간은 34.35 GiB다. 최신 Debug 앱과 엔진 객체(`SpExportE3-Validate-20261123-01`), `LaneZoom-Validate-20261123-01` DerivedData, 현재 타입 검사가 쓰는 모듈 캐시 셋, 시험 fixture, 모든 Results의 로그·시험 결과, 보관본의 `.meta`는 남겼다. 지운 DerivedData를 가리키는 이전 인계의 "사용 가능한 Debug 앱" 경로와 그 실행의 다시 실행용 스크립트는 더는 쓸 수 없다(기록으로만 남긴다). 같은 날 뒤이은 검토(ARTIFACT-REVIEW-17)에서 소유자 승인으로 정확한 경로 16개를 더 지웠다: 검증된 tar와 모든 파일의 해시가 같은 스냅샷 폴더 `sw-1121T080243`, 그리고 서로 같고 원본과 해시가 같은 시험 미디어 격리 사본 열여섯 묶음 가운데 열다섯(한 묶음 `Results/LaneZoom-Validate-20261123-01/edit/work`는 남김, 원본 미디어는 건드리지 않음). 그 뒤 관리 산출물은 7.00 GiB, 추가로 되찾은 물리 공간은 12.10 GiB다(미디어 사본은 복제본이어서 물리 회수는 작았다). 내부 디스크의 프로젝트 관련 항목은 조사만 했고 지운 것이 없다. 목록과 기록: `/Volumes/Data/ON-THE-FRAME-Builds/Results/Cleanup-Plan-20261123-01/`, `Internal-Mac-Inspection-20261123-01/`. 삭제·이동은 소유자가 경로별로 승인한 뒤에만 한다. |

**열린 문제.** 제품의 프레임 메모리 예산 값 미정, 넓게 칠하는 큰 발자국이 거부될 수 있음(유효한 모양의 호환 평가 필요), 장부 밖 할당(고정 캔버스 등)과 프로세스 전체 메모리는 묶이지 않음, 긴 내보내기의 메모리 안정성과 누수 미검증, 제품 시간 한도 정책 미정, 안내 글의 최종 표현과 앱 연결 미정, 그리고 [이전 인계](#2026-11-23-현행-인계--sp-export-e2-checkpoint)의 열린 문제.

**다음 승인.** 후보는 SP-EXPORT-E4: Debug 전용으로 공급기를 실제 쓰기 경로에 잇고 Spectrum이 든 MP4를 디코딩해 Preview와 비교, 취소와 기존 파일 보호, 긴 길이 자원 측정. 그 전에 소유자가 예산 값·시간 한도 정책·안내 글을 정한다. v1.0 최종 수락 전에는 Instruments로 메모리 누수와 안정성을 점검한다.

## 2026-11-23 현행 인계 · SP-EXPORT-E2-CHECKPOINT

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 브랜치·HEAD·원격 상태를 다시 조회한다. 그 아래 이전 ‘현행’은 각 작성 시점 기준이다.

| 대상 | 확인한 상태 |
| --- | --- |
| 구현 체크포인트 | `feature/spectrum-effects`, 부모 `b2dce60`. 일반 타임라인의 Spectrum 내보내기 프레임 공급기(엔진 내부)와, 쓰기 펌프가 프레임당 여러 발자국을 받도록 한 변경. 엔진 세 파일과 엔진 시험 여섯 파일. 프로젝트 형식·앱 소스·`ExportService` 변경 없음. [결정 기록](DECISIONS.md#2026-11-23-일반-타임라인-spectrum-내보내기-프레임-공급기sp-export-e2-엔진-전용). 이 인계를 담은 커밋이 체크포인트다. |
| 상태 | 공급기는 구현됐고 시험한 한도 안에서 실행 검증됐다. 자막 내보내기 쓰기 펌프는 인코딩된 MP4로 회귀 검증됐다. **공개 Spectrum Export는 계속 막혀 있다.** |
| 게시 | 커밋·push는 소유자 승인 뒤에만 한다. 실제 결과는 원격 조회로 확인한다. |
| 빌드·시험 | 외부 Debug `SpExportE2-Validate-20261123-01`(exit 0, 컴파일러 최대 RSS 약 1233 MiB): 엔진 시험 38/38(공급기 21, `SourceTimeOriginTests` 9, `WaveformPeaksTests` 8), 일반 자체 검사 62/62, 공개 Spectrum 검사 28개, 이미지 내보내기 사전 차단 검사 4개, Spectrum overlay 65/65·playback 203/203·lifecycle 25/25 PASS. 그 뒤 따로 실행: 이미지 내보내기 검사 8/8(빈 발자국 펌프), `SubtitlePumpExportTests` 7/7(자막 펌프, H.264 MP4를 디코딩해 확인). |
| 소유자 수동 확인 | 이 조각에는 없다(사용자에게 보이는 변화 없음). |
| Release 검증 | 없음(엔진 non-DEBUG 조건 타입 검사만). |
| 사용 가능한 Debug 앱 | `/Volumes/Data/ON-THE-FRAME-Builds/DerivedData/SpExportE2-Validate-20261123-01/Build/Products/Debug/OnTheFrame.app` |
| 빌드 산출물 | 관리 산출물은 마지막 시험 뒤 16.78 GiB였다(조기 중지 19.25 GiB). 다음 빌드들 전에 보관 이동을 검토한다. |

**열린 문제.** Spectrum이 든 MP4 출력과 인코딩 뒤 Preview/Export 일치 미검증, 여러 Spectrum 발자국의 실제 쓰기 미검증, 긴 내보내기의 속도·메모리 미측정, 내보내는 도중의 취소(펌프) 미검증, 기존 내부 Debug Spectrum 조각 미실행, 발자국 메모리가 한도에 묶이지 않음(다음 조각의 필수 작업), 제품 시간 한도 정책 미정, 실제 Release 구성 빌드 없음, SwiftPM 의존 엔진 시험 57개 미실행, 그리고 [이전 인계](#2026-11-23-현행-인계--sp-export-e1-checkpoint)의 열린 문제.

**다음 승인.** 후보는 SP-EXPORT-E3: 발자국 메모리 합계 예산과 할당 전 검사, 층을 하나씩 처리, 자격 미달 사유별 안내, 공개 연결을 위한 안전한 준비. 범위·빌드·시험은 소유자가 정해 승인한다. v1.0 최종 수락 전에는 실제 Mac에서의 메모리 누수·긴 길이 안정성 점검이 필요하다.

## 2026-11-23 현행 인계 · SP-EXPORT-E1-CHECKPOINT

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 브랜치·HEAD·원격 상태를 다시 조회한다. 그 아래 이전 ‘현행’은 각 작성 시점 기준이다.

| 대상 | 확인한 상태 |
| --- | --- |
| 구현 체크포인트 | `feature/spectrum-effects`, 부모 `c40ee4a`. Spectrum 분석과 파형이 재생과 같은 원본 시각 원점(기준 트랙 시작)을 쓰도록 맞춘 방어적 정렬. 엔진 두 파일과 새 엔진 시험 세 파일. 프로젝트 형식·렌더링·앱 소스 변경 없음. [결정 기록](DECISIONS.md#2026-11-23-spectrum파형-원본-시각-원점-정렬sp-export-e1-소유자-수동-44-pass). 이 인계를 담은 커밋이 체크포인트다. |
| 상태 | 구현됐고 시험한 범위 안에서 소유자가 수락했다. 실제로 0이 아닌 트랙 시작을 보고하는 미디어의 호환은 계속 OPEN이다. |
| 게시 | 커밋·push는 소유자 승인 뒤에만 한다. 실제 결과는 원격 조회로 확인한다. |
| 빌드·시험 | 외부 Debug `SpExportE1-Validate-20261123-01`(exit 0, 컴파일러 최대 RSS 약 1236 MiB): `SourceTimeOriginTests` 9/9, `WaveformPeaksTests` 8/8, Spectrum overlay 65/65·playback 203/203·lifecycle 25/25, 공개 Spectrum 검사 28개, 이미지 내보내기 사전 차단 검사 4개, 레인 확대 26/26, 타임라인 그리기 69/69 PASS. |
| 소유자 수동 확인(소유자 보고) | 2026-11-23, 지정 오디오의 격리 사본으로 4/4 PASS(재생, 스테레오 파형, Digital·Analog Spectrum, 자르기·나누기·옮기기). |
| Release 검증 | 없음(엔진 non-DEBUG 조건 타입 검사만). |
| 사용 가능한 Debug 앱 | `/Volumes/Data/ON-THE-FRAME-Builds/DerivedData/SpExportE1-Validate-20261123-01/Build/Products/Debug/OnTheFrame.app` |
| 빌드 산출물 | 관리 산출물은 마지막 시험 뒤 15.89 GiB였다(조기 중지 19.25 GiB). |

**열린 문제.** 0이 아닌 트랙 시작을 보고하는 실제 미디어 미검증(생성 파일 12개에서 재현되지 않음), MP3·VFR·다른 표본율·여는 방식 차이 미검증, SwiftPM 의존 엔진 시험 57개 미실행, `korean.copyPaste` 1회 실패의 원인 미상(뒤이은 두 실행은 13/13), 공개 Spectrum Export 미구현과 Preview/Export 일치 미완료, 그리고 [이전 인계](#2026-11-23-현행-인계--sp-public-checkpoint-19)의 열린 문제.

**다음 승인.** 후보는 일반 타임라인용 Spectrum Export 프레임 공급기(엔진, 공개 차단 유지)다. 범위·빌드·시험은 소유자가 정해 승인한다.

## 2026-11-23 현행 인계 · SP-PUBLIC-CHECKPOINT-19

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 브랜치·HEAD·원격 상태를 다시 조회한다. 그 아래 이전 ‘현행’은 각 작성 시점 기준이며, 바로 아래 두 인계(SP-PUBLIC-SELFTEST-ALIGN-17, SP-PUBLIC-UX-IMPLEMENT-04)의 "실행하지 않았다"·"소유자 수동 확인 없음"·일반 자체 검사 53/58은 이 인계로 대체된다.

| 대상 | 확인한 상태 |
| --- | --- |
| 구현 체크포인트 | `feature/spectrum-effects`, 부모 `5dae148`. 공개 Spectrum 만들기(오디오 클립 문맥 메뉴 + 클립 조정 패널, 같은 저장소 명령), 저장 형식 안내(형식 8·11), 내보내기 사전 차단, 프로젝트와 함께 연 미디어 처리, 오류 글 두 건, non-DEBUG 컴파일 수정, 시험. 엔진 변경은 이미지 읽기 실패의 지역화된 설명 한 곳이며 프로젝트 형식·렌더링 변경은 없다. 이 인계를 담은 커밋이 체크포인트다. |
| 게시 | 커밋·push는 소유자 승인 뒤에만 한다. 실제 결과는 원격 조회로 확인한다. |
| 빌드·시험 | 마지막 외부 Debug `SpPublicSelfTest-Validate-20261123-01`(exit 0, 컴파일러 최대 RSS 약 1237 MiB, 조기 중지 1280 MiB): 일반 자체 검사 62/62, Spectrum overlay 65/65·playback 203/203·lifecycle 25/25, 이미지 적격성 34/34·3/3, `OpenImportSelfTest` 검사 18개 PASS. 직전 빌드 `SpPublicOpenImport-Validate-20261123-01`(다시 실행하지 않음): `ProjectSelfTest` 36/36, `ImageRelinkSelfTest` 79/79, 공개 Spectrum 검사 28개, 이미지 프로젝트 내보내기 사전 차단 검사 4개 PASS. 소유자 수동 9/9 PASS(소유자 보고). 2026-11-23의 Debug 빌드는 시도 6회·성공 5회·자원 안전 중지 1회이며, 별도의 단독 코드 생성 시도 1회는 결론이 없었고 Debug 빌드로 세지 않는다. 자동·수동 구분과 범주는 [체크포인트 기록](DECISIONS.md#2026-11-23-공개-spectrum-ux-체크포인트소유자-수동-99-pass)에 있다. 체크포인트 작업 자체는 빌드·시험을 실행하지 않았다. |
| 소유자 승인(2026-11-23) | 공개 만들기와 두 입구·저장 형식 안내·내보내기 사전 차단, [함께 연 미디어](DECISIONS.md#2026-11-23-finder로-프로젝트와-미디어를-함께-열기소유자-승인), [알림 중 작업 대기열](DECISIONS.md#2026-11-23-알림-중-작업-대기열소유자-승인) |
| 사용 가능한 Debug 앱 | `/Volumes/Data/ON-THE-FRAME-Builds/DerivedData/SpPublicSelfTest-Validate-20261123-01/Build/Products/Debug/OnTheFrame.app` |
| 빌드 산출물 | 2026-11-23에 대체된 DerivedData 아홉 개를 삭제 없이 `/Volumes/Data/ON-THE-FRAME-Archives/derived-data-archive-20261123T064711Z`로 옮겼다(`.meta`에 원래 경로·복원 방법). 관리 산출물은 마지막 빌드·시험 뒤 14.91 GiB였다(조기 중지 19.25 GiB). 옮겨진 `DefaultLanes-Validate-20261122-01`을 가리키는 이전 타입 검사 인수 파일은 복원 전에는 그대로 다시 쓰지 않는다. Results의 보관 후보 목록은 `Results/SpPublicSelfTest-Validate-20261123-01/archive-manifest.txt`에 있고 옮기지 않았다. |

**열린 문제.** 공개 Spectrum Export 미구현과 Preview/Export 일치 미완료, 기준 트랙 시작 오프셋(OPEN), 실제 Release 구성 빌드를 하지 않음(non-DEBUG 조건 타입 검사만), Spectrum 진단 대상 컴파일 자원 문제로 `SpectrumLaneSelfTest` 97개를 컴파일·실행하지 못함(형식 기대값 정정은 구문 검사만), `SpectrumNumericScrubSelfTest` 미실행(진입점 없음), 저장 실패·내용 검증 실패 알림의 원시 오류 표기, 컴파일러 최대 RSS 여유 약 40 MiB, Softness v1.1 유보, 그리고 [이전 인계](#2026-11-23-현행-인계--lane-zoom-checkpoint-01)의 열린 문제.

**다음 승인.** 다음 구현·빌드·시험은 소유자가 범위를 정해 승인한다. 후보는 공개 Spectrum Export(내부 Debug Export 조각을 공개 경로로 잇기, Preview/Export 일치 확인, 사전 차단 해제 조건)다. 실제 Release 구성 빌드와 Results 보관 이동은 별도 승인이 필요하다.

## 2026-11-23 현행 인계 · SP-PUBLIC-SELFTEST-ALIGN-17

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 브랜치·HEAD·원격 상태를 다시 조회한다. 그 아래 이전 ‘현행’은 각 작성 시점 기준이며, 바로 아래 SP-PUBLIC-UX-IMPLEMENT-04 인계의 "빌드·실행 시험 하지 않았다"는 그 뒤 이 인계의 내용으로 이어진다.

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects` @ `5dae148` 위의 **커밋하지 않은 작업 트리 변경**(작성 시점에 수정 20개, 새 파일 6개). 커밋·push는 소유자 승인 뒤에만 한다. |
| 구현 | 공개 Spectrum 만들기(문맥 메뉴 + 클립 조정 패널), 저장 형식 안내(형식 8·11), 내보내기 사전 차단, 프로젝트와 함께 연 미디어 처리, 오류 글 두 건, non-DEBUG 컴파일 수정. [구현 결정](DECISIONS.md#2026-11-23-공개-spectrum-만들기저장-형식-안내내보내기-사전-차단) · [검증과 회귀 수정](DECISIONS.md#2026-11-23-공개-spectrum-실행-검증과-회귀-수정) |
| 소유자 승인(2026-11-23) | 공개 만들기와 두 입구, 저장 형식 안내, 내보내기 사전 차단, [함께 연 미디어](DECISIONS.md#2026-11-23-finder로-프로젝트와-미디어를-함께-열기소유자-승인), [알림 중 작업 대기열](DECISIONS.md#2026-11-23-알림-중-작업-대기열소유자-승인) |
| 타입 검사 | Debug 조건 오류 0, non-DEBUG 조건(Debug에서 얻은 설정) 오류 0. 실제 Release 구성 빌드가 아니다. |
| Debug 빌드 | 외부 단일 작업 빌드 5회(1회 안전 중지, 4회 성공). 최신 사용 가능 앱: `/Volumes/Data/ON-THE-FRAME-Builds/DerivedData/SpPublicOpenImport-Validate-20261123-01/Build/Products/Debug/OnTheFrame.app`. 그 뒤에 바꾼 것은 일반 자체 검사의 시험 파일 둘뿐이라 이 앱의 제품 코드는 현재 소스와 같다. |
| 자동 시험 | 공개 Spectrum 28 + 이미지 사전 차단 4, `ProjectSelfTest` 36, `ImageRelinkSelfTest` 79, `OpenImportSelfTest` 19, Spectrum overlay 65·playback 203·lifecycle 25, 타임라인 묶음 — 모두 PASS(빌드별 구분은 결정 기록의 표). 일반 자체 검사는 53/58. |
| 소유자 수동 확인 | **없음.** |
| Release 검증 | **없음.** |

**열린 문제.** 일반 자체 검사를 승인된 대기열 계약에 맞췄으나(62줄 기대) 빌드·실행하지 않음 — 그 묶음의 내보내기 취소·시간 기준이 다른 원본·차례 실행 검사는 2026-10-11 뒤 실제로 확인된 적이 없다. `SpectrumLaneSelfTest` 97개(진단 대상 컴파일 차단)와 `SpectrumNumericScrubSelfTest`(진입점 없음) 미실행. 컴파일러 최대 RSS 약 1233~1242 MiB로 조기 중지 1280 MiB까지 여유 약 40 MiB. 관리 산출물 약 17.2 GiB(조기 중지 19.25 GiB) — 보관 후보 목록은 `Results/SpPublicSelfTest-Validate-20261123-01/archive-manifest.txt`에 있고 옮긴 것은 없다. 저장 실패·내용 검증 실패 알림의 원시 오류 표기. 공개 Spectrum Export 미구현, Preview/Export 일치·기준 트랙 시작 오프셋 OPEN, Softness v1.1 유보. 그리고 [이전 인계](#2026-11-23-현행-인계--lane-zoom-checkpoint-01)의 열린 문제.

**다음 승인.** ① 소유자 수동 확인(두 입구로 만들기, 소스·모양·시간 편집, 저장 형식 안내의 취소와 저장, 다시 열기, 내보내기 단추와 ⌘E의 알림, 프리뷰). ② 감독 Debug 빌드 1회와 집중 시험(일반 자체 검사, Spectrum overlay·playback·lifecycle, 이미지 적격성). ③ 빌드 산출물 보관 이동. ④ 체크포인트 커밋. ⑤ 실제 Release 구성 빌드. 범위와 순서는 소유자가 정한다.

## 2026-11-23 현행 인계 · SP-PUBLIC-UX-IMPLEMENT-04

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 브랜치·HEAD·원격 상태를 다시 조회한다. 그 아래 이전 ‘현행’은 각 작성 날짜 기준이다.

| 대상 | 확인한 상태 |
| --- | --- |
| 작업 상태 | `feature/spectrum-effects` @ `5dae148` 위의 **커밋하지 않은 작업 트리 변경**이다. 커밋·push는 소유자 승인 뒤에만 한다. |
| 소스 구현 | Spectrum 만들기 공개(오디오 클립 문맥 메뉴 + 클립 조정 패널 단추, 같은 `addSpectrum`), 형식 8·11로 처음 올리는 저장 앞의 확인, Spectrum 항목이 있는 프로젝트의 내보내기 사전 차단, non-DEBUG 컴파일 수정(`AlertPresenter.cancelCurrent`). 엔진·프로젝트 형식·렌더링 변경 없음. [결정](DECISIONS.md#2026-11-23-공개-spectrum-만들기저장-형식-안내내보내기-사전-차단) |
| 타입 검사 | 단일 `swift-frontend -typecheck`(RSS 최대 약 453 MiB, 조기 중지 1280 MiB). Debug 조건 오류 0, non-DEBUG 조건(앱 소스 71개 전체) 오류 0. non-DEBUG 검사는 Debug에서 얻은 설정을 쓴 것이며 **실제 Release 빌드가 아니다.** 증거 `/Volumes/Data/ON-THE-FRAME-Builds/Results/SpPublicUX-Typecheck-20261123-01/`. |
| 빌드·실행 시험 | **하지 않았다.** `SpectrumPublicSelfTest`(만들기·소스·모양·시작/길이·삭제·저장/다시 열기·소스 없음, 내보내기 사전 차단, 저장 형식 안내, 낡은 확인 닫기)는 준비만 됐다. |
| 소유자 수동 확인 | **없음.** |

**열린 문제.** 실행 검증 전체, 실제 Release 구성 빌드, 이미지 프로젝트의 내보내기 사전 차단 실행 확인, Spectrum 진단 대상 컴파일 차단(2026-10-31 [IMG-BUILD-02](diagnostics/IMG-BUILD-02-MEMBERSHIP-RECOVERY.md))으로 `SpectrumLaneSelfTest` 실행 불가(형식 기대값 여덟 곳은 11로 정정했으나 실행·타입 검사 못 함), 저장 흐름을 거치는 이전 검사 두 곳(`ProjectSelfTest`, `SpectrumNumericScrubSelfTest`)을 새 안내에 맞췄으나 미실행, 공개 Spectrum Export·Preview/Export 일치 미완료, [README.md](../README.md)·[PRODUCT.md](PRODUCT.md)의 "만들기는 Debug 전용" 문장은 이번 범위 밖이라 그대로임, 그리고 [이전 인계](#2026-11-23-현행-인계--lane-zoom-checkpoint-01)의 열린 문제.

**다음 승인.** 소유자가 감독하는 외부 Debug 빌드 1회와 집중 회귀(`spectrum-public-test`, Spectrum 엔진 XCTest, 기존 Preview·프로젝트·타임라인 묶음), 그 뒤 소유자 수동 확인. 실제 Release 빌드는 별도 승인이 필요하다.

## 2026-11-23 현행 인계 · LANE-ZOOM-CHECKPOINT-01

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 브랜치·HEAD·원격 상태를 다시 조회한다. 그 아래 이전 ‘현행’은 각 작성 날짜 기준이다.

| 대상 | 확인한 상태 |
| --- | --- |
| 구현 체크포인트 | `feature/spectrum-effects`, 부모 `d21ab4f`. 새 프로젝트의 여섯 레인 처음 맞춤(Auto Fit, 타임라인 패널 자동 높이 한도 55%, 레인 배율 0.7…1), 왼쪽 레인 머리 패널의 선택에 따른 세로 확대(선택 없음 = 모든 레인, 레인 = 그 레인, 클립 = 그 클립의 레인, 배율 0.7~3.0, 단계 1.25), ⌥⌘= / ⌥⌘− 단축키, 모두 맞춤, 시험. 레인 높이는 화면 상태다(저장·실행 취소 없음, 새 프로젝트·열기 때 자동 맞춤). 엔진·프로젝트 형식 변경 없음. 이 인계를 담은 커밋이 체크포인트다. |
| 게시 | 커밋·push는 소유자 승인 뒤에만 한다. 실제 결과는 원격 조회로 확인한다. |
| 빌드·시험 | 검증 빌드 `LaneZoom-Validate-20261123-01`: 323/323 PASS(LaneZoomSelfTest 26, 이전 회귀 아홉 묶음 278, LayoutSelfTest 19). 컴파일 오류·새 경고 없음, 컴파일러 최대 RSS 1232 MiB(조기 중지 1280 MiB). 소유자 수동 7/7 PASS(처음 맞춤, 왼쪽 조작, 전체 확대, 레인 확대, 단축키, 창 크기·나눔선, 확대 뒤 편집). 자동·수동 구분과 구현값은 [체크포인트 기록](DECISIONS.md#2026-11-23-레인-세로-맞춤과-확대-체크포인트)에 있다. 체크포인트 작업 자체는 빌드·시험을 실행하지 않았다. |

**열린 문제.** 세로 확대 높이를 저장하지 않음, ⌥⌘= / ⌥⌘−가 켜 둔 macOS 손쉬운 사용 확대/축소 단축키와 겹칠 수 있음, 레인 머리 폭 112 pt 때문에 작은 확대 조작, 창 크기 경계에서 자동 배치가 한 번에 바뀜, 여러 화면 크기의 정량 확인 없음, 검증 범위 밖 회귀 묶음(copypaste·GestureGuard·SpectrumLane·EditFix·Shortcut 등) 미실행, 빌드 메모리 여유 부족, 그리고 [이전 인계](#2026-11-22-현행-인계--timeline-structure-checkpoint-01)의 열린 문제(기준 트랙 시작 오프셋 OPEN, 공개 Spectrum Export·Preview/Export 일치 미완료, Softness v1.1 유보 포함). 이전 인계의 "Auto Fit·세로 확대 미구현"은 이 체크포인트로 대체된다.

**다음 승인.** 다음 우선순위(미구현, 범위·빌드·시험은 소유자가 정해 승인): ① 타임라인 자막 클립 안 글자 표시 개선(작은 읽기 전용 화면 범위), ② v1.0에 꼭 필요한 통합 — 공개 Spectrum 생성과 Export, 자막·오디오 구성, Preview/Export의 시각·화면 일치, ③ 최종 내보내기 수락 전에 미디어 기준 트랙 시작 오프셋 정렬 해결. After Effects 방식의 Composition 확장과 전환 효과는 이 범위가 아니다.

## 2026-11-22 현행 인계 · TIMELINE-STRUCTURE-CHECKPOINT-01

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 브랜치·HEAD·원격 상태를 다시 조회한다. 그 아래 이전 ‘현행’은 각 작성 날짜 기준이다.

| 대상 | 확인한 상태 |
| --- | --- |
| 구현 체크포인트 | `feature/spectrum-effects`, 부모 `ad4d330`. 새 프로젝트의 기본 여섯 레인(V3·V2·V1·A1·A2·A3, 형식 변경 없음, 기존 파일은 저장된 배치 그대로), 세로 스크롤 때 레인 머리 잘라내기, 고정 시간 눈금자, 시험. 이 인계를 담은 커밋이 체크포인트다. |
| 게시 | 커밋·push는 소유자 승인 뒤에만 한다. 실제 결과는 원격 조회로 확인한다. |
| 빌드·시험 | 최종 검증 빌드 `StickyRuler-Final-Validate-20261122-01`: 아홉 묶음 278/278 PASS(StickyRuler 19, LaneHeaderClip 23, Lane 18, MultiLane 25, Timeline-draw 69, Tool 32, DefaultLanes 10, 여섯 레인 하네스 19, 편집·파형 하네스 63). 앞선 `StickyRuler-Validate-20261122-01`의 276/278과 `LaneScrollClip-Validate-20261122-01`의 MultiLane 23/25는 시험 쪽 가정(가로 스크롤 범위 0, 화면 밖 줄의 문맥 메뉴)에서 나왔고 제품 결함으로 판정하지 않았다. 소유자 수동: 레인 머리 겹침 없음, 세로 스크롤 중 눈금자 고정, 가로 정렬, 탐색·Shift 스냅, 재생 중 화면 안정성 PASS. 자동·수동 구분은 [체크포인트 기록](DECISIONS.md#2026-11-22-타임라인-구조-체크포인트)에 있다. 체크포인트 작업 자체는 빌드·시험을 실행하지 않았다. |
| 빌드 산출물 | 2026-11-22에 이전 DerivedData 14개와 FX02C Results 8개를 삭제 없이 `/Volumes/Data/ON-THE-FRAME-Archives/`의 `derived-data-archive-20261122T134449Z`, `results-archive-20261122T135016Z`로 옮겼다(각 `.meta`에 원래 경로·복원 방법). 옮겨진 실행의 스크립트와 하네스는 옛 경로를 가리키므로 의존성을 확인하지 않고 다시 쓰지 않는다. |

**열린 문제.** 처음 여섯 레인 Auto Fit과 레인별 세로 확대 미구현, 기존 저장 프로젝트에 예비 레인을 자동으로 더하지 않음, 최종 검증 범위 밖의 이전 Debug 회귀 묶음(copypaste·GestureGuard·SpectrumLane·EditFix 등) 미실행, 빌드 메모리 여유 부족(컴파일러 최대 RSS 약 1231 MiB, 조기 중지 1280 MiB), 그리고 [이전 인계](#2026-11-22-현행-인계--waveform-checkpoint-01)의 열린 문제(기준 트랙 시작 오프셋, Spectrum·내보내기·재생 시각 항목 포함).

**다음 승인.** 다음 단계는 소유자가 승인한 방향의 타임라인 세로 맞춤·확대다(미구현, 범위·빌드·시험은 소유자가 정해 승인): 처음 영역에 여섯 레인 맞춤, 읽을 수 있는 최소 높이, 작은 창의 세로 스크롤, 왼쪽 레인 머리 패널의 세로 확대 조작, 선택 없음 = 모든 레인·레인 선택 = 그 레인·클립 선택 = 그 클립의 레인, 전체 확대의 상대 높이 유지, 단축키와 조작의 같은 구현, 수동 확대 우선과 명시적 맞춤/되돌리기, 파형·잘라내기·눈금자·스냅·누름 판정·시간 유지. 전체 목록은 [체크포인트 기록](DECISIONS.md#2026-11-22-타임라인-구조-체크포인트)에 있다.

## 2026-11-22 현행 인계 · WAVEFORM-CHECKPOINT-01

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 브랜치·HEAD·원격 상태를 다시 조회한다. 그 아래 이전 ‘현행’은 각 작성 날짜 기준이다.

| 대상 | 확인한 상태 |
| --- | --- |
| 구현 체크포인트 | `feature/spectrum-effects`, 부모 `35bef1a`. 타임라인 오디오 클립의 실제 PCM 스테레오 파형(위 L·아래 R), 메모리 전용 캐시·배경 분석·취소, 오디오 레인 64 pt, 시험. 이 인계를 담은 커밋이 체크포인트다. |
| 게시 | 커밋·push는 소유자 승인 뒤에만 한다. 실제 결과는 원격 조회로 확인한다. |
| 빌드·시험 | 첫 빌드 `Waveform-Validate-20261122-01`은 부분 다시 그리기 충돌·블록 정렬·중복 출력을 드러냈다(고침). 검증 빌드 `Waveform-Validate-20261122-02`: Waveform 8/8, Spectrum 28/28, 타임라인 57/57, 엔진 3/3, 그리기 회귀 3/3, Lane 18/18, Tool 32/32, Timeline-draw 69/69. 소유자 수동 6/6 PASS. 자동·수동 구분은 [체크포인트 기록](DECISIONS.md#2026-11-22-타임라인-스테레오-파형-체크포인트)에 있다. 체크포인트 작업 자체는 빌드·시험을 실행하지 않았다. |

**열린 문제.** 기준 트랙 시작 오프셋(재생·Spectrum·파형 어긋남 가능), 재생 중 파형 다시 그리기 비용 미측정, 빌드 메모리 여유 부족, 3채널 이상 파형 미지원, 그리고 [이전 인계](#2026-11-22-현행-인계--timeline-checkpoint-01)의 열린 문제.

**다음 승인.** 자막 클립 글자 표시 등 다음 구현·빌드·시험은 소유자가 범위를 정해 승인한다.

## 2026-11-22 현행 인계 · TIMELINE-CHECKPOINT-01

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 브랜치·HEAD·원격 상태를 다시 조회한다. 그 아래 이전 ‘현행’은 각 작성 날짜 기준이다.

| 대상 | 확인한 상태 |
| --- | --- |
| 구현 체크포인트 | `feature/spectrum-effects`, 부모 `a7ed82d`. 스냅 켜기/끄기·트림 스냅·Shift 재생 헤드 스냅과 경계 ▼/▲ 표시, 같은 레인 덮어쓰기 붙여넣기, 빈 레인 장식 제거, Hue 검증 시험. 이 인계를 담은 커밋이 체크포인트다. |
| 게시 | 커밋·push는 소유자 승인 뒤에만 한다. 실제 결과는 원격 조회로 확인한다. |
| 빌드·시험 | 외부 Debug `HueUI-Validate-20261122-03`: Spectrum XCTest 28/28, 타임라인 하네스 51/51(편집 48행 모두 실행). 소유자 수동 6/6 PASS. 자동·수동 구분은 [체크포인트 기록](DECISIONS.md#2026-11-22-타임라인-스냅덮어쓰기-붙여넣기화면-정리-체크포인트)에 있다. 체크포인트 작업 자체는 빌드·시험을 실행하지 않았다. |

**열린 문제.** Digital Hue 저진폭 점(OPEN, 0높이 모양은 SPECTRUM-ZERO-01 유지), 원본 없음 경고 실행 미확인, `SubtitleSelfTest` 결과 없음, 기존 컴파일러 경고 4개와 빌드 메모리 여유 부족, 빠른 Pause → Play 공백, 간헐적 MP4 프레임 지연, Native Inspector 7 FAIL / 4 SKIP, 내부 Undo/Redo Seek 지연, 공개 Spectrum Export 미완료, Softness v1.1 유보.

**다음 승인.** 오디오 파형 표시 등 다음 구현·빌드·시험은 소유자가 범위를 정해 승인한다.

## 2026-11-22 현행 인계 · FX02C-PAUSE-CHECKPOINT-01

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 브랜치·HEAD·원격 상태를 다시 조회한다. 그 아래 2026-11-21 이하의 ‘현행’은 각 작성 날짜 기준이다.

| 대상 | 확인한 상태 |
| --- | --- |
| 구현 체크포인트 | `feature/spectrum-effects` @ `15f2b694eabf0de30b4e238ecf792f42e6f8a612`(부모 `23c2a98`). 이미지 기반 재생 안정화, 수동 Pause 유지, 회귀 검사. 이 인계를 담은 문서 커밋이 그 위에 온다. |
| 게시 | 소유자가 `origin/feature/spectrum-effects` fast-forward push를 승인했다(FX02C-PAUSE-CHECKPOINT-01). 실제 결과는 그 작업 보고와 원격 조회로 확인한다. |
| 빌드·시험 | 마지막 빌드는 외부 Debug `FX02C-PauseValidate-20261122-01`. 자동 검증과 소유자 수동 결과는 [체크포인트 기록](DECISIONS.md#2026-11-22-fx-02c-이미지-기반-재생과-수동-pause-안정화-체크포인트)에 있다. 체크포인트 작업 자체는 빌드·시험을 실행하지 않았다. |

**열린 문제.** 빠른 Pause → Play 자동 측정 약 78 ms 공백, 간헐적 MP4 프레임 지연(과거 1회, 원인 미상), 시험하지 않은 이미지·영상 조건, Digital Hue 저진폭 점, Native Inspector 7 FAIL / 4 SKIP, 내부 Undo/Redo Seek 지연, 기본(공개) Spectrum Export 미완료, Softness v1.1 유보.

**다음 승인.** 다음 구현·빌드·시험은 소유자가 범위를 정해 승인한다.

## 2026-11-21 현행 인계 · FX02C-CHECKPOINT-01

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 브랜치·HEAD·원격 상태를 다시 조회한다. 그 아래 2026-11-20 이하의 ‘현행’은 각 작성 날짜 기준이다.

| 대상 | 확인한 상태 |
| --- | --- |
| 구현 체크포인트 | `feature/spectrum-effects` @ `7c4c7bbf8dbb395916015df9aa0afb7f689f6ffe`(부모 `3af76fc`). FX-02C 재생 안정화 코드와 회귀 검사 9개 파일. 이 인계를 담은 문서·빌드 위치 정책 커밋이 그 위에 온다. |
| 게시 | 소유자가 두 커밋의 `origin/feature/spectrum-effects` fast-forward push를 승인했다(FX02C-CHECKPOINT-01). 실제 게시 결과는 그 작업 보고와 원격 조회로 확인한다. |
| 빌드·시험 | 마지막 빌드는 외부 Debug `FX02C-EditListCadence-20261121-01`(소유자 감독 1회). Claude Code 자동 검증 79/79·실제 MP4 16/16 PASS, 빈 Spectrum tick 0/5023. 체크포인트 작업 자체는 빌드·시험을 실행하지 않았다. |

**수락 범위.** 소유자가 같은 빌드에서 실제 MP4로 0초 시작, 8·16·24·32초 구간, 33.4초·66.8초 반복 프레임, 자연 종료, Pause·Seek를 **PASS**로 확인했다. 이미지 없는 영상 기반 프로젝트와 시험한 MP4 한 종류(29.97 fps, 단일 1배속 편집 목록)에 한한다. [수락 기록](DECISIONS.md#2026-11-21-fx-02c-재생-안정화-실제-mp4-수락)

**열린 문제.** 이미지 기반 Spectrum 재생 깜박임, 다른 영상 형식(여러·앞쪽 자르기 편집 목록, VFR, 24/25 fps)의 반복 프레임 처리, Native Inspector 7 FAIL / 4 SKIP, 내부 Undo/Redo Seek 지연, 기본(공개) Spectrum Export 미완료, Softness v1.1 유보, 새로 관찰한 [Digital Hue 저진폭 점](DECISIONS.md#2026-11-21-digital-spectrum-hue-보간의-저진폭-점open)(유보한 시각 품질, 재생 깜박임·Softness와 별개). 장시간·다른 하드웨어·화면 주사율은 미검증이다.

**빌드 위치.** 새 빌드는 `/Volumes/Data/ON-THE-FRAME-Builds/DerivedData/<작업별 이름>`과 `Results/<작업별 이름>`, 보관본은 `/Volumes/Data/ON-THE-FRAME-Archives/`다. `app/scripts/derived-data.sh`는 볼륨이 없거나 쓸 수 없으면 내부 디스크로 대체하지 않고 멈춘다. [정책](DECISIONS.md#2026-11-21-빌드-산출물을-외부-apfs-볼륨으로) 아래 이전 인계의 내부 DerivedData 경로는 당시 기록이다.

**다음 승인.** 다음 구현·빌드·시험은 소유자가 범위를 정해 승인한다.

## 2026-11-20 현행 인계 · SOFTNESS-V11-DEFERRAL

아래는 이 문서를 작성한 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 브랜치와 HEAD를 다시 조회한다. 그 아래 2026-11-18 이하의 ‘현행’은 각 작성 날짜 기준이다.

| 대상 | 확인한 상태 |
| --- | --- |
| 기술 체크포인트 | `feature/spectrum-effects` @ `f208e2ced260555c74083df9019d2769cdbafb8b`(부모 `871ff58`). Softness Preview pilot, 요청 시간 계측, Digital Feather 최적화 A, oracle 시험과 관련 엔진·앱 변경, 컴파일러 동시성 정의 문서를 담았다. |
| 게시 | 소유자가 `origin/feature/spectrum-effects`로 push와 upstream 설정을 보고했다. 로컬 추적 참조도 같은 커밋을 가리키지만, fetch 없이 본 로컬 참조는 실시간 원격 상태의 독립 확인이 아니다. |
| 빌드·시험 | **컴파일·시험하지 않았다.** 보고된 마지막 guard 적용 빌드 시도(STAGE1-BUILD-01)는 Engine 컴파일 전에 중지됐고 XCTest는 0개 실행됐다. 빌드·시험은 [실행 승인과 자원 안전](../app/README.md#현재-실행-승인과-자원-안전)과 별도 실행 승인이 있을 때만 한다. |

**Softness v1.1 유보.** 소유자 결정(2026-11-20 KST)으로 Softness 완성은 v1.1 목표이며 v1.0 기능 수락에서 빠진다. 기존 소스·시험·보존 원본·진단 증거는 유지한다. [유보 결정](DECISIONS.md#2026-11-20-spectrum-softness-v11-유보)

**렌더와 저장 경계(정적 소스 검토, 실행 미검증).** 일반 Preview·Export는 Softness 0 경로를 쓰고 Inspector에는 Softness가 없다. 양수 Preview는 DEBUG 빌드와 `-OTFEnableDigitalSoftnessPreview` 실행 인수가 모두 필요한 Digital pilot에서만 그리며 Analog은 0으로 그린다. 요청 시간 계측은 DEBUG 전용이다. 공개 Spectrum Export는 비활성이고 DEBUG 내부 Export slice는 0 경로 renderer를 쓴다. Format 11과 appearance v1–v3 읽기, 0은 v2·양수는 v3 저장을 유지하며 저장된 양수 값을 지우거나 0으로 정규화하지 않는다. f208e2c 이전 소스는 v3를 읽지 못하므로 되돌리지 않는다.

**v1.0 우선순위와 열린 문제.** 재생 시작·자연 종료 Spectrum 깜박임, Native Inspector 7 FAIL / 4 SKIP, 내부 Undo/Redo Seek 지연, 기본 Spectrum Preview 검증, 기본 Spectrum Export 통합, f208e2c의 Release 컴파일과 회귀 시험(Softness 0 바이트 동일성, 앱 열기·편집·저장·재열기의 양수 값 보존 포함), 남은 편집기 기능, end-to-end 회귀 검증. 상세는 [로드맵 현행 표](ROADMAP.md#현행-기능과-검증-경계)를 따른다.

**다음 승인.** 이 인계 갱신은 문서 변경만이며 커밋·push는 별도 승인을 기다린다. 다음 구현·빌드·시험은 소유자가 범위를 정해 승인한다.

## 2026-11-18 현행 인계 · AGENT-WORKFLOW-02

아래는 문서 브랜치를 만든 시점의 기록이다. 다음 작업에서는 [Git 사전 확인](AGENT-WORKFLOW.md#git-사전-확인)으로 실제 브랜치와 HEAD를 조회한다.

| 대상 | 확인한 상태 |
| --- | --- |
| 게시된 main | `90ce4db48ea07e216afe709a5f920628f005eb2a`. PR #2로 Digital zero까지의 기능, PR #3으로 문서 정렬을 통합했다. 앱 저장·읽기는 [Format 10 기준 표](PRODUCT.md#현행-프로젝트-형식과-기능-경계)를 따른다. |
| 이번 문서 브랜치 | `docs/agent-workflow`를 위 main에서 생성했다. 공통 작업 지침과 진입점이 이번 검토 대상이다. |
| 로컬 FX 개발 | `feature/spectrum-effects`의 `6f4de79`(주파수·밴드 수), `5fb95d2`(분석 창·오디오 오프셋), `e80742f`(Inside/Outside Color·Format 11)은 로컬 체크포인트다. 게시된 main에는 이 세 커밋이 없다. |
| 보류된 UX-02 | `feature/spectrum-preview-controls`의 `8c84134`에 WIP를 보존했다. Preview 직접 선택은 소유자 물리 시험에서 실패했고 Start/End 가이드 수락은 미완료다. v1.1로 유보했다. |

**수락과 미검증 범위.** 게시된 Seek는 5개, image playback·숫자 scrubbing·Digital zero는 각각 6개 시나리오에서 소유자 수락을 받았다. FX 브랜치의 FX-01B와 FX-01C는 소유자가 각각 핵심 10항목과 9항목을 확인했다. FX-02B의 두 색은 호환성 정정 **전** 서명본에서 6/6 수락됐다. 이후 Format 8 UTF-16 읽기 정정에서 코덱 19개와 엔진 회귀 11개가 통과했고 정정본의 물리 수락은 미검증이다. 상세 근거는 해당 브랜치의 `docs/ROADMAP.md`와 `docs/DECISIONS.md`에 있다.

**열린 문제.** Native Inspector 7 FAIL / 4 SKIP, 내부 Undo/Redo Seek 지연 조사가 남아 있다. 장시간 성능·다른 하드웨어·전체 Preview/Export 일치는 미검증이며 공개 Spectrum Export는 비활성이다. 기존 A-010 등은 [로드맵의 열린 문제](ROADMAP.md#s6-프로젝트-보호안정화-단계-6--열린-문제-목록)를 따른다.

**다음 승인.** 현재 승인은 AGENT-WORKFLOW-02의 문서 5개 작성과 검증까지다. 다음은 소유자 문서 검토이며, 문서 커밋과 PR은 별도 승인을 기다린다. FX-02C Hue Interpolation과 FX-02D Softness는 후속 제품 제안이다.

이 아래의 ‘현행’과 ‘다음’은 각 기록을 작성한 날짜를 기준으로 읽는다.

## 현행 인계 — 2026-11-17 DOC-ALIGN-01

소유자가 확정한 방향은 macOS **Composition-first Music Visual Editor**다. 음악 중심의 이미지·영상·오디오 구성, 자막·오디오 반응형 Spectrum, Preview·최종 영상 내보내기를 우선한다. After Effects는 편집 개념·Spectrum 속성·숫자 조작의 참고이며 완전한 Composition 시스템이나 전체 AE 기능을 구현했다는 뜻이 아니다. 고급 전환은 유보한다.

- 게시 feature/subtitles / origin/feature/subtitles / live feature: **f2b80444b439ad59a3870da3350a1385d388552a**, ahead/behind0/0.
- 현재 docs/audit-alignment-20261117은 같은 커밋에서 시작한 로컬 문서 브랜치다. 이번 정렬은 문서만 수정하며 미커밋·미스테이징이고 docs 브랜치는 게시하지 않았다.
- local main: **44943eadabdf5a37d5242d614e7279813126dfde**. live remote main: **fe79fd91997eebb951315a9e398942e6711ec2ae**. 원격 main은 소유자가 웹에서 이전 feature30e02a54를 병합한 결과로 해당 기준과 tree가 같다. local main과 tracking main을 자동 갱신하거나 feature의 새 두 커밋을 main에 병합한 상태가 아니다.
- 최신 게시 두 커밋: **783ae4ba3a765b0e7f58d68a7af7b95099fd2efd**(.DS_Store exclusion), **f2b80444b439ad59a3870da3350a1385d388552a**(Digital zero 점). Seek·image intent·숫자 scrub 체크포인트도 feature 이력에 게시됐다.

현재 기능·상태 정본은 [ROADMAP 현행 표](ROADMAP.md#현행-기능과-검증-경계)다. 영상·오디오·자막·Timeline/Undo/Redo와 Spectrum 계보·정수7필드·직접 scrub·Digital/Analog·valid-zero 점·Seek 연속성·image Play intent는 구현돼 있다. 이미지 import는 DEBUG && OTF_IMAGE_IMPORT 빌드와 -OTFEnableImageImport 인수 모두 필요하고 Spectrum 생성은 Debug 전용이다. 이미지 고해상도/P3는 한정 입력·sRGB Preview 표현이며 공개 Release 지원이 아니다. **공개 Spectrum Export는 비활성**이다.

앱 저장/열기와 raw codec은 [현행 형식 표](PRODUCT.md#현행-프로젝트-형식과-기능-경계)를 따른다. Format10 경계가 모든 decoder의1–10 호환이나 모든 저장의10 강제를 뜻하지 않는다. 이전5/6/7/8/9 기록은 각각 당시 milestone이다.

수락·검증·게시를 분리한다. Seek owner5/5, image intent·scrub·ZERO 각각 owner6/6 PASS는 시험한 조건의 소유자 보고다. 01C 실제 내장 overlay61/61·engine85 및 관련 회귀는 이전 실행 증거이며 임시 복사본 결과나 이번 문서 작업의 새 검사로 대체하지 않는다. 제한된 Preview/internal Export raster 비교도 전체 parity 수락이 아니다.

**OPEN:** Native Inspector7 FAIL/4 SKIP, 내부 Undo/Redo Seek 설치 지연53.6→116.2ms median 조사(화면FPS 아님), 장시간 성능·다른 하드웨어·full Preview/Export parity 미검증. 기존 A-010 등 독립 문제도 유지한다. 01C 당시 root .DS_Store 차이·PARTIAL은 역사적 보존 기록으로 남기며 이후 exclusion/커밋/게시와 구분한다.

다음은 이 문서 정렬의 소유자 검토다. 후속 개발의 제안 순서는 **SPECTRUM-UX-02 → SPECTRUM-FX-01 → SPECTRUM-FX-02 → SPECTRUM-SHADOW-01**이며 모두 미구현이다. 세부 FX 의미·파라미터·구현 범위는 후속 승인 전 확정하지 않는다. [문서 권위·방향 amendment](DECISIONS.md#2026-11-17-doc-align-01-현행-방향과-문서-정렬)를 따른다.

실행 전에는 [승인 절차·자원 안전](../app/README.md#현재-실행-승인과-자원-안전)을 확인한다. 기본 build.sh/일반 swift test를 감시 없는 실행 승인으로 해석하지 않는다. 현재 범위는 문서 검사뿐이며 빌드·제품 테스트를 실행하지 않는다. 소유자 미디어·프로젝트·서명 빌드·증거·보호 untracked2개와 ignored .DS_Store, 복구 참조3개를 보존한다. 커밋은 소유자의 유효 Git identity로만 하고 AI co-author trailer를 추가하거나 귀속을 꾸며내지 않는다. 공개 이력의19개 Claude trailer는 수정 범위 밖이며 문서 변경으로 Contributors가 제거되지는 않는다.

## 이전 인계 기록

아래 “현재”, 대기·부분·실패·임시 프로세스/산출물 위치는 해당 날짜의 관찰이다. 본문을 소급 수정하지 않았으며 현재 작업 지시나 새 실행 승인으로 재사용하지 않는다.

**SP-6D-03 · Format 10 / 반응 강도 개발 체크포인트 준비 (2026-11-13).** `feature/subtitles`, HEAD/upstream/live remote `8c4e12f8779802b6d53fea5d00f8136478a01bb9`; main `44943eadabdf5a37d5242d614e7279813126dfde`. 제품·직접 시험16파일 + ROADMAP/HANDOFF 총 **18파일** 후보, 빈 index, 별도 소유자 게시 승인 대기다. 아래 SP-5D와 이전 대기는 당시 역사 기록이다. [상세 구현·증거·한계](ROADMAP.md).

보존 범위: (A) Int0…200 reactionPercent·legacy100·형식10·엄격한 wire 검증/혼합 이미지/temporal projection, (B) 공유 renderer 강도 변환·Inspector 숫자/정수 slider·pause-for-edit/history/선택·session 보호, (C) ColorPicker revision/continuous 회귀 수정·기존 P3 clipping/alpha 보호, (D) 기존65검사를 유지하는 Debug async Scenario 분해. (E) SP-6C-02 pending-latest 병합·confirmed paused layer 유지·stale/cancellation 검사는 **잠정 유지**, smoothness 해결 아님. SP-6C-09는 임시 native profiling과 SP-6C-07 Timeline 표시 생략 실험을 제거하고 원시 실패 기록·정당한 diagnostics를 보존했다.

기존 실행: SP-6B-03 **55/55 PASS**(당시 앱 빌드 RSS중지 -15 별개), SP-6B-07 signed Debug PASS, SP-6C-01 **엔진15·live723 PASS**, SP-6C-09 **엔진79·live732·Timeline57 PASS**, 단일 Debug/strict 서명 PASS. 중복 수치를 독립 coverage로 합산하지 않는다. live의 Preview/document/notification 일부는 대역이다. 최초 Timeline offscreen needsDisplay 단언 exit -5와 별도 owner 승인 수정 진단57 PASS 이력을 함께 보존한다. 이번 작업에서 재실행하지 않았다.

SP-6D-01: owner가 새 `app/selftest-work/sp5a06-owner-manual-20261112/fixture-sp6d01-20261113-01.ontheframe`에서 100→150·저장·닫기·재열기, Preview/미디어·미수정·Undo 비활성을 확인했다. 파일은 **형식8→10·정수150 외 의미상 차이 없음**, 두께3.125·alpha192·ID/계보·bookmark/자막 보존. SHA-256 `c728633036bcbc0771eaeb0204578b7f946591730bf840c359e3753dea660d49`.

SP-6D-02: 형식9 생성 fixture를 새 `app/selftest-work/sp3c239/replay/mixed/fixture-sp6d02-20261113-01.ontheframe`으로 복사했다. 원본 SHA-256 `928aa83e48249b103bda93e9cd5730f39f60b9850a7f48f13b58e5644c079481`. 초기 bookmark 누락으로 owner가 영상/WAV/JPEG를 재연결했고 기존 **-OTFEnableImageImport 내부 Debug 인자**가 필요했다. 준비 저장은 bookmark3개·영상/WAV 실제 modifiedNs·형식10/기본100을 기록했다(준비 SHA `e3a76fc0c75db95e817a2ceba59629b2daa95a39d63693e02dba8ad4437da769`). 이후 **150만 변경**한 저장 SHA `9cc4ee640214cfc53b1ed6d795abdbb1b30a6cf00749fd686cf4df1dce2eeed1`; 이미지 descriptor·ID/계보·bookmark·자막·기타 style 유지. owner save/reopen 후 이미지/영상/소리/Spectrum·150·미수정·재연결 불필요 PASS. 이 fixture는 두께3·alpha255이며 분수 수동 근거는 SP-6D-01이다. 일반 공개 이미지 지원/공개 Spectrum export 승인이 아니다.

**미해결: 두께·반응 slider native stutter owner FAIL.** tracking 중 main queue 지연과 SwiftUI/AppKit layout은 관측했지만 원인은 미확정이다. 합성 개선을 native PASS로 바꾸지 않는다. Timeline 생략은 실제 생략에도 FAIL이 유지됐고 truncation/서로 다른 gesture 때문에 개선률을 비교할 수 없어 제거했다. 별도 bounded Preview 작업에서 조건 고정·완전한 trace·최종 값/빈화면/history 보호·소유자 실제 부드러움을 확인한다. 근거 없는 FPS/ms 합격선을 만들지 않는다.

남은 한계: native old-app 형식10 거부 DEFERRED(frozen admission 자동 시험만 PASS), 전체 ColorPicker lifecycle, 전체 Preview/export·물리 화면/오디오 parity, Release readiness, 역사적 SP-4B 108.33ms model gap·약172.31ms first-image 관측. 공개 Spectrum export는 gate 뒤다. **SP-6 전체 완료가 아니다.** 다음은 18파일 게시 별도 승인 → 독립 Preview 성능 작업 범위 승인이다.

읽기 관측: Debug PID15862, 새 혼합 사본 열림·편집됨 표시 없음. 앱을 실행/종료/편집/저장하지 않았다. 원본·SP-6D-01/02 증거·시험 파일·미디어·recovery ref3개를 보존한다. 제외5개는 `.DS_Store`, `.claude/settings.json`, `app/.DS_Store`, `design/.DS_Store`, `app/diagnostics/spectrum-style-edit-check.py`이며 fixture·빌드·로그·raw evidence도 제외한다. 이번 수정은 두 문서뿐이며 staging/commit/push하지 않았다.

---

**SP-5D-10 · Live Spectrum Inspector / 7파일 커밋 승인 준비.** `feature/subtitles`, HEAD/upstream/live remote `3573c5520879093282d6f4a86bfe383f2d61f73f`. 후보는 ContentView.swift·ProjectStore.swift·SubtitleUI.swift·KeyRouting.swift·PausedSpectrumOverlay.swift·ROADMAP.md·HANDOFF.md다. index는 비워 두고 별도 게시 승인을 기다린다. 아래 SP-5C-11 대기는 당시 기록이며 현재 HEAD로 게시됐다. [상세 구현·검증·한계](ROADMAP.md).

구현: 새 픽셀 정수 입력·untouched legacy 소수 정밀도 보존·변환 버튼 제거, 두께 1–64 정수 slider, RGB 숫자/Apply/Cancel 없는 Spectrum live 편집이다. 숫자는 Return/포커스 이탈, 방향/mode는 즉시, slider/color는 유효 변경마다 Preview 갱신한다. slider 한 드래그=한 Undo, color는 패널 닫힘/키 포커스 이탈·다른 편집/선택/Undo/저장 경계=한 세션이다(timer 없음, native drag 종료 추정 아님). 기존 그룹·전체 헤더·8pt 간격·P3 clipping·alpha/숨은 스타일·ID/계보·형식 8을 유지한다.

기존 실행: SP-5D-03 72 PASS, 이전 MainActor 대역 실패 뒤 SP-5D-08 161 PASS, SP-5D-09 291 PASS와 signed 증분 Debug 빌드 PASS. 291은 161 + renderer/CALayer 128 + 라우팅 조건 2이며 전체 물리 화면·native 키/패널 검사가 아니다. 상태/notification·Preview 일부는 대역이다. 기존 로그·실패 증거를 보존하고 이번 작업에서 재실행하지 않았다.

소유자 관찰: slider live/Undo·숫자 commit·ColorPicker live·선택 전환·간격 PASS 뒤 실제 color Undo 초기 FAIL와 slider flicker를 보고했다. SP-5D-09는 Undo 라우팅에 Spectrum 세션을 포함하고 종료/늦은 이벤트 보호를 보강했으며, paused refresh의 선행 레이어 삭제를 동일 confirmed frame의 style 갱신에서 유지/교체하도록 수정했다. 소유자 재시험은 color Undo/Redo·Preview/swatch 일치, 깜빡임 없는 두께 변화, 한 drag의 Undo/Redo·다른 값 유지·오류 없음 PASS다. tested conditions의 관찰이며 전체 parity 보장은 아니다.

데이터/인계: 마지막 소유자는 저장하지 않았다고 보고했다. 이번 읽기 점검에서 앱 프로세스는 없었으며 정확한 마지막 메모리 색/두께는 알 수 없다. 격리 시험 파일 `app/selftest-work/sp5a06-owner-manual-20261112/fixture-sp5d02-20261113-01.ontheframe` 저장 해시 `0eed2cebb6326351bd70dd7e7c3f878b368c3c31096adb1bae37e8061d93c6ca`는 유지됐다. live 편집의 새 파일 수동 저장/재열기·현재 hidden-field·모든 focus/panel/project/non-Spectrum 경로는 미완료다. 원본·기존 프로젝트·미디어·진단·owner 파일·recovery refs를 보존한다. 이번에는 앱을 실행/종료/저장하지 않았다.

다음: 별도 승인 후 7파일 게시, 이후 제안인 Audio Analysis·Spectrum 반응 강도 설계 검토(구현 별도 승인). 공개 Spectrum export는 게이트 뒤, 전체 Preview/export·물리 screen/audio parity 미검증, Release 준비 미승인·SP-4B 시작 공백 미해결이다. Stage 5 전체 완료가 아니다. 제외 untracked는 `.DS_Store`, `.claude/settings.json`, `app/.DS_Store`, `design/.DS_Store`, `app/diagnostics/spectrum-style-edit-check.py`이며 프로젝트/미디어·빌드·로그·raw evidence도 제외한다. 이번 문서 작업은 staging·commit·push하지 않았다.

**SP-5C-11 · 오늘 세션 종료 / Inspector 체크포인트 준비.** 브랜치 `feature/subtitles`, HEAD/upstream/live remote `c8935f280ff2de63ce1611b35a03115c13ec5532`. 미커밋 후보는 ContentView.swift·ROADMAP.md·HANDOFF.md 3개, index는 비워 둔다. 별도 소유자 staging/commit/push 승인이 다음 단계다. 아래 SP-5B-06 대기는 당시 기록이며 해당 체크포인트는 현재 HEAD로 게시됐다. [상세 구현·증거·한계](ROADMAP.md).

구현은 소스 + 위치/크기 + 모양/색상 그룹, draft를 보존하는 접기/펼치기, 제목·화살표·빈 공간을 하나의 Button으로 토글하는 헤더다. 기존 Apply/Cancel·history·stale 선택/session/generation 보호를 유지한다. 승인된 wide-gamut 정책은 extended-sRGB 변환 성공·유한성 확인 후 채널 clipping→최근접 8-bit RGB이며 P3 외관 보존/지각적 gamut compression이 아니다. 변환 실패·비유한 성분은 거부하고 alpha·숨은 속성·계보를 보존한다. renderer/schema/게이트 변경은 없고 임시 DEBUG 계측만 제거했다(역사 로그 보존).

기존 자동 실행: SP-5C-01·03·06 Debug 빌드/서명 PASS, SP-5C-06 검사 컴파일 실패 이력 후 SP-5C-07 **248/248 PASS**, compiler/executable exit 0. 소유자 SP-5C-08: P3 초록→(0,249,0), Cancel·Apply·Undo/Redo·선택 전환의 늦은 이벤트 무영향·전체 헤더 토글·draft 유지 PASS. 이는 모든 native lifecycle·전체 store 검증이 아니며 당시 hidden-field 미확인으로 전체 결과 PARTIAL, 지속성 DEFERRED다. 이번 문서 작업에서 빌드·테스트·앱 실행은 하지 않았다.

현재 시험 파일 `app/selftest-work/sp5a06-owner-manual-20261112/fixture-sp5b03m-20261112-01.ontheframe`은 SP-5C-09 저장 검사에서 RGB **(0,255,0)**·alpha 192이며 다른 스타일/ID/계보/미디어 참조·형식 8을 유지했다. SHA-256 `0eed2cebb6326351bd70dd7e7c3f878b368c3c31096adb1bae37e8061d93c6ca`. 소유자는 SP-5C-11 지시문에서 직접 저장하고 앱을 닫았음을 확인했다. 이전 관찰 (0,249,0)과 저장 (0,255,0)의 차이는 여전히 미해명이다. 저장 검사로 현재 메모리를 검증한 것은 아니다. 보호 baseline/이전 지속성 파일·원본 해시는 유지됐다. 이 작업에서 프로젝트를 저장/복원하지 않았다.

제외 untracked는 `.DS_Store`, `.claude/settings.json`, `app/.DS_Store`, `design/.DS_Store`, `app/diagnostics/spectrum-style-edit-check.py` 5개다. 시험 프로젝트/미디어·빌드·로그·raw evidence도 제외·보존한다. 다음 세션은 manifest 승인 후 게시, 이어 제안인 반응 강도/Audio Analysis 설계 검토(구현 별도 승인)다. 저장 RGB 차이·숨은 현재 상태, 좁은 폭/Tab/접근성/Dark-Light·모든 패널 수명 경로, 전체 Preview/export·물리 화면/오디오 parity는 미해결이다. 공개 export 비활성·Release 준비 미승인·SP-4B 시작 공백 유지이며 Stage 5 전체 완료가 아니다. 이번에는 문서 두 개만 수정하고 staging·commit·push하지 않았다.

**SP-5B-06 · Native Spectrum ColorPicker / 3파일 커밋 승인 준비.** ContentView.swift의 기존 숫자 RGB draft에 SwiftUI ColorPicker(supportsOpacity: false)를 연결했다. 명시적 sRGB 변환·최근접 8-bit 양자화, 실패/비유한/색역 밖 값 거부, 무효 숫자 문자열 보존·마지막 유효 swatch·picker 비활성화를 구현했다. Apply/Cancel·no-op·한 단계 Undo/Redo·Preview 경로를 재사용하고 alpha/숨은 스타일을 보존한다. 선택/session/generation·기존 스타일·View 활성 여부로 늦은 이벤트를 거른다. renderer·형식·게이트 변경은 없다. [상세 증거·한계](ROADMAP.md).

기존 SP-5B-03 실행은 Debug 빌드 exit 0·strict signing PASS·추출 변환/draft 검사 **232 PASS**, 관측 자원 위반 없음이다. 전체 ProjectStore/네이티브 패널 통합 검사는 아니다. SP-5B-03M 소유자 **A–K PASS**: 원색/숫자 동기화·무효 입력 보존·Cancel·Apply·Undo/Redo·기존 스타일 유지와 별도 새 파일 저장/재열기를 확인했다. 열린 패널의 늦은 초록 이벤트는 Spectrum→SLOW 자막 선택 후 다른 항목에 영향을 주지 않았으며, 프로젝트 교체 등 모든 경로는 미검증이다. alpha 192·분석·ID·계보·미디어 참조는 저장 파일 검사로 확인했다. 이번 작업에서 빌드·테스트·앱 실행·서명 검사를 재수행하지 않았다.

새 시험 파일은 `app/selftest-work/sp5a06-owner-manual-20261112/fixture-sp5b03m-20261112-01.ontheframe`, SHA-256 `efa3ec5e07f87d556986ca2264109b71bd790a654c4df76499b55dc268849d68`이다. 저장 RGB는 (0,0,255), alpha 192, 높이 400·두께 3.125·mirrored/analog와 나머지 스타일/정체성이 유지됐다. 기존 지속성 파일·보호 baseline·원본/미디어는 변경하지 않았다.

전체 패널 수명·모든 실패/비유한 색 입력·전체 store 경계의 자동 검증, 전체 Preview/export·물리 화면/오디오 parity는 남아 있다. 공개 Spectrum export는 게이트 뒤, Release 준비 미승인, SP-4B 시작 공백 미해결이며 Stage 5 전체 완료가 아니다. 후보는 ContentView.swift·ROADMAP.md·HANDOFF.md만이다. 로컬 진단·소유자 파일·시험 프로젝트/미디어·빌드·raw evidence는 제외·보존하며 다음은 별도 커밋/게시 승인이다. 아래 SP-5B-04 승인 대기는 당시 기록이며 `4ec6cb8`로 게시됐다. 이번 작업은 문서 두 개만 수정했고 프로젝트 저장·staging·commit·push하지 않았다.

**SP-5B-04 · 두께·방향·모드 편집 / 6파일 커밋 승인 준비.** 기존 draft·setter에 두께 0.5–64 px(최대 소수 3자리), above/mirrored/below, digital/analog를 추가했다. Apply/Cancel·no-op·한 단계 Undo/Redo·선택/session/generation 보호·Preview 무효화를 재사용하고 다른 스타일·계보·타이밍을 보존한다. renderer·형식·entitlement·공개 export 게이트 변경은 없다. [상세 범위·증거·한계](ROADMAP.md).

기존 SP-5B-02 실제 실행은 Debug 빌드 exit 0·strict signing PASS·집중 SwiftPM **7/7 PASS**, 관측 자원 위반 없음이다. SP-5B-02M/RESUME 소유자 관찰은 A–I·K PASS이며 저장 금지로 J는 당시 DEFERRED였다. 이후 승인된 별도 SP-5B-02P 파일의 저장·닫기·재열기 **지속성 PASS**를 소유자가 확인했다. 저장 검사도 thicknessMilli=3125·mirrored·analog, 높이 400·alpha 192·좌표/RGB/분석·Spectrum ID/계보/미디어 ID·형식 8 보존을 확인했다. 이번 작업에서 빌드·테스트·앱 실행·서명 검사를 재수행하지 않았다.

지속성 파일은 `app/selftest-work/sp5a06-owner-manual-20261112/fixture-sp5b02p-20261112-01.ontheframe`, SHA-256 `66e047b485cbccbf37cc56ecc123c64fd78fad213d64fa30b6924332502beef8`이다. 보호 baseline `fixture.ontheframe`은 `508281c62011a9f2205db8be61979ff046bb61b1dd3012454b0601d3192fbed2`로 유지됐고 원본·미디어·역사 증거도 보존했다. 이전 높이 350→400 저장 변경 원인은 미확정이며 400은 승인된 기준이다. 아래 SP-5A의 미저장 상태는 당시 이력이며 현재 앱 메모리 관측이 아니다.

남은 앱 경계 검증은 새 parser·숨은 속성 거부·stale selection/project 요청의 전체 store 자동 검사다. 전체 Preview/export·물리 display/audio parity 미검증, 공개 export 비활성, Release 준비 미승인, SP-4B 시작 공백 미해결을 유지한다. Stage 5 전체 완료가 아니다. 후보는 ContentView.swift·ProjectStore.swift·SpectrumModelTests.swift·SpectrumFrameCoordinatorTests.swift·ROADMAP.md·HANDOFF.md다. 로컬 진단·소유자 파일·시험 프로젝트/미디어·빌드·raw evidence를 제외하고 보존한다. 다음은 최종 manifest의 별도 커밋/게시 승인이다. 아래 SP-5A-11 승인 대기는 당시 기록이며 `db4390e`로 게시됐다. 이번 작업은 문서 두 개만 수정했고 프로젝트 저장·staging·commit·push는 하지 않았다.

**SP-5A-11 · Spectrum 위치·높이·RGB 편집 / 최종 6파일 커밋 승인 준비.** SP-5A-10 검토 뒤 문서만 정리했다. 선택 Spectrum의 startX/startY/endX/endY/maxHeight/red/green/blue **8개 숫자 입력란**, 정확한 소수 px→milli 변환·범위 검사, draft Apply/Cancel, 선택/session/generation 보호, no-op 제외와 기존 한 단계 Undo/Redo·dirty-state·Preview 무효화·소스 계보 보존을 구현했다. 숨은 alpha·thickness·mode·sides·분석 설정, 형식·renderer·Sandbox·공개 export 게이트는 그대로다. [상세 범위·증거·한계](ROADMAP.md).

기존 SP-5A-05 실제 실행은 **62/62 진단 assertions·6/6 SwiftPM 엔진 테스트 PASS**, exit 0, Xcode 27.2 matching SDK 사용·관측 자원 한도 위반 없음이다. 진단은 실제 parser/setter 추출과 commit/invalidation test double을 조합하므로 전체 UI 검증이 아니다. 성공 검증 중 제품 소스는 변경하지 않았다. 이번 문서 작업은 빌드·앱 실행·테스트를 하지 않았다.

소유자 관찰은 별도다: SP-5A-08 시험 복사본 video/WAV 재연결·저장/재열기·재생 PASS, SP-5A-09 **A–K PASS**(입력란 표시, 위치/폭·높이·RGB, Cancel, Apply, 한 단계 Undo/Redo, 저장 복원, 무효 입력 거부, 선택 변경 시 draft 제거, 재생 중 Apply 일시정지·Preview 갱신). F의 dirty 표시는 이전부터 존재했고, 무효 입력 history는 독립 계측하지 않았으며 stale draft 수동 범위는 선택 변경이다. 전체 Preview/export·물리적 display/audio parity 미검증, 공개 spectrum export 비활성, Release 준비 미승인이다. SP-4B 시작 표시 공백과 아래 한계는 해결되지 않았다.

시험 복사본은 `app/selftest-work/sp5a06-owner-manual-20261112/fixture.ontheframe`이며 저장된 높이 **350**, 마지막 소유자 보고의 미저장 높이 **400**, 현재 앱 메모리 상태 **unknown**이다. 이번 작업은 시험 프로젝트를 변경/저장하지 않는다. 보호 원본·미디어·역사 증거를 보존한다.

최종 후보는 ContentView.swift·ProjectStore.swift·SpectrumModelTests.swift·SpectrumFrameCoordinatorTests.swift·ROADMAP.md·HANDOFF.md다. `app/diagnostics/spectrum-style-edit-check.py`는 고정 toolchain/SDK·기존 엔진 산출물 의존·취약한 소스 추출·제한된 이식성 때문에 **untracked 로컬 보존 / 체크포인트 제외**다. 삭제·수정하지 않으며 62/62 역사 증거도 보존한다. 소유자 파일·시험 프로젝트/미디어·빌드·raw evidence는 제외한다. 다음은 정확한 manifest에 대한 별도 소유자 커밋/게시 승인이다. 아래 SP-4B-21 대기 문구는 당시 이력이며 그 체크포인트는 `9a7216f`로 게시됐다.

**SP-4B-21 · 문서 정리 / 소유자 게시 승인 대기.** SP-4B-20 읽기 전용 검토는 **READY FOR OWNER COMMIT APPROVAL**로 판정했다. 후보는 Swift 6개·Python 런처 1개·문서 2개 총 9개이며, staging·commit·push에는 별도 명시적 소유자 승인이 필요하다. SP-4B-21에서는 HANDOFF/ROADMAP만 갱신하고 빌드·앱 실행·시험을 재수행하지 않았다.

**기존 SP-4B-17 실행 증거.** Xcode 27.2 / macOS arm64 증분 Debug 빌드 exit 0, strict 서명 PASS, 기존 Sandbox entitlements 유지, 시작 프레임 선택 회귀 **17/17 PASS**. 회귀 직접 자식의 종료 자격·identity 확인 후 SIGTERM과 exit −15를 검증했다. 연속 검사는 선택 대기 180초 만료였으나, 소유자는 당시 선택창이 보였다고 확인했다. 이 결과는 이번 문서 작업에서 재현한 시험이 아니다.

**기존 SP-4B-19 — 내부 진단 capture·transport INTEGRATION PASS.** 소유자가 원본 fixture 폴더를 직접 선택했고 `scopeStarted=true`, 프로젝트 열기와 실제 읽기가 성공했다. 프로젝트 UUID `0F3F7EFB-0FB0-4141-A049-F3BD438D9492`, session/generation 1/2, 미디어 12초·종료 frame 360·경과 12.265초·728행이다. 관측된 PTS/source/64-band/image identity/geometry 불일치는 0이며 자막 전환은 미디어 시각 4.009937초·8.009949초다. 단일 OTFContinuous v1 PASS record는 result 408,619 bytes, trace 209,562 bytes·4,405 events이고 UUID·길이·SHA-256·EOF 검증을 통과했으며 trace truncation은 없다. 원본 네 해시·과거 증거는 보존됐다. 관측자·출력 정리는 `ownedResourcesReleased=true`; 획득한 폴더 scope는 최종 해시 검사·전송 뒤 defer로 해제하는 구조다. 개별 scope-stop 호출을 별도 계측한 결과로 확대하지 않는다. 종료 자격·시작 identity 재확인 후 직접 자식에 SIGTERM을 보내 exit −15를 회수했으며 잔존 직접 자식은 없었다.

**미해결 Preview 한계.** 역사적 시작 모델 레이어 공백 108.33 ms와 신규 첫 관측→첫 이미지 약 172.31 ms는 시간 정의가 같다고 가정하지 않는다. ready-empty 34행(ready 결과의 이미지 없음), no-selected-frame 12행, waiting 3행, 종료 경계 자막 관측 2행을 보존한다. 원인을 확정하지 않았으며 모델 관측은 물리 화면·오디오 수락이 아니다. 전체 Preview 시각 품질 PASS·무공백·전체 Preview/export parity·Release 준비를 주장하지 않는다. 공개 이미지·스펙트럼 export 활성화는 계속 게이트 뒤에 있다. **OWNER MANUAL ACCEPTANCE: DEFERRED — NOT PASS.**

**현재 Debug 계약·제한.** 전용 런처가 직접 자식에 socket FD와 run UUID를 상속한다. 소유자는 NSOpenPanel에서 원본 `app/selftest-work/sp4a01/color` 폴더 자체를 선택해야 한다. selection 신호는 실제 패널 가시성보다 앞설 수 있으므로 소유자 관측과 구분한다. PID·PPID·UID·실행 경로·시작 identity 및 종료 자격을 확인하고, 실패·timeout에서는 bounded wait·잔존 상태를 기록하며 자동 재시도하지 않는다. 현재 경로 검사는 고정 fixture 위치·승인 관리 루트를 전제로 하므로 범용 이식성을 주장하지 않는다. 빌드에는 기존 내부 APFS `$HOME/Library/Developer/ON-THE-FRAME/DerivedData-SP4B`와 Xcode 27.2의 process-local `DEVELOPER_DIR`을 사용한다. 전역 xcode-select는 변경하지 않는다. 새 실행은 별도 승인·자원 게이트를 따른다.

현재 호출 형식(이번 작업에서는 미실행): `python3 app/scripts/continuous-preview-check.py APP FIXTURE --output FRESH_DIR`; 독립 회귀는 `python3 app/scripts/continuous-preview-check.py APP --regression --output FRESH_DIR`. APP는 검증한 signed Debug 앱, FIXTURE는 원본 고정 폴더, FRESH_DIR은 승인 관리 루트 안에 미리 마련한 비어 있는 소유자 소유 고유 증거 디렉터리다. 호스트가 배타적으로 증거를 쓰며 역사적 결과·trace·실패 로그·앱·미디어를 덮어쓰거나 삭제하지 않는다. OTFContinuous v1 결과→trace 순서·bounded 길이·해시·EOF 계약을 유지한다.

기존 증거(저장소 기준·Git 게시 제외): `app/selftest-work/sp4b17-20261112/`의 build-result·regression/outcome, `app/selftest-work/sp4b19-20261112/integration/`의 header·report·trace·outcome·analysis. SP-4B-19 report SHA-256 `31d3ae5edd2dc49d6ba0ef2dd9c80fb94473a7551f6481fc0ebd875cfeb8962b`, trace SHA-256 `6390462dcdf03e72f979dc213e11a9001ba28df9b6e644b75bc9136ffc3a6ca6`. 다음은 최종 9개 파일 manifest에 대한 별도 소유자 게시 승인이다. 아래 SP-4B-16 및 이전 상태·검증 계획은 각 작업 당시 이력이며 현재 실행 예시·다음 지시를 대신하지 않는다.

**SP-4B-16 당시 기록 · PATCH READY — RUNTIME DEFERRED.** 연속 Debug 검사는 자식 앱의 소유자 조작 폴더 선택 후 선택 URL과 획득한 scope를 최종 해시 확인까지 유지한다. 고정 fixture 경로·해시 및 descriptor 기준 읽기 검사를 추가했다. OTFContinuous v1 결과/trace는 유지하고 stderr의 제한된 단계 메시지로 시작·선택·재생·전송 시간을 구분한다. Python 런처는 PPID/UID를 분리하고 모든 종료 경로에서 직접 자식을 제한 시간 기다리며 잔존 상태를 보고한다. `--regression`은 기존 17개 선택 검사를 새로 작성하지 않고 직접 자식에서 실행하고 호스트의 고유 폴더에 결과를 쓴다. Swift Debug/default 구문·Python AST·diff와 소유권 경로를 정적으로 검토했다. 빌드·앱 실행·새 17/17 판정은 없으며 SP-4B-14의 signed 앱·권한 실패 증거는 보존했다. 당시 계획했던 실행의 후속 결과는 위 현재 요약을 따른다. 시작 모델 공백 108.33 ms와 OWNER MANUAL DEFERRED — NOT PASS는 유지한다.

**SP-4B-09 · SIMPLIFICATION PATCH READY.** Debug 연속 관측은 staging 파일과 rename 게시를 제거하고 전용 런처가 상속한 소켓으로 결과·trace를 한 번 전달한다. 런처는 디스크에 증거를 쓰지 않는다. Swift/Python 구문과 diff를 확인했다. 앱 빌드·실행은 보류했다. 과거 12초 관측의 108.33 ms 시작 모델 공백과 실제 화면 수동 판정은 미해결이다.

SP-4B-09 당시 검증 계획(현재 호출에는 `--output FRESH_DIR` 필수): 전용 Debug 앱과 기존 생성 fixture로 실행한다. 먼저 수신기에 A 정상 1건, B 잘린 스트림, C 길이·개수·해시 오류, D 로그가 stdout/stderr로 섞인 경우, E 명시적 FAIL, F 중복 레코드·다른 UUID 및 세션 교체를 전달한다. G 런처 이탈 시 앱의 전송 실패와 사용자 세션 생존, H 기존 증거가 있는 위치의 해시 보존, I 소유한 PID·시작 신원과 SIGTERM 발신 주체, J 기존 시작 선택 17건을 각각 검증한다. 불완전 스트림·비정상 종료·정상 FAIL을 구분하고 기존 자원 감시와 함께 실행한다. 과거 17/17을 이번 패치 검증으로 산입하지 않는다.

**SP-4B-08 · BLOCKED.** 실패 정리의 삭제는 제거됐으나 JSON 쓰기와 최종 rename은 staging 이름을 다시 해석한다. 첫 쓰기 후 이 이름이 심볼릭 링크로 교체되면 다른 디렉터리에 trace를 만들 수 있고, 게시 직전 소스가 교체되면 빈 목적지에 교체 객체를 게시할 수 있다. 캐시 삭제 전 소스 검토에서 중지했다. 빌드와 A–J·E1–E4는 미실행이며 게시 감사는 보류한다.

**SP-4B-07 · PATCH READY — TESTS DEFERRED.** SP-4B-06에서 발견한 연속 진단의 실패 정리에서 JSON 삭제와 staging 디렉터리 삭제를 모두 제거했다. 배타적 게시 실패 시 stderr에 실행 UUID와 FAIL을 기록한다. staging을 만든 경우 생성 당시 이름을 가능한 잔여 위치로 보고하고 그대로 보존한다. Debug·기본 조건 Swift 구문 및 diff 검사를 수행했다. 타입 검사와 실행 검증은 보류했다. 이전 시작 계약 17/17 및 12초 관측의 108.33 ms 모델 공백은 기존 결과다.

다음 집중 검증에서는 별도 생성 폴더에서 첫 JSON 작성 후 게시 직전에 중단점을 둔다. E1은 JSON을 다른 파일로, E2는 표식 파일이 든 디렉터리로 바꾼다. E3은 staging 전체를 옮기고 같은 이름에 다른 디렉터리를 둔다. E4는 그 이름에 별도 표식 디렉터리를 가리키는 심볼릭 링크를 둔다. 각 경우 최종 목적지를 선점한 뒤 재개하여 게시 실패를 유도한다. 교체 객체 종류·inode·내용 해시, 링크 문자열과 대상의 해시, 기존 증거 해시를 전후 대조한다. stderr FAIL의 실행 UUID·잔여 경로, 앱 PID·시작 시각·종료 주체·종료 방식을 확인한다. 기존 A–D 및 F–J와 E1–E4 실행 후 게시를 재감사한다.

**SP-4B-06 · BLOCKED.** 연속 진단의 실패 정리는 생성한 파일의 URL만 기억한다. 게시 전 같은 경로의 항목이 교체되면 다른 항목을 재귀 삭제할 수 있다. 경로 교체 시 소유권이 불확실한 임시 항목을 보존하도록 수정하고 재감사해야 한다. 소스 검토에서 중지하여 캐시 삭제·빌드·A–J 실행은 없었다.

**2026-11-08 · SP-4B-05 — PATCH READY — TESTS DEFERRED.** SP-4B-04의 두 게시 차단 경로를 Debug 소스에서 수정했다. 연속 진단은 지정 폴더의 기존 결과·trace 충돌을 거부하고 같은 실행 UUID의 결과를 새 `continuous-evidence/`에 배타적 rename으로 게시한다. 시작 계약 단독 검사는 앱 종료를 런처에 맡기며 결과 쓰기 실패를 stderr에 JSON으로 남긴다. Swift 구문 검사와 diff 검사를 마쳤다. 빌드 시작 여유가 부족해 타입 검사와 A–J 실행은 보류했다. 기존 12초 관측과 17/17 결과는 수정 전 기록이며 시작 모델 공백 108.33 ms와 실제 화면 판정은 미해결이다.

집중 검증은 매번 새 생성 폴더와 전용 Debug 프로세스를 사용한다. A–C는 trace만·결과만·양쪽 모두 미리 두고 거부와 SHA-256 보존을 확인한다. D는 게시 직전 경쟁 디렉터리를 만들고 E는 staging 첫 파일 뒤 쓰기 실패를 주입해 기존 파일 보존과 staging 정리를 확인한다. F는 결과 저장 실패 시 stderr의 FAIL과 앱 생존, G는 open 이벤트에서 예약된 작업의 입장 전 프로젝트 교체 및 대기 후 소유권 거부, H는 중복 이벤트의 거부와 관찰자 소유권을 확인한다. I–J는 새 결과 17개의 이름·값·통과 여부를 확인한 다음 런처가 자신이 시작한 PID와 시작 시각을 대조해 종료한다. 각 사례에서 예상 거부·예상 밖 오류·신호 충돌·앱 자체 종료·런처 종료를 구분하고 실행 UUID, 세션, 관찰자 및 파일 해시를 전후 비교한다. 예전 런처의 자동 종료 대기와 평면 결과 경로는 이 검증에 사용할 수 없다.

**SP-4B-04 · 게시 보류.** SP-4A-24 정지 프레임 비교를 게시했고, SP-4B-01은 12초 연속 재생을 관측했으며 SP-4B-03 선택 계약은 17/17 통과했다. 연속 진단의 기존 trace 덮어쓰기와 단독 검사의 세션 소유권 확인 없는 종료 요청을 수정해야 한다. 시작 모델 공백 108.33 ms, 실제 화면·오디오 제시, Preview/내보내기 전체 색상 동등성, Release 앱 전체 검증, native finishWriting 정지 복구, 장시간 스펙트럼 내보내기, 실제 sandbox 접근 철회, 공개 스펙트럼 내보내기 활성화는 미해결이다. 소유자 수동 판정은 DEFERRED — NOT PASS.

**2026-11-07 · SP-4B-03 — FRAME SELECTION CONTRACT PASS.** 실제 재생 선택기에 PTS 0을 전달한 뒤 요청 −31.105, −22.772, −14.438, −6.105 ms와 새 버퍼 없는 양수 요청 8개를 재생했다. 12회 모두 선택과 소스 매핑이 비었고, PTS 2/30에서 프레임 2·소스 32로 복구했다(초기 0·30). 영상 구간 오디오 대체와 프로젝트 초기화 후 재사용도 차단했다. Debug 검사 17/17, 증분 빌드와 검사기 종료 코드 0. 기존 연속 재생 기록의 모델 공백 108.33 ms는 미해결이며 오프라인 내보내기에는 이 재생 시계가 관여하지 않는다. 실제 화면 판정은 DEFERRED — NOT PASS.

**2026-11-07 · SP-4A-22 — HARNESS VALIDATION PASS.** SP-4A-21 수정본의 증분 Debug 빌드와 A–J 검증을 마쳤다. 119→120과 원본 15개 정지 프레임을 다시 통과했다. 다음 단계는 여섯 후보 파일의 게시 전 재감사다. [시험 기록과 범위](diagnostics/SP-4A-10-STILL-FRAME-PARITY.md).

**2026-11-07 · SP-4A-21 — PATCH READY — TESTS DEFERRED.** Debug 하네스의 교체 관찰자 설치와 result.json 검증을 수정했다. 빌드 시작 여유 부족으로 새 패치의 실행 검증과 게시 판정은 보류한다. [수정과 검증 계획](diagnostics/SP-4A-10-STILL-FRAME-PARITY.md).

**2026-11-07 · SP-4A-20 — 게시 보류.** SP-4A-19의 소유 출력 정리, 필수 래스터 실패 판정, 15/15 회귀 기록을 재확인했다. 교체 시험에서 새 세션의 관찰자 슬롯을 덮어쓸 수 있는 경로와 기준 JSON 형식 오류 시 강제 캐스팅 종료가 남았다. [상세 근거](diagnostics/SP-4A-10-STILL-FRAME-PARITY.md).

**2026-11-07 · SP-4A-19 — HARNESS SAFETY PASS.** 다음 작업은 수정된 소유권·종료 처리와 음성 시험 증거에 대한 게시 전 재감사다. [범위와 한계](diagnostics/SP-4A-10-STILL-FRAME-PARITY.md).

**2026-11-07 · SP-4A-18 — 게시 보류.** 다음 작업은 Debug 하네스 종료 처리의 소유권 수정과 재감사다. SP-4A-16·17에서 동일 fixture의 119→120 전환과 15/15 정지 프레임, 독립 DFT 및 짧은 실행의 RSS 표본 기준을 확인했다. 프로젝트 교체 시 공유 저장소를 정리하는 종료 경로가 남았다. [결과와 게시 차단 사유](diagnostics/SP-4A-10-STILL-FRAME-PARITY.md).

**2026-11-06 · SP-4A-10 — PARTIAL.** 동일 SP-4A-01 프로젝트용 Debug 정지 프레임 parity 하네스 초안을 추가했다. 원본4개 SHA는 일치하지만 격리 Debug 빌드가 scratch 여유 중지선에 도달해 exit−15로 중단됐다. 새 하네스 컴파일·앱 실행·15개 프레임 검증은 NOT RUN. 기존 export/Preview 결과를 새 parity PASS로 사용하지 않는다. 공개 gate/schema/finalization 불변, OWNER MANUAL DEFERRED — NOT PASS. [범위·중단 증거·다음 단계](diagnostics/SP-4A-10-STILL-FRAME-PARITY.md).

> 새 대화·새 에이전트가 처음 읽는 짧은 요약이다(2026-10-11 작성, 기준 절 2026-10-25 갱신). 정본은 아니다: 상태는 [ROADMAP.md](ROADMAP.md) §S, 결정은 [DECISIONS.md](DECISIONS.md), 구현·검증 기록은 [app/README.md](../app/README.md), 작업 규칙은 [CLAUDE.md](../CLAUDE.md). 서로 다르면 정본 문서를 따르고 이 요약을 고친다.

## 기준

**2026-11-06 · SP-4A-05 — PUBLICATION READY (내부 안전성 checkpoint 감사·미커밋).** 정확한7개 후보와 SP-4A-04 소스/바이너리/출력 해시·20/20 안전성·native12/12·실패 대상19개·temp18개 증거를 대조했다. 현재 단일 finish 호출 경로의 중대한 게시 차단 결함은 발견하지 않았다. 이번에는 문서3개만 수정했고 새 빌드/기능 시험은 없다. crash−6·정지 종료−15 두 건은 보존한다.

native finish 정지 시 job/temp/scope/slot도 계속 대기하므로 hard timeout·강제 회수는 보장하지 않는다. **제한된 Debug checkpoint는 게시 가능하지만 일반 출시의 bounded cancellation/복구 준비는 차단**이다. writer 정지는 전용 idle timer가 아닌 전체 job deadline이며, source 검사/open/read/promotion 사이와 마지막 취소 검사 이후에는 TOCTOU/취소 경쟁 구간이 남는다. gate/schema/합성 순서 불변, **OWNER MANUAL DEFERRED — NOT PASS**, full Release·장시간·실제 sandbox 철회·preview/export parity·Stage4 전체 미완료를 유지한다.

기준 HEAD/upstream/live remote `e96b8570d286d7fb82258907e81c971cbd39dd62`, main/복구 refs/기존 사용자 파일 보존, index 비어 있음. 관리 약18.617/20GiB, 정리·staging/commit/push 없음. 다음 권고는 별도 지시에 따른7개 파일의 좁은 게시 checkpoint다. [상태 머신·single-call 가정·native 한계·TOCTOU·증거·게시 범위](diagnostics/SP-4A-04-EXPORT-SAFETY.md#sp-4a-05--finalization-안전성-게시-감사-2026-11-06)

**2026-11-06 · SP-4A-04 — EXPORT SAFETY PASS (생성 fixture 자동 검증·미커밋).** finalization 취소 후 finishWriting 호출이 예외로 종료되는 경합을 재현했다(exit−6). 첫 수정의 실제 native finish/cancel 경합에서도 완료 대기가 멎는 것을 재현/보존했다(exit−15 두 건). 최종 수정은 finish 시작/취소를 직렬화하고 시작 전에는 취소, 시작 뒤에는 native 완료를 기다린 후 취소/timeout을 반환하여 승격을 막는다. native 완료 자체의 hard timeout/강제 종료 보장은 아니다.

최종 코드에서 안전성20/20·native 호출 순서12/12, 정리 후 같은 프로세스 재시도360장, 정상 spectrum/일반 자막360장·12초·전체PTS·자막/합성·PCM/AAC·독립DFT·gate 회귀, 기존 읽기 도구의 오디오0–12초 확인이 새 실행으로 통과했다(exit0). 실패/취소19개 기존 출력 SHA 보존, 기록된 현재 작업 temp18개 정리 및 worker drain 확인. 성공 승격 뒤 취소는 rollback 없이 completed다. Engine Debug만 단일 job으로 빌드, 관리 약18.617/20GiB, 이전 증거/앱/캐시 정리 없음.

**OWNER MANUAL DEFERRED — NOT PASS.** 일반/image/pure-audio/다중 spectrum export·공개 이미지·schema는 그대로이며 Stage4 전체/preview-export parity·full Release·장시간·실제 sandbox 철회 수락은 미완료다. 기준 HEAD/upstream/live remote `e96b8570d286d7fb82258907e81c971cbd39dd62`, main/복구 refs/사용자 파일 보존, index 비어 있음. staging/commit/push 없음. 다음 권고는 **SP-4A-05 safety checkpoint audit**다. [생명주기·두 재현 실패·최종 행렬·정확한 파일·native 한계](diagnostics/SP-4A-04-EXPORT-SAFETY.md)

**2026-11-06 · SP-4A-02 — PUBLICATION READY (감사·미커밋).** SP-4A-01 후보8개와 최종 미디어/증거 해시를 대조했고 내부 첫 slice의 중대한 게시 차단 결함을 발견하지 않았다. 엔진/검사5개는 변경하지 않고 문서3개만 갱신했다. Y/Cb/Cr 오차0은 pre-encode 합성 비교이며 lossless H.264/AAC나 독립 renderer 검증이 아니다. 이전 통합2회·DFT·취소/출력보호 PASS를 재사용했고 이번에는 기존 MP4의360 PTS, 오디오0–12초/576,000 stereo sample frames, 대표 spectrum색 영역을 읽기 전용 CLI로 보강 확인했다(exit0; sandbox decoder 시작 실패2회 exit133 보존). 새 export·앱/엔진 빌드 없음.

일반 spectrum·이미지-spectrum·pure audio·다중 spectrum·공개 이미지·schema gate 유지. **OWNER MANUAL DEFERRED — NOT PASS**, full Release·장시간·실제 sandbox 철회·최종 preview/export parity·Stage4 전체 수락은 미완료다. 관리 약18.430/20GiB, 기준 HEAD/upstream/live remote `a8abc89a3433918478ce3957bc71c802e2f63d7b`와 main/복구 refs/기존 파일 보존, index 비어 있음. staging/commit/push 없음. 다음 개발 권고는 기존12초 경로의 finalizing 취소/source 교체/fault matrix 강화다. [감사·비교 단계·게시 범위·한계](diagnostics/SP-4A-01-SPECTRUM-EXPORT.md#sp-4a-02--게시-체크포인트-감사-2026-11-06)

**2026-11-06 · SP-4A-01 — FIRST SPECTRUM MP4 PASS (생성 fixture 자동 검증·미커밋).** 기존 SubtitleExporter의 reader/420v compositor/writer에 한 프레임씩 비동기 spectrum 준비를 연결했다. 별도 encoder·preview clock 없이 공통 FFT/renderer와 immutable source snapshot을 사용한다. `#if DEBUG` internal API + 명시적 gate/시험 deadline만 허용하며 일반 spectrum rejection·이미지 제한·schema는 유지한다.

생성 FHD30 H.264/AAC MP4 12초/360장 전체 decode·정확한 k/30 PTS·영상 표식 통과. video→spectrum→subtitle의 별도 Y/CbCr 수식 비교 오차0, 자막120/240 경계 포함 검증. sourceIn1초 PCM 오차0, AAC frame RMS 최대0.00197914, 독립 DFT220/440/880Hz 및 slow/fast/medium 펄스8/16/12 통과. 취소·쓰기 실패·원본 소실·시간 제한·승격 충돌에서 기존 출력/원본 보호 및 현재 temp5개 정리, worker drain, 일반 자막 export360장 회귀 통과. Engine Debug·최종 CLI·통합·독립 DFT exit0; 중간 fixture/하네스 실패는 보존했다.

**OWNER MANUAL DEFERRED — NOT PASS.** Stage4 전체/공개 export·이미지-spectrum·pure-audio·다중 spectrum·full Release·장기/모든 native I/O 취소 타이밍은 미검증이다. 기존 Stage3C-2 preview 한계도 남는다. 시작18.160GiB → 최종 약18.43/20GiB, 기존 산출물 삭제 없음. HEAD/upstream/live remote `a8abc89a3433918478ce3957bc71c802e2f63d7b`, main 불변, index 비어 있음. 소유자 데이터 수정·공개 활성화·staging/commit/push 없음. 다음 권고는 **SP-4A-02 export checkpoint audit**다. [구조·정확한 파일·생성 미디어·검사/중간 실패·재현·자원·한계](diagnostics/SP-4A-01-SPECTRUM-EXPORT.md)

**2026-11-06 - SP-3C2-40: STAGE 4 CONTRACT READY**

영상 backed·lead-in·공백·꼬리·pure-audio, 내부 image-covered/gap/tail·mixed, 선택 계보/시간 매핑, proactive renewal은 구현 및 해당 자동 fixture 검증 범위다. 과거 영상·공백·꼬리 제한 수락만 유지하고 **최신 통합판 OWNER MANUAL DEFERRED**다. 전체 Stage 3C-2 수락은 미완료다.

시작/전환 UX 공백, 느린 access validation starvation, large-catalog, 간헐 image player-layer, full Release app, 장기/물리 timing은 남는다. B는 Stage4 설계·제한된 prototype의 일괄 차단 사유가 아니다. 공유 매핑 C가 새로 발견되면 수정 전 구현 진행을 재평가한다. 최종 release 수락과 prototype 진입은 다르다.

이번 시작 관리량19,041,872KiB(약18.160GiB), 여유 약1.840GiB. 문서 수 KiB만 추가하며 새 빌드/대형 산출물/삭제 없음. 미래 작업은 기존 fixture/엔진 바이너리 재사용, 단일 job, 제한 APFS scratch와 build/cache 포함 사전 예산,20GiB 도달 전 중지 계획이 필요하다. 용량 부족 시 별도 승인된 좁은 cache 정리 또는 증거 의존성 검토 후 artifact 재배치/이미지 관리안을 제안하되 이번에 수행하지 않는다.

다음 권고는 이 체크포인트의 검토·게시 작업을 별도 지시로 수행한 뒤, 본 계약의 비동기 frame bridge/메모리 계수를 구체화한 첫 Stage4 구현 작업이다. 이번에 export rejection을 제거하거나 export를 구현하지 않았다.


[SP-3C2-40: boundary audit and proposed export contract](diagnostics/SP-3C2-40-EXPORT-CONTRACT.md)

**2026-11-06 · SP-3C2-35 — PUBLICATION READY (감사·미커밋).** 선행 갱신과 Debug trace를 전체8개 후보로 감사했고 중대한 게시 차단 결함을 발견하지 않았다. 소스5개·앱·증거 지문을 확인했으며 이번 변경은 문서3개뿐이다. 아래 자동 결과는 SP-3C2-34 과거 실행이며 새 빌드/기능 테스트는 없다. TTL1초/선행100ms는 잠정 B 정책이고, 현재 유효 lease만 pending 중 유지한다. 실패는 MainActor 처리 시 즉시 철회하고 만료는 실행 가능한 tick에서 차단한다. trace는 Debug·명시적 기록,8,192개/2MiB 제한으로 보존 가능하며 다중 store/spectrum 상관·무오버헤드는 보장하지 않는다. 비교 미확인8개, 느린 검증 starvation, 과거 이미지 player-layer 간헐 문제·OS 철회·장기/물리 지연·전체 Release 앱 차단은 남는다. **OWNER MANUAL DEFERRED — NOT PASS.** Stage 3C-2 전체 수락과 Stage4 export 미완료. 관리 약19.48/20GiB, index 비어 있음, 삭제/staging/commit/push 없음. 다음 개발 권고는 공백/꼬리 경계3개 timing/분석 지연 진단이다. [계약·trace 경계·게시 감사](diagnostics/SP-3C2-28-IMAGE-SPECTRUM.md#sp-3c2-35--선행-갱신debug-trace-게시-감사-2026-11-06)

**2026-11-06 · SP-3C2-34 — PROACTIVE RENEWAL PASS (자동 검증·미커밋).** 게시 HEAD/upstream `844f2e485c0873bd875a0ae865cf0e151cb166e3`. 승인된 잠정 TTL1초/선행100ms를 적용했다. 기존 lease는 갱신 pending 중에도 원래 만료 전까지 허용하며, 성공은 시작+1초 이전·동일 컨텍스트에서만 게시한다. 실패/무효화는 즉시 철회하고 worker는 취소 후 종료까지 슬롯을 유지한다. 시작 간격0.9초, 실패/만료 성공 뒤1초 제한은 교체·무효화에도 유지한다. 기존 Debug 계측 보존. 새 signed 재생135/135·픽셀40·자막1800/1800·FFT/layer1792/1800, 선행 갱신70회에서 접근 갱신에 의한 layer 제거0회. 초기5개와 공백/꼬리 경계3개 미확인 표본은 남는다. 계약19/19·접근16/16·합성 지연3/3·controller92/92·overlay58/58·eligibility32/32/gate-off3/3·오디오37/37·lead37/37·gap46/46·tail23/23, 보존 엔진 Debug/Release 새 실행39/39씩. 1.1초 지연의 starvation은 fail closed로 남으며 무공백/물리 scan-out/지속 접근을 보장하지 않는다. **OWNER MANUAL DEFERRED — NOT PASS.** 관리 약19.48/20GiB, index 비어 있음, 정리·staging/commit/push 없음. 다음은 선행 갱신 체크포인트 감사다. [정책·검증·실패 보존·남은 범위](diagnostics/SP-3C2-28-IMAGE-SPECTRUM.md#sp-3c2-34--선행-이미지-접근-갱신-2026-11-06)

**2026-11-06 · SP-3C2-29 — PUBLICATION READY (내부 체크포인트 감사·미커밋).** 전체8개 후보 감사에서 중대한 차단 결함을 발견하지 않았다. 이번에는 문서3개와 읽기 전용 증거 재집계만 수행했으며 아래 자동 PASS는 SP-3C2-28 과거 실행이다. “빈17개”는 비교 미확인 표본으로 정정한다: 초기 접근 차단5, FFT 일치/layer 불일치3, 결과 비교 미확인2, currentFrame 없는 valid-access7. 비초기12개의 정확한 원인·실제 layer 존재는 로그로 확정할 수 없고 UX 위험이 남는다. 1초는 시작 시각 기준 TTL이며 작업 timeout이 아니다. 느린 catalog는 starvation, 외부 철회는 다음 검사까지 지연될 수 있다. **OWNER MANUAL DEFERRED — NOT PASS.** Stage 3C-2 전체 수락과 Stage4 export는 미완료다. 관리 약18.52/20GiB, index 비어 있음, 소스5개·제외4개·복구 refs·과거 실패 보존. staging/commit/push 없음. 다음은 lease/tick/outcome/layer 연결 관찰을 통한 비초기12개 원인 검증이다. [17개 상세 분류·정책·게시 감사](diagnostics/SP-3C2-28-IMAGE-SPECTRUM.md#sp-3c2-29-체크포인트-감사-2026-11-06)

**2026-11-06 · SP-3C2-28 — IMAGE SPECTRUM INTEGRATION PASS (자동 검증·미커밋).** 기준 HEAD/upstream/live remote `6c358e650f528b9264186c769875cce2da4b4951`, main 불변. 게시된 설치 계약에 현재 원본 접근의1초 bounded lease를 추가했다. MainActor 조회는 파일 I/O 없이 한 worker만 요청하고, 취소된 worker도 종료까지 슬롯을 유지한다. 기존 이미지 전체 probe/scope·실제 읽기를 재사용하며 item/composition/session/generation/access revision/serial을 완료 뒤 재검사한다. pending/실패/만료는 비운다. 이미지/영상 covered 구간은 확인된 합성 출력 PTS를 유지하고, 시각 클립 없는 공백/꼬리만 활성 선택 오디오와 유효 item time을 쓴다. 설치 성공도 lease도 영구 파일 접근 보장이 아니다.

제품 변경 전 signed 기준 측정에서 이미지 covered FFT/레이어는 작동하고 공백/꼬리는0표본이었다. 최종 signed 자동 검사155/155(다섯 재생 fixture139 + 접근16), 원본 중앙 픽셀40지점·자막1800표본, FFT/레이어1783/1800 일치. 비교 미확인17표본을 보존했으며(원인 확정 범위는 SP-3C2-29 감사 참조) 무공백/물리 scan-out을 주장하지 않는다. 녹색 이미지→검정 공백→빨간 이미지/영상, seek/resume/end/replay·선택 해제·오디오 split/trim/move, 이미지 소실·POSIX 읽기 실패·WAV 소실·relink·늦은 item/project 교체를 검사했다. 같은 제품 로직 signed 회귀 controller92/92·overlay58/58·설치32/32/gate-off3/3·오디오37/37·선행37/37·영상공백46/46·꼬리23/23; 기존 엔진 바이너리로 이번 실행한 Debug/Release 각각39/39·이미지2/2, 종료모두0. 새 앱 경로의 전체 Release·대형 catalog 재검증 성능·장기/물리 지연·Stage 3C-2 전체 수락은 미완료다. **OWNER MANUAL DEFERRED — NOT PASS.** 관리18.52/20 GiB, 기존 앱/증거/미추적4개/복구 refs 보존, index비어 있음. 공개 이미지·export·schema·소유자 데이터 변경·staging/commit/push 없음. 다음 제안은 통합 체크포인트 감사다. [계약·기준/최종 측정·빈 표본·중간 실패·검증 경계](diagnostics/SP-3C2-28-IMAGE-SPECTRUM.md)

**2026-11-06 · SP-3C2-26 — PUBLICATION READY (감사·미커밋).** SP-3C2-25의 설치 검증 계약·생명주기·실제 8개 후보와 보존된 source/app/시험 증거를 대조했고 중대한 차단 결함을 발견하지 않았다. 이번은 문서 3개 갱신과 읽기 전용 감사이며 빌드/기능 재실행은 없다. 아래32/32(대기12 포함)·3/3·92/92·58/58·엔진39/39씩·이미지2/2는 SP-3C2-25 과거 실행이다. 설치 검증은 현재 원본 접근을 보장하지 않는다. 다음 통합에는 이미지 원본의 비동기 접근 확인과 선택 오디오 기존 검증, 완료 후 현재 설치 컨텍스트 재확인이 필요하다. **OWNER MANUAL DEFERRED — NOT PASS.** 기준 HEAD/upstream/live remote `1c61df249468af09a7e90daf82c8e510e9a06480`, main/원격 HEAD 불변. 관리17.62/20 GiB, index 비어 있음, 기존 미추적4개·복구 refs·앱/증거 보존. 이미지 fallback/공개 활성화·export·schema·소유자 데이터 수정·staging/commit/push 없음. 정확한 8개 파일 SHA-256/mode는 이번 최종 보고의 매니페스트를 따른다. [소유권·경쟁 조건·접근 한계·게시 감사](diagnostics/SP-3C2-25-IMAGE-ELIGIBILITY.md#sp-3c2-26-체크포인트-감사-2026-11-06)

**2026-11-06 · SP-3C2-25 — IMAGE ELIGIBILITY CONTRACT PASS (자동 검증·미커밋).** SP-3C2-22 게시 후 기준 HEAD/upstream/live remote는 `1c61df249468af09a7e90daf82c8e510e9a06480`, main은 `44943eadabdf5a37d5242d614e7279813126dfde`다. SP-3C2-23/24에서 확인한 설치 소유권/API 차단을 해소했다. `ProjectStore`가 정확한 item/composition·project session·generation·access revision에 묶인 비공개 증거를 만들고 읽기 전용 상태를 제공한다. 전체 이미지 검사와 초기 seek 완료 뒤에만 설치 검증을 인정하고 재빌드·실패·교체·알려진 접근 변경을 거부한다. 같은 계획의 일반 seek는 증거를 유지한다. **설치 당시 검증이며 현재 파일 접근 가능성 보장이 아니다.** 미래 fallback의 live-access 조건은 별도 검증이 필요하다. controller의 이미지 제외는 유지한다.

최종 signed Debug 계약32/32(대기 단언 포함), runtime gate-off3/3, controller92/92, overlay58/58; 보존 엔진 Debug/Release 각각39/39·이미지 Debug2/2, 종료 코드 모두0. 새 계약의 Release 앱 실행·broad Release 빌드는 하지 않았다. 관리 할당량17.62/20 GiB(증가0.36), 기존 앱·증거·미추적4개·복구 refs 보존. **OWNER MANUAL DEFERRED — NOT PASS.** 이미지 fallback·공개 이미지·spectrum export·schema·소유자 데이터 변경·staging/commit/push 없음. 다음 제안은 이 계약의 체크포인트 감사 후 이미지 통합에서 필요한 live-access/오디오 시각 조건을 별도 검증하는 것이다. [계약·상태표·전환·검증 경계](diagnostics/SP-3C2-25-IMAGE-ELIGIBILITY.md)

**2026-11-06 · SP-3C2-21 — PUBLICATION READY, 감사·미커밋.** 오디오 전용 구현·검사 네 파일과 문서 두 파일의 전체 변경 및 SP-3C2-20 증거를 대조해 중대한 차단 결함을 발견하지 않았다. 당시 최종 소스/앱/fixture 지문과 strict 서명이 일치했다. 아래 37/37·92/92·34/34 및 호환/엔진 결과는 **이전 SP-3C2-20 자동 증거 재사용**이며 이번 기능 테스트·빌드는 없다. **OWNER MANUAL DEFERRED — NOT PASS.** 자동 레이어 내용/배경 속성 검증을 화면 scan-out·실제 청취 수락으로 해석하지 않는다. [감사·Debug 주입 경계·게시 범위](ROADMAP.md)

기준 branch `feature/subtitles`, HEAD/upstream/live remote `d2e1e7c2ed61d07913e41d5a69feb8b7dbea0f54`, main `44943eadabdf5a37d5242d614e7279813126dfde`. 게시 후보 6개 모두100644, 전체 SHA-256은 SP-3C2-21 최종 매니페스트 참조. 이번 수정은 이 두 문서뿐이며 index·소스·기존 미추적4개·복구 참조 보존. 관리 산출물17.26/20 GiB, 정리/재빌드 없음. Stage 3C-2 통합·내부 이미지 공백/꼬리·export·전체 Release·장기/물리 지연은 미완료이며 과거 경계 빈 표본·재개 깜빡임·이미지 레이어 문제를 보존한다. 다음 제안은 별도 내부 이미지 공백·꼬리 검토다.

**2026-11-06 · SP-3C2-20 — PURE AUDIO PREVIEW PASS, 자동 검증·미커밋.** 영상·이미지 없는 12초 WAV 프로젝트에서 기존 AVPlayer 시각으로 선택 계보 스펙트럼을 표시한다. 영상 트랙·carrier·독립 시계 추가 없이 기존 검정 배경과 자막 경로를 사용한다. 원본 접근·취소·캐시 상한과 영상 경로를 유지했다. **OWNER MANUAL DEFERRED — NOT PASS.** [변경 전 측정·구현·중간 실패·회귀와 한계](ROADMAP.md)

이번 signed Debug 컨트롤러 92/92·오디오 전용 37/37(분할/트림/이동 후 FFT/레이어 포함), 자막 34/34, missing-lineage 별도 34행, 영상 7/7·선행 37/37/픽셀9·공백46/46/픽셀9·꼬리23/23·영상전용19/19·정지오버레이58/58. 기존 엔진 바이너리로 새로 실행한 집중 Debug/Release 각각39/39·이미지2/2. 기준 HEAD/upstream `d2e1e7c2ed61d07913e41d5a69feb8b7dbea0f54`; staging/commit/push, 소유자 데이터·schema 수정, export 구현, 공개 이미지 활성화 없음. 관리 산출물 약17.26/20 GiB, 기존 앱·증거·미추적 파일·복구 참조 보존. 기존 문서의 오디오 전용 미지원은 과거 상태다. 내부 이미지 공백·꼬리와 Stage 3C-2 통합 수락, 전체 Release 컴파일·장기/물리적 지연 검증, MP4 spectrum export는 남는다. 다음 제안은 별도 내부 이미지 공백·꼬리 slice다.

**2026-11-06 · SP-3C2-18 — PUBLICATION READY, 미커밋.** 첫 영상 전 선택 오디오 스펙트럼은 **AUTOMATED PASS / OWNER MANUAL DEFERRED**다. 소유자가 수동 수락을 유예했으며 선행 구간의 육안·청취 PASS는 없다. 유효한 AVPlayer 항목 시각과 활성 선택 계보로 검정 lead-in을 갱신하고 첫 영상부터 확인된 영상 출력 시각으로 복귀한다. 원본 접근·취소·오래된 결과 차단·요청/캐시 상한은 유지된다. [정확한 감사 범위와 증거 분류](ROADMAP.md)

SP-3C2-16 보존 결과를 재사용했다: signed Debug 선행 37/37·픽셀 9/9, 영상 구간 7/7, 공백 46/46·픽셀 9/9, 꼬리 23/23, 영상 전용 19/19, 자막 34/34, 컨트롤러 89/89, 정지 오버레이 58/58; 엔진 집중 Debug/Release 각각 39/39·이미지 2/2. 최종 lead/gap/tail/controller rerun과 앞선 signed 회귀를 구별한다. 이번에는 저장 로그/fixture·소스 대응과 서명·정적 검사만 확인했고 기능 테스트/빌드를 새로 실행하지 않았다.

**OWNER ACCEPTED PREVIOUS SLICES:** 영상 구간·오디오 꼬리·내부 영상 공백. **STILL INCOMPLETE:** 순수 오디오 프로젝트, 내부 이미지 공백·꼬리, Stage 3C-2 통합 수락, 스펙트럼 MP4 export, 전체 Release prototype 컴파일, 장시간 타이밍/누락률, 물리적 A/V 지연. 기존 경계 빈 표본·재개 깜빡임·이미지 레이어 간헐 실패는 아래 기록대로 보존한다. 전체 Stage 3C-2 완료가 아니다.

기준 branch `feature/subtitles`, HEAD/upstream/live remote `3990f2804ce0cc59cee254b46c1b5a373badddd8`, main `44943eadabdf5a37d5242d614e7279813126dfde`. 게시 후보는 네 Swift 변경과 이 문서/ROADMAP 총 6개(100644), SHA-256은 SP-3C2-18 최종 보고 참조. index 비어 있음, 기존 미추적 파일과 복구 참조 보존, 관리 산출물 16.58/20 GiB. staging/commit/push·소유자 데이터 수정·export 구현·공개 이미지 활성화 없음. 다음 개발 제안은 별도 승인된 순수 오디오 프리뷰 구성/선택 소스 slice이며 lead-in 수동 수락은 계속 유예다.

**2026-11-04 · SP-3C2-14.** 영상 재생 구간(SP-3C2-05), 마지막 영상 뒤 오디오 꼬리(SP-3C2-09), 영상 사이 공백과 다음 영상 복귀(SP-3C2-13)는 각각 소유자가 보고 들으며 승인했다. 공백 프로젝트에서 영상 A → 검정 → 영상 B 전환, 선택 WAV와 막대, 자막과 탐색·종료·재시작을 확인했다. 6초 정지 후 재개할 때 약간 깜빡인 느낌은 소유자가 수용했으며 원인은 미확인이다. 별도 자동 검사에서는 4.006695초의 빈 레이어, 4.010255초의 올바른 프레임 120, 8.002645초의 영상 B 첫 픽셀을 기록했다. 이전 꼬리 검사에서도 8.003941초에 빈 표본이 있었다. [범위별 소유자 관찰과 자동 증거](ROADMAP.md)

SP-3C2-14 당시 Stage 3C-2 전체 통합 검증은 남아 있었다. 순수 오디오 프로젝트, 첫 영상 전의 선택 오디오, 내부 이미지 프리뷰의 공백·꼬리와 스펙트럼 MP4 내보내기는 미지원이다. 전체 Release 프로토타입 컴파일은 차단돼 있고 장시간 타이밍·누락률 및 물리적 소리·화면 지연은 미측정이다. 이미지 원본 복귀 직후 플레이어 레이어의 과거 간헐 실패는 원인 미확인이다.

**2026-11-03 IMG-CP-14F · 내부 체크포인트 PUBLICATION READY.** CP-14의 이동 원본 Undo 불일치와 CP-14R의 두 번째 읽기 실패는 각각 RELINK-05/06에서 수정됐고 두 원래 시퀀스를 다시 통과했다. Debug·Release 각각 51/51, 서명 앱 71/71, scope 12/12. 소유자 네이티브 재연결과 마우스 Undo/Redo는 이전 관찰이며 이번 캡처는 자동 검사다. 가용성은 프리뷰 재검증 때 갱신된다. 공개 게이트는 꺼져 있고 장기·외장 볼륨·OS 권한 변경은 미검증이다. [최종 감사와 24개 후보](diagnostics/IMG-CP-14F-FINAL-AUDIT.md)

**IMG-RELINK-06 · 두 번째 읽기 일관성 통과.** probe 직후 원본을 이동시킨 CP-14R 단언이 Debug·Release에서 모두 통과했다. 확인된 소실·권한 거부·교체만 해당 참조의 가용성을 낮추며, 같은 원본의 디코드·자원 오류와 확인 불가 상태는 프리뷰 오류로 남는다. 서명 앱에서 경고 행과 빈 표시 버퍼, 원본 복구 뒤 정상 행과 빨간 프레임을 확인했다. 두 차단 매니페스트는 이전 기록이며 게시 전 새 감사가 필요하다. [재현 및 검증](diagnostics/IMG-RELINK-06-SECOND-READ.md)

**IMG-CP-14R · 게시 보류.** 이전 CP-14의 이동 원본 Undo 불일치는 RELINK-05 수정 뒤 재감사에서 정상화됐다. 서명 앱 66/66, 원본별 scope 12/12이며 소유자 마우스 Undo/Redo 확인은 RELINK-03 수정판의 관찰이다. 가용성은 기존 프리뷰 재검증 시 갱신한다. 이번 Debug·Release 검사에서 probe 성공 직후부터 디코드 전까지 원본이 이동하면 디코드 실패 뒤에도 마지막 가용성이 true인 별도 결함을 재현했다. 공개 게이트는 꺼져 있다. 2048 px 초과·장기 세션·외장 볼륨·OS 권한은 미검증이며 자막·스펙트럼·WMO 진단 컴파일 차단, 스펙트럼 Stage 3C-2/4 미구현 상태를 유지한다. [재감사 결과와 새 후보 목록](diagnostics/IMG-CP-14R-RELINK-RE-AUDIT.md)

**2026-11-02 IMG-RELINK-05 · 이동 원본 Undo 일관성 통과.** 열린 세션에서 이동한 이미지의 원본 검증 결과를 현재 참조의 가용성과 Undo 복원 정보에 반영했다. 서명 앱에서 Undo의 누락 경고·빈 화면, Redo의 정상 행·교체 프레임, 원위치 복구 후 재검증을 확인했다. CP-14 매니페스트는 이전 차단 시점 기록이며 게시 전 최종 재감사가 필요하다. [재현·수정·검증 기록](diagnostics/IMG-RELINK-05-MOVED-SOURCE.md)

**2026-11-02 IMG-CP-14 · 게시 보류.** 내부 JPEG/PNG 재연결, 소유자 마우스 Undo/Redo, 프리뷰 전용 오류 분리 및 누락/교체 행 구분을 감사했다. 열 때부터 누락된 프로젝트는 통과했으나 열린 세션에서 원본이 이동한 뒤 Undo하면 프리뷰 오류와 일반 교체 행이 함께 남는다. 파랑 G=51은 원본 PNG와 일치하며 원래 임계값 실패를 보존했다. 공개 게이트는 꺼져 있고 고해상도·장기 세션·OS 권한 변화 및 스펙트럼 Stage 3C-2/4는 미검증 또는 미구현이다. [감사 결과와 증거 구분](diagnostics/IMG-CP-14-RELINK-AUDIT.md)

**2026-11-02 IMG-RELINK-04 · 미디어 목록.** 소유자가 IMG-RELINK-03 수정판에서 마우스 메뉴 Undo/Redo 동작을 확인했다. 재연결 성공 뒤에도 남던 주황 배경은 사용 가능한 이미지까지 경고 영역에 포함한 표시 오류였다. 이제 누락 행에는 재연결, 사용 가능한 이미지에는 교체를 표시한다. 생성 프로젝트로 누락·취소·실패·성공·Undo/Redo·저장 후 다시 열기의 목록 상태를 확인했다.

**2026-11-02 IMG-RELINK-03 · PARTIAL.** 재연결 메뉴 Undo의 마우스 이벤트 접근과 프리뷰 오류 소유권을 수정했다. 생성 PNG의 실제 파랑 G는 51이었다. 서명 앱 메뉴 항목 호출과 키 이벤트는 통과했고 소유자 마우스 재확인은 남았다. [수정 기록과 검증 절차](diagnostics/IMG-RELINK-03-CORRECTIONS.md)

**2026-11-01 IMG-RELINK-01 — GATED IMAGE RELINK PASS(미커밋, 자동 검증 한정):** [구현·검사·실패와 한계](diagnostics/IMG-RELINK-01-GATED-RELINK.md). 기준 HEAD/upstream `0f32bd6`, main `44943ea`. 내부 compile+runtime 게이트에서 JPEG/PNG 재연결 UI, 크기/방향 변경 확인, 독립 scope·원자적 후보 교체 및 undo/redo의 원본/bookmark 복원을 연결했다. UUID·편집·오디오/자막/spectrum 보존, 기존 엄격한 probe와 잠정 제한 유지.
- 새 Debug/Release 엔진 각각 **43 PASS·FAIL/SKIP0·exit0**, 정상 signed Debug 앱 **19 PASS·scope7/7·exit0**, 앞선 runtime-off **2 PASS**. 새 원본의 preview/짧은 export 반영 확인. Native Open 취소는 도구 자동 조작이며 소유자 패널 관찰이 아니다.
- 소유자는 이번 자동 검증만 선택했다. 실제 파일 선택·크기/방향 승인·재연결 후 새 프로세스 Save/Open은 **owner NOT RUN**. 중간 fixture 오류·launcher timeout과 후속 정상 실행 기록을 보존한다. 장기 반복 재연결의 session-owned scope 누적·외장 볼륨·OS 권한 변화·특정 GPU race는 미검증이다. 공개 활성화·형식9 schema·spectrum 구현 변경 없음. 아래 과거 미구현/감사 기록은 당시 상태로 보존한다.

**2026-11-01 IMG-CP-12 — 창·export 안전·bookmark 통합 체크포인트 감사(미커밋), PUBLICATION READY:** [감사·증거 경계](diagnostics/IMG-CP-12-CHECKPOINT-AUDIT.md), [정확한 11개 manifest](diagnostics/IMG-CP-12-MANIFEST.txt). 기준 HEAD/upstream `faace37`, main `44943ea`. 공개 이미지 지원 완료나 공개 활성화 승인이 아니다.
- 창: WINDOW-01의 정상 signed Debug 자동 표시·반복 Cmd+N·최소화/숨김 복구·dirty Cancel·단일 editor 검증을 재사용한다. 원래 zero-window 실패와 중간 실패는 보존한다. 개인 Spaces/외부 모니터 조합 전체를 검증한 것은 아니다.
- Export: EXPORT-02의 owner native import/save/reopen/export·영상/음성 수락에 더해 [SAFETY-01](diagnostics/IMG-SAFETY-01-SIGNED-EXPORT.md)의 실제 인코딩 약80% 취소·기존 출력 해시 보존, 대치 성공·패널 취소를 구별한다. signed 자동6개 시나리오와 GPU active/resources/admission 0, 세션 scope1→0 관측은 한정 증거이며 특정 GPU command in-flight race나 OS 전체 scope 수 증명이 아니다.
- Bookmark: [BOOKMARK-01](diagnostics/IMG-BOOKMARK-01-CROSS-PROCESS.md) owner A 종료→새 B에서 native Open/Save As 후 JPEG/PNG/WAV·자막·UUID/편집 값 및 bookmark 포함 파일 바이트 동일. 이후 발견한 fallback의 이전 세션 접근 빌림 결함은 독립 candidate scope 획득으로 보정했다. 수정 후 signed34 assertions 및 실제 정상 종료38 starts/38 stops/active0, FileGuard21 PASS를 재사용한다. owner A/B는 보정 전 앱이며 보정 후 native 패널 재실행으로 표시하지 않는다.
- 이번 감사: Debug 엔진37 PASS·FAIL/SKIP0·exit0. 보존된 최종 앱8개 파일 해시와 strict 서명·sandbox entitlement 재확인. 앱 재빌드·GUI·export·Release·GPU benchmark·blocked subtitle/spectrum/WMO diagnostic은 NOT RUN. 소스 변경 없이 문서/manifest만 정리했다.
- 남은 경계: provisional encoded8MiB·2048px·4,194,304pixels·추정 decode128MiB, upload64MiB·동시8층; 이미지 relink UI 없음(누락 경고의 과거 일반 preview 미지원 문구도 남음). subtitle/spectrum/WMO compiler blocker, Stage3C-2 미구현·Spectrum Stage4 export 미지원, 장기/외부·네트워크 volume/권한 회수/전원·디스크 장애·모든 GPU race 미검증. 내부 compile+runtime gate 유지. 아래 날짜별 미해결·PARTIAL/BLOCKED 기록은 당시 결과다.

**2026-11-01 IMG-WINDOW-01 — WINDOW AUTO-PRESENTATION PASS(미커밋, 격리 정상 Debug 한정):** [원인·중간 실패·최종 검증](diagnostics/IMG-WINDOW-01-AUTO-PRESENTATION.md). 실제 launch 완료 시 AppKit 창0 상태와 zero-window reopen callback을 확인했다. 기존 helper는 창 생성 없이 붙은 창만 표시하고, delegate는 기본 reopen까지 차단했다. 동일한 SwiftUI `main` scene action을 초기 launch에 한 번 연결하고 nil-window default reopen 및 실제 최소화 상태를 처리했다. 프로젝트 reset/저장 보호·renderer/export·schema 변경 없음.
- 최종 정상 signed Debug 빌드 exit0, 기존3GiB/4GiB·jobs1 한도 준수. trace/selftest/image gate 인자 없는 새 격리 실행과 같은 suite의 reset 없는 재실행에서 실제 편집기 visible/key/main·응답성 확인. 반복 Cmd+N·최소화/숨김 New Project·dirty 취소, 재열기 시 세션 유지와 main 편집기1개 확인. OS sharing helper를 중복 편집기로 세지 않는다.
- 새 Debug 엔진19 PASS, 정상 앱 FileGuard21 PASS(패널 대체와 실제 NSAlert), 영상 상태5/캡처14 PASS, 이미지 gate-on7/gate-off2 PASS. 실제 Save 패널은 표시 후 취소만 했으며 자동 저장 승인은 없다. Release·blocked subtitle/spectrum/WMO diagnostic 재시도 없음. 소유자 개인 환경의 다른 Spaces/외부 모니터·장기 복원 조합은 추가 확인 경계다. 아래 과거 자동 창 미해결 표시는 당시 결과로 유지한다.

**2026-10-31 IMG-CP-10 — 내부 이미지 export 체크포인트 감사(미커밋), PUBLICATION READY:** [감사·증거 분류](diagnostics/IMG-CP-10-CHECKPOINT-AUDIT.md), [정확한 19개 manifest](diagnostics/IMG-CP-10-MANIFEST.txt). 기준 HEAD/upstream `65c4d87`, main `44943ea`. 공개 이미지 지원 완료나 활성화 승인이 아니다.
- **구현/자동 검증:** 이미지 export는 기존 이중 내부 게이트 아래 공유 image-aware composition·자막 footprint·H.264/AAC Writer를 사용한다. 일반 영상 export 경로, 원본/대상 보호, 임시 출력 소유권, 취소/실패 처리를 보존한다. 이번 Debug 엔진 **69 PASS·FAIL/SKIP 0·exit 0**. 이미지/혼합 MP4·raw QA·음량/자막·legacy·spectrum 거부 포함. Release·정상 앱 재빌드·owner GUI 재검사는 이번 감사에서 NOT RUN이다.
- **이전 signed 앱/owner 수락:** [BUILD-03](diagnostics/IMG-BUILD-03-NORMAL-RECOVERY.md) 정상 Debug 빌드/앱 gate on·off 검증과 [EXPORT-02 한정 OWNER EXPORT ACCEPTANCE PASS](diagnostics/IMG-EXPORT-02-OWNER-ACCEPTANCE.md)를 구분한다. 소유자가 생성 JPEG/투명 PNG·음악·자막을 import하고 실제 native Save As·reopen·MP4 export·재생/청취했다. UUID·편집 값 유지, 두 출력150프레임/5초·전 PTS·Rec.709 SDR·AAC 확인, 표본 YUV 최소 PSNR54.24/40.54dB. 이번에는 보존 앱8개 해시와 서명/sandbox를 재확인했으며 GUI 수락을 재실행한 것은 아니다.
- **남은 경계:** owner 확인은 export 패널 취소까지이며 **인코딩 중 취소·대치 실패는 owner 미검증**(엔진 자동 검증과 구별). 장기 bookmark·제품 GPU cancellation/drain·자동 editor 창 생성, subtitle/spectrum diagnostic 및 WMO compiler blocker가 남는다. 자막 진단84개 원본 검사 본문 보존은 실행 PASS가 아니다. encoded8MiB·2048px·4,194,304pixels·추정 decode128MiB, upload64MiB·동시8층은 잠정 내부 제한이다. 공개 이미지 활성화·format9 schema 변경·Stage3C-2·Spectrum Stage4 export 구현 없음.
- 다음 제안: 자동 editor 창 표시 복구를 별도 bounded 작업으로 수행하고, 실제 앱 인코딩 취소/대치 실패와 scope/GPU drain 검증은 별도로 닫는다. 아래 날짜별 PARTIAL/BLOCKED는 당시 결과를 유지하며 현재 검증 범위는 이 요약과 후속 보고서를 따른다.

**2026-10-31 IMG-BUILD-03 — NORMAL APP BUILD PASS(미커밋):** [분류·빌드·실행·진단 제한](diagnostics/IMG-BUILD-03-NORMAL-RECOVERY.md). `SubtitleSelfTest`는 정상 실행 의존성이 없는 기존 개발 명령 전용이다. 첫 conditional만 별도 `OTF_SUBTITLE_DIAGNOSTICS`로 분리하고 원래 검사 본문·84개 ordered check 호출을 보존했다. 전용 target/scheme/build script와 기존 subtitle-test 명령을 연결했다.
- 정상 내부 Debug 빌드 **exit0 / 72.36초 / compiler peak 약1.27GB**. 최종 서명·sandbox entitlement 확인, 집중 엔진 **24 PASS·FAIL/SKIP0**. 실제 정상 signed 앱의 gated 이미지 MP47개·runtime-off2개 검사와 영상-only 상태5개/프레임14개 검사가 통과했다. 초기 시험 종료는 자체 export 완료 시트 때문에 막혔고, 격리 harness의 완료 시트 해제만 보정해 incremental build·정상 종료를 재검증했다. 제품 export 구현은 변경하지 않았다.
- **자막 diagnostic은 BLOCKED:** 실제 전용 빌드도 해당 primary에서 약3.24GB로 안전 중단(exit65), 원래 UI 검사는 NOT RUN이다. spectrum diagnostic/WMO host도 기존 blocker 그대로이며 재시도하지 않았다. 정상 앱 성공과 전체 진단 복구를 구별한다.
- Native Save/Open·bookmark·실제 음성·owner workflow·자동 창 생성·장기 GPU 취소/drain 검증은 남는다. 공개 이미지 활성화·spectrum export·형식9 schema 변경 없음. 다음 제품 작업 제안은 생성 fixture로 owner-operated native 패널을 포함한 signed 앱 image export 검증이다. 아래 IMG-EXPORT-01 PARTIAL은 그 작업 당시 기록이며 정상 빌드/제한된 앱 실행의 후속 보완은 이번 기록을 따른다.

**2026-10-31 IMG-EXPORT-01 — 내부 게이트 이미지 MP4 export 통합(미커밋), PARTIAL:** [구현·새 검증·실패·한계](diagnostics/IMG-EXPORT-01-GATED-MP4.md). 엔진은 기존 image-aware preview/Metal과 Reader→기존 자막 footprint→H.264/AAC Writer를 공유한다. 앱 export 진입점은 기존 compile+runtime 이중 게이트를 요구하며 기본 공개 경로는 꺼져 있다. 원본 source duration/frame count/SourceTiming·형식9 schema·probe 제한 변경 없음.
- **새 자동 검증:** Debug/Release 각각 관련67 PASS + 최종 export/preview6 PASS(중복 포함, 고유69, FAIL/SKIP0). 실제150프레임·5초 이미지 MP4와60프레임·2초 영상/이미지/음악/자막 MP4를 디코딩해 전 프레임 PTS·표본 Y/Cb/Cr을 비교했다. 무압축 raw/QA 계약과 H.264 손실 오차를 구분한다. 취소·writer 초기화 실패·기존 출력/원본 보호·spectrum 거부를 확인했다.
- **정상 앱은 미검증:** 단일-job 정상 Debug 빌드가 `SubtitleSelfTest.swift` primary의 약3.30GB footprint에서 안전 중단(exit65)됐다. 새 signed 앱 실행·native Save/Open·bookmark·실제 음성·제품 UI export/scope 검증은 NOT RUN/owner 대기다. 기존 앱은 복사·해시 보존했다. 한도 상향·테스트 제외·spectrum/WMO host 재시도 없음. 공개 이미지 지원이나 정상 signed export PASS가 아니다.
- 이미지 export는 **엔진 내부 게이트 경로만 한정 검증**, 앱 경로 소스 통합 뒤 빌드 blocker가 남는다. spectrum export·Stage3C-2·공개 이미지 활성화 없음. 기존 창 생성·두 compiler blocker·장기 GPU 취소/drain 한계도 유지한다. 다음은 정상 빌드의 해당 primary를 bounded 진단/복구한 뒤 준비된 generated-fixture 앱 검증이다.

**2026-10-31 IMG-CP-08 — gated persistence/import/preview 체크포인트 감사(미커밋):** HEAD/upstream `800f468`, main `44943ea`. [최종 감사·전체 목록](diagnostics/IMG-CP-08-CHECKPOINT-AUDIT.md), [정확한 manifest](diagnostics/IMG-CP-08-MANIFEST.txt). 제품 이미지 지원 완료나 공개 활성화 승인이 아니다.

- **구현:** 정상 앱의 transaction 기반 format-9 open/save, 이미지 없는 조건부 5–8 writer와 legacy 1–8 reader, 운영 still-image 편집을 연결했다. 내부 import와 image-aware Metal preview는 `OTF_IMAGE_IMPORT` 빌드 조건 + `-OTFEnableImageImport` 실행 인자를 모두 요구한다. 기본 공개 경로는 꺼져 있다. carrier는 AVPlayer timing 전용이며 이미지 모델에 duration/frameCount/SourceTiming을 만들지 않는다. 일반 planner/export의 전체 이미지 카탈로그 차단과 preview-only plan export 거부를 유지한다.
- **자동 검증과 과거 증거:** 이번 bounded Debug 엔진은 69 PASS·FAIL/SKIP 0·exit 0이다. Release는 이번 작업에서 NOT RUN이다. PERSIST-02의 Debug/Release 엔진 93·앱 10그룹 PASS, IMPORT-01 gate on/off 검사, PREVIEW-01R surface 보정·01G generation PASS·02R end/replay 회귀는 각각 당시 증거다. 과거 BLOCKED/PARTIAL/FAIL은 유지한다.
- **실제 정상 signed 앱 관찰(재실행 아님):** [PREVIEW-03R PARTIAL](diagnostics/IMG-PREVIEW-03R-NORMAL-SIGNED-VALIDATION.md)에서 JPEG/PNG/alpha, 150프레임, seek0/149·5초 종료/replay, mixed 영상/이미지, transform·split/trim, 자막·기존 paused spectrum, missing/unverified 거부, export 차단과 영상 전용 복귀를 관찰했다. 화면 관찰을 raw surface hash 일치로 바꾸지 않는다. 서명은 개발용 ad-hoc/sandbox이며 배포 검증이 아니다.
- **미해결/owner 대기:** 자동 editor 창 생성(03R에서 owner Window 메뉴 필요), native Open/Save·권한·재실행 bookmark 검증, 실제 스피커 음성, 정상 제품 GPU in-flight cancellation/drain 계측, spectrum diagnostics target 및 WMO app-host compiler 문제가 남는다. [BUILD-02 BLOCKED](diagnostics/IMG-BUILD-02-MEMBERSHIP-RECOVERY.md)와 [LAUNCH-01R 한정 PASS](diagnostics/IMG-LAUNCH-01R-WINDOW-PRESENTATION.md)를 구별한다. 정상 Debug 빌드 성공이 두 diagnostic 빌드 성공을 뜻하지 않는다.
- **제한:** JPEG/단일 PNG, encoded 8 MiB·최대 2048 px·4,194,304 pixels·추정 decode 128 MiB는 잠정 제한이다. 내부 preview는 FHD30·동시 시각 8층·이미지 upload 합계 64 MiB 한정이며 고해상도 정책·실제 장기 allocation 안정성 검증이 아니다. 이미지 export·이미지 재연결 UI는 미구현이다. Stage 3C-2·spectrum export 상태는 변경하지 않는다.

아래 날짜별 요약은 해당 작업 당시 상태다. 현재 구현/검증 범위는 위 IMG-CP-08과 개별 후속 보고서를 따른다.

**2026-10-30 IMG-IMPORT-01 — 개발 게이트 이미지 import(미커밋):** `OTF_IMAGE_IMPORT` 빌드 플래그와 `-OTFEnableImageImport` 실행 인자를 모두 요구하는 내부 JPEG/PNG 선택·검증·150프레임 삽입 경로를 추가했다. 기본 앱은 꺼져 있으며 mutation 진입점도 차단한다. [검증·한계·owner 절차](diagnostics/IMG-IMPORT-01-GATED-IMPORT.md).
- 운영 catalog/클립을 한 undo 단계로 반영하고 이미지 clip 편집·format-9 저장을 연결한다. 잠정 8 MiB·2048 px·4,194,304 pixels·추정 decode 128 MiB·직렬 검증 정책은 그대로이며 공개 제품 정책 승인이 아니다.
- 실제 서명한 원본 SwiftUI main 검증 번들의 Finder 경로에서 JPEG/불투명·알파 PNG 삽입과 scope 이관·북마크 생성, 손상 파일 거부·scope 해제를 관찰했다. 별도 source-built 검증 번들이며 이번 정규 Xcode 빌드는 시간 제한에 걸렸다. native Open/Save 패널 owner 검증은 남아 있다.
- **일반 공개 이미지 import는 활성화하지 않았다.** 이미지 목록/재연결 UI·제품 이미지 preview/export는 미구현이며 GPU renderer 통합도 없다. 미지원 preview는 기존 영상/overlay를 비우고 안내한다. Stage 3C-2·spectrum export 상태는 변경하지 않았다.

**2026-10-30 IMG-PERSIST-01 — 정상 format-9 persistence 통합(미커밋):** HEAD/upstream `800f468`, main `44943ea`. [transaction·scope·검증 기록](diagnostics/IMG-PERSIST-01-TRANSACTIONAL-PERSISTENCE.md).

- 정상 앱 `saveProject/writeProject/openProject`가 새 `ProjectPersistence` facade를 사용한다. 전체 카탈로그에 used/unused 이미지가 있으면 9, 이미지가 없으면 기존 조건부 5–8로 쓰고 legacy 1–8도 읽는다. 승인된 format-9 schema는 변경하지 않았으며 기존 `ProjectFile`은 legacy codec으로 유지한다.
- 저장 후보를 완전히 검증한 뒤 기존 Cocoa replacement-directory 관례와 same-volume rename으로 반영한다. 교체 전 실패·취소와 교체 후 확인 경고를 구별한다. 누락 이미지도 unverified 참조로 열고 다시 저장하며, 재연결 metadata/UUID 정책을 유지한다. 정상 이미지 재연결 UI는 아직 없다.
- **정상 image import UI·제품 GPU preview/export는 미구현/미지원**이다. 이미지 프로젝트를 열어도 이전 player item을 지우고 전체 카탈로그의 preview/export 게이트를 유지한다. Stage 3C-2·spectrum export 변경 없음.
- 이번 Debug/Release 자동 검증은 각각 엔진 93 PASS·앱 persistence 10개 그룹 PASS(FAIL/SKIP 0, exit 0)다. 실제 sandbox 권한 부여는 CLI와 동일시하지 않으며, source scope 소유권의 결정적 주입 검증과 실제 파일 transaction 검증을 구별한다. Owner Mac의 native Open/Save 패널·실제 sandbox/volume·전체 수동 workflow는 추가 검증이 필요하다. 소유자 실제 파일은 사용하지 않았다.

**2026-10-30 운영 이미지 모델 체크포인트 감사 당시 기록 — IMG-MODEL-05R / IMG-CP-06:** 당시 HEAD/upstream `faca371`, main `44943ea`. 아래 체크포인트는 IMG-CP-07에서 `800f468`로 게시됐다. 이후 정상 persistence 변경은 위 최신 기록과 구별한다. [감사·검증 결과](diagnostics/IMG-CP-06-CHECKPOINT-AUDIT.md), [정확한 공개 후보 manifest](diagnostics/IMG-CP-06-MANIFEST.txt).

- **엔진 still-image 편집 구현:** 원본 source duration/frame count 없이 명시적 stillImage 카탈로그와 visual Clip을 사용한다. 소유자 승인 범위의 기본 150프레임·최소 1프레임·sourceIn 0, trim/split/move/copy/ripple/undo를 지원한다. [04U 범위와 증거](diagnostics/IMG-MODEL-04U-OPERATIONAL-TIMELINE.md).
- **격리 format-9 adapter round-trip PASS:** used/unused·missing 이미지 참조, UUID·clip timing·transform·자막 효과·audio origin/lineage·spectrum·상대 경로/북마크를 보존한다. 저장된 참조와 runtime probe 검증을 분리하며 복원은 unverified 상태다. [05 BLOCKED](diagnostics/IMG-MODEL-05-ADAPTER-BLOCKER.md) 뒤 [05R 복원·호환성 보정](diagnostics/IMG-MODEL-05R-LOSSLESS-ADAPTER.md)을 기록한다.
- **정상 format-9 open/save는 비활성**, normal image import UI는 미구현이다. 이미지가 포함된 정상 저장·제품 preview/export는 전체 카탈로그 검사로 거부한다. [04S BLOCKED](diagnostics/IMG-MODEL-04S-OPERATIONAL-TIMELINE.md), [04T PARTIAL/Debug host crash](diagnostics/IMG-MODEL-04T-SAFETY-GATES.md), [04T-R host recovery PASS](diagnostics/IMG-MODEL-04T-R-DEBUG-HOST-RECOVERY.md)를 구별한다.
- **실제 Mac end-to-end 이미지 workflow는 미검증**이며 제품 이미지 지원 완료가 아니다. 제품 GPU preview/export 통합 없음. 이번 감사에서 Debug/Release 각각 엔진 86 PASS·앱 안전 검사 5 PASS(FAIL/SKIP 0, exit 0)를 새로 실행했다. 이전 GPU/sandbox 증거는 재실행하지 않은 별도 기록이다. 잠정 probe 제한은 확대하지 않았고 Stage 3C-2·spectrum export 상태도 변경하지 않았다.

**2026-10-30 GPU·image probe 체크포인트 준비 당시 기록 — IMG-GPU-02E / IMG-PROBE-05까지:** 당시 HEAD/upstream `e89534d`, main `44943ea`. 아래 격리 실험·probe foundation은 이후 `faca371`로 게시됐으며 제품 채택 승인은 아니다. [공개 준비와 정확한 manifest](diagnostics/IMG-CP-04-PUBLICATION-PREPARATION.md).

- [Metal feasibility](diagnostics/IMG-GPU-01-METAL-FEASIBILITY.md), accounting·lease 보정 후 [GPU-02D](diagnostics/IMG-GPU-02D-SUSTAINED-VALIDATION.md)의 제한된 offline 90/90·496.343fps, paced 90/90·deadline miss0/90을 기록했다. GPU-02D의 신세대 제출 누락은 [GPU-02E GENERATION RECOVERY PASS](diagnostics/IMG-GPU-02E-GENERATION-RECOVERY.md)로 보완했다. 한 Mac·고정 FHD SDR fixture·직접 buffer 시험이며 실제 제품 AVPlayer playback/export·장기 메모리 안정성은 미검증이다. 이전 BLOCKED/INCONCLUSIVE 기록은 보존한다.
- StillImageProbe는 정상 import와 분리된 내부 기반이다. [PROBE-02](diagnostics/IMG-PROBE-02-SCOPE-LIFECYCLE.md)의 손상 IDAT 수용은 [PROBE-03](diagnostics/IMG-PROBE-03-PNG-VALIDATION.md)에서 보정했고, [PROBE-04](diagnostics/IMG-PROBE-04-SAFETY-SANDBOX.md)의 trailing-byte 결함은 [PROBE-05](diagnostics/IMG-PROBE-05-EXACT-ZLIB-BOUNDARY.md)의 플랫폼 zlib 종료·잔여입력 검사로 보정했다. PROBE-04 실제 sandbox UI 회귀와 PROBE-05 자동 회귀는 별도 증거다. 과거 FAIL은 삭제하지 않는다.
- JPEG/단일 PNG·SDR sRGB·encoded8MiB·dimension2048·pixels4,194,304·추정decode128MiB는 **잠정 제한**이다. 전체 PNG 변형·JPEG 무결성·제품 준비 완료를 주장하지 않는다. 당시 이미지 media model·기본 지속시간·형식9는 소유자 결정 대기였다. 당시에는 normal image import·제품 GPU 통합·정상 형식9 open/save가 미구현이었다. 후속 구현은 위 IMG-CP-08 최신 기록을 따른다. Stage 3C-2와 spectrum export 상태는 기존 기록 그대로다.

**2026-10-29 이미지 CPU 실험 당시 요약 — IMG-B-OPT-01까지:** HEAD/upstream `8475ca7`, main `44943ea` 기준의 격리 실험이며 제품 채택 승인이 아니다.

- 범용 ProRes general-alpha cache는 **REJECT**([최종 alpha 조사](diagnostics/IMG1A-4-ALPHA-DECISION.md)). [sampling 계약](diagnostics/IMG1A-3-SAMPLING-PROPOSAL.md)은 미승인 제안이다. Candidate C는 **구조적 불확실성 / INCONCLUSIVE**([구조 gate](diagnostics/IMG-C-POC-1-HYBRID-STRUCTURAL-GATE.md)).
- Candidate B는 최초 admission/scheduler 제한과 수정 이력을 거쳐 **제한된 Reader Gate 1 PASS**([POC1R](diagnostics/IMG-B-POC-1R-BOUNDED-ADMISSION.md)). **AVPlayer 여섯 프레임 delivery PASS**는 제한된 관찰이다. 역사적 Gate 2 export **QUALITY FAIL**은 유지한다([POC2](diagnostics/IMG-B-POC-2-PLAYER-EXPORT-GATE.md)). [QA-02 canonical 재측정 PASS](diagnostics/IMG-B-QA-02-CANONICAL-REASSESSMENT.md)는 측정 경로를 바로잡은 결과이며 과거 FAIL을 전체 PASS로 바꾸지 않는다.
- [PERF-02 Debug 계측](diagnostics/IMG-B-PERF-02-CONTROLLED-INSTRUMENTATION.md)과 [PERF-03 최적화 Release 측정](diagnostics/IMG-B-PERF-03-RELEASE-ACCURACY-PERFORMANCE.md)을 구분한다. [PERF-04 DEADLINE FAIL](diagnostics/IMG-B-PERF-04-SUSTAINED-DEADLINE.md), [PERF-05 calibrated A/B 각각 3/90 deadline misses](diagnostics/IMG-B-PERF-05-DRIVER-TIMING-ATTRIBUTION.md)를 유지한다. [OPT-01](diagnostics/IMG-B-OPT-01-CPU-VECTORIZATION.md)은 정확도 유지·**의미 있는 성능 개선 없음**(image-active paired wall 개선 중앙값 0.53%, CPU 0.59%, 사전 5% gate 미달), 조건부 90-frame 시험 미실행이다.
- 이미지 import는 구현되지 않았고 Candidate B는 제품 승인·실시간 30fps 검증 완료 상태가 아니다. 당시 GPU 성능·실시간 합성·제품 통합은 미검증이었다. 후속 GPU 한정 결과는 위 최신 기록과 구별한다. 이미지 media model·기본 지속시간·프로젝트 형식 9는 소유자 결정 대기다. Stage 3C-2와 spectrum export 상태는 아래 기존 기록 그대로이며 이번 이미지 실험으로 변경하지 않는다. 격리 소스·문서는 미커밋이고 아래 IMG-1A 초기 요약은 당시 기록이다.

- **2026-10-27 IMG-1A 초기 기록:** HEAD/upstream `8475ca7`, main `44943ea`. 격리 이미지 캐시 실험은 **REVISE**, 제품 채택/이미지 import 완료 아님. ProRes alpha·출력 시간 검사는 통과했지만 색 품질·portrait 경계 관문 실패, 실제 AVPlayer 미검증. 생산 코드는 그대로이며 격리 테스트·문서만 미커밋. [증거와 최초 실패](diagnostics/IMG1A-STATIC-IMAGE-CACHE.md). 후속 소유자 결정 전 IMG-1·형식 9·3C-2 진행 없음. 아래는 이전 시점 기록이다.

- **2026-10-27 퇴출 복구 최신:** HEAD/upstream `8d33512`, main `44943ea`. 원본 blocker 실행 재현(57개 중 4 FAIL), mutation negative control 77개 중 6 FAIL, 정상 복원 뒤 **77/77·필수 회귀·Debug/Release PASS**. current 활성 구간당 1회 복구, nil 안정성, 8/8/16 MiB 유지와 명시적 budget failure. **READY WITH DOCUMENTED LIMITATIONS**, 구현 완료 후보 — 3C-2/연속 animation 미착수. 상세 정책·최초 실패·증거·제약은 [SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.18.1. 기존 변경/증거/refs 보존, staging/commit/push 없음. 아래는 이전 기록이다.

- **2026-10-27 Stage 3C-1:** HEAD/upstream `8d33512`, main `44943ea`. 비표시 video-output timing·bounded scheduling 기반 미커밋 구현, 새 검사 48/48·관련 회귀/Debug/Release 성공, 3C-1 구현 완료 후보(한계 포함). current/+2, pending 8·image 8/16 MiB, 취소 ack·stale 보호·전환 무효화. display link/연속 spectrum 표시는 3C-2에 남음. audio-only/tail unknown·실제 표시/4K 성능 미검증·기존 역사적 문제 유지. 자세한 정책·증거·다음 범위: [SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.18. Stage 3C 전체 완료 아님, commit/push 없음. 아래는 이전 기록이다.

- **2026-10-27 최종 owner 검증·체크포인트:** `feature/subtitles`, HEAD/로컬 upstream `5a09bc6`, main `44943ea` 유지. **READY WITH DOCUMENTED LIMITATIONS**(3B-1 한정). owner 보고: 경계 19/20/30/99/100/119/120·층 순서, Delete/Undo/Redo·rapid seek·고유 Desktop Save As 후 재실행/정확한 재열기·프로젝트 전환/복귀·앱 생성 D-S8 46/47/62/63 PASS. CLI fixture sandbox 실패도 보존. 기존 자동 증거 재사용만 했고 이번 검사/빌드 재실행 없음. 한계·코드 검토·13개 staging 제안은 [SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.17. manual relink 미확인·기존 실패 유지, 3C 미착수, Stage 3 통합/owner 검증 뒤 독립 Codex 리뷰 계획 유지. 이번 문서만 수정, stage/commit/push 없음. 아래는 이전 시점 기록이다.

- **2026-10-27 소유자 확인 정리 최신:** `feature/subtitles`, HEAD/로컬 upstream `5a09bc6`, main `44943ea` 유지. 소유자 보고로 19/20/30 표시·층 순서와 high/low 비교 부분 확인(Undo 추정 없음). 실제 TA 120 samples·video [0,120)/project 180이므로 120 검정은 정상 tail, 큰 질감은 source 내장. 새 overlay 58/58·수명 25/25·Debug/Release 성공, 제품 코드 수정 없음(추가 Debug 검사 4개). 남은 owner 전환/relink/rapid seek/Save As/D-S8 확인과 체크포인트 후보 판단: [SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.16. 전체 Stage 3 완료 아님·3C 미구현. 이전 CUA/실패/성능 기록 유지.

- **직전 continuation 기록(2026-10-27):** `feature/subtitles`, HEAD/로컬 upstream `5a09bc6`, main `44943ea` 그대로, 미커밋 수명 작업 위에 정지 overlay 연결. focused 54/54·수명 25/25·레인 98/98·영상 프리뷰(내부 5+프레임 16)·자막 시간 창 56/56·Debug/Release 성공. 확정된 최신 seek 완료에서만 그림을 보이며, 일반 Play→Pause 뒤에는 다음 seek 전까지 숨김. 레인·기하·source·경합·view/window teardown·scope 수명 재사용. CUA 화면 읽기 timeout으로 에이전트 실화면 정성 확인도 미완료. 고유 수동 프로젝트/Debug 앱 준비, 소유자 PASS 대기, 3B 전체 완료 아님. 세부와 고유 fixture 수동 절차: [SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.15.

- **직전 수명 부분 확인(2026-10-27):** `feature/subtitles`, HEAD = 로컬 `origin/feature/subtitles` = `5a09bc670c1143f622eb774d16e38d734e33a160`, main `44943ea`(fetch 없음). 3B-1은 coordinator 수명 관리만 부분 구현·미커밋이다. 후보 접근 검증 중 현재 프로젝트를 보존하고, 교체 확정 시 앱 완료 무효화→engine reset→옛 scope 해제→검증된 후보 scope 인계→현재 authorized media update. 수명 검사 25/25·엔진 관련 39/39 PASS. Debug·Release 빌드 성공, 기존 스펙트럼 레인 98/98 PASS. OpenFlow 두 실패는 변경 전 HEAD에서도 동일 재현(원인 미확정). 실제 spectrum 화면은 아직 없어 소유자 화면 확인 불가. 기존 앱 회귀 실패·빌드·한계·다음 작업은 [SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.14. 아래 SHA·"시작 안 함" 등은 당시 기록으로 보존한다.

- 작업 브랜치 `feature/subtitles`(2026-10-25 기준 마지막 커밋 `81fec31`, `origin/feature/subtitles`와 같음). `chore/pre-subtitle-stabilization`(끝 `de9be25`)과 `backup/2026-10-11-editor-work`(`d891f89`)는 이 브랜치의 조상이며 그대로 둔다(Git으로 확인). SP-1A 1단계·P-S1 (나)([SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15·§15.1)는 `81fec31` 위의 다음 체크포인트 범위다. `main`은 `44943ea` 그대로이며 소유자 지시 없이 머지하지 않는다.
- 2026-10-26 확인(2C-2 작업 때 갱신, Git으로 확인): SP-1A 체크포인트 넷이 게시되었다 — `bc174dd` 엔진·계보·형식 8, `81da6bd` 스펙트럼 레인 표시, `a5cd7d1` 2B 통합, `9dc4239` 2C-1 옮기기. HEAD = `origin/feature/subtitles` = `9dc4239`(앞뒤 차이 0/0, 이 확인 때 fetch 없음 — 로컬에 있는 원격 추적 값). 앞의 셋은 게시 전 작성자 메타데이터만 바꿔 다시 만든 커밋이고 처음 로컬 커밋 `024703f`·`e16bd5e`·`6d50a9b`와 트리가 같다(같은 내용, `git range-diff`로 확인 — 처음 커밋은 어느 브랜치에도 없음). 아래 문서의 처음 SHA는 그때의 기록으로 둔다. SP-1A 2C-2 트림([SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.10)은 `9dc4239` 바로 다음 체크포인트 커밋(2026-10-26 소유자 지시로 커밋·게시 — SHA는 `git log`)이다. 구현 선택 넷은 소유자 승인(DECISIONS 2026-10-26)(자동 검증, 소유자 수동 확인 기록 §15.10.1 — 최소 길이 제한은 관찰, 정확한 1프레임 경계는 자동 검사만; 체크포인트 준비 검토됨). Debug 자체 검사 다듬기 T-H1([SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.11 — 그 뒤 커밋 `47d591e`, `git log`로 확인). 3단계의 첫 하위 단계 3A-1 공개 그리기 입구(§15.12, 검토 뒤 고침 §15.12.1 — 그 뒤 커밋 `ca524a6`, `git log`로 확인). 3A-2 분석·프레임 조율 `SpectrumFrameCoordinator`(§15.13, 프레임레이트 고침 §15.13.1 — 30 fps만, 엔진만, 커밋 안 함 — 앱 연결·보이는 프리뷰 3B 남음). 남은 차례(각각 작업 지시가 있을 때): 3단계 움직이는 스펙트럼 프리뷰 → 독립 Codex 리뷰 → 2C-3 모양 UI → 4단계 내보내기 그리기. `main`은 `44943ea`.
- 이전 확인(2026-10-26, 2C-1 작업 때 — 기록 보존): 로컬 HEAD `6d50a9b`(2B 체크포인트, 그 앞 `e16bd5e` 2A·`024703f` 1단계·P-S1)는 `origin/feature/subtitles`(`81fec31`)보다 로컬 커밋 3개 앞서 있고 푸시하지 않았다. SP-1A 2C-1 작업([SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.9–§15.9.3)은 `6d50a9b` 위에서 했다 — 커밋 여부는 `git log`로 확인한다. `main`은 `44943ea`.
- 최근 커밋(2026-10-25): `81fec31` MultiLane 내보내기 시험 단계 시간·간헐 느림 기록 · `2df61f7` 엔진 한 색 스펙트럼 그리기·내보내기 점검 시험 · `f5f979f` 스펙트럼 분석·분석 일정 · `2efc0d7` 스펙트럼 설계·시제품·Debug 프리뷰 타이밍 실험 · `13e2088` DerivedData 내부 APFS.
- 이전 기준(2026-10-12 기록, 보존): 작업 브랜치 `chore/pre-subtitle-stabilization`(2026-10-12, `d891f89`에서 만듦, 기준선·CP-08 커밋). 이전 작업 브랜치 `backup/2026-10-11-editor-work`(`d891f89`, 원격과 같음)는 그대로 둔다. 그 전 기록: 브랜치 `backup/2026-10-11-editor-work`. 이 요약을 넣은 문서 정리 커밋의 바로 앞 커밋은 `51cef3c`(복사·붙여넣기)다. 그때 최근 커밋: `51cef3c` 타임라인 클립 복사·붙여넣기 · `9d14a9f` 프로젝트 저장·열기 패널 순서 수정 · `8b01322` 가져오기 진행 막대와 체크포인트 전 리뷰 수정 · `cc2724c` 편집기 작업 백업.
- 프로젝트 형식(`.ontheframe` JSON): `feature/subtitles`의 `81fec31`까지의 코드는 1–7 읽기, 내용에 따라 5(D-023)·6(자막, D-035)·7(켜진 자막 효과, D-040)로 쓴다. SP-1A 1단계(엔진, 2026-10-25)는 형식 8(스펙트럼 레인·스펙트럼·소리 계보)을 더했다: 그 값이 있을 때만 8(소리를 자르면 계보가 생김, P-S1 (나)), 1–8 읽기. 형식 8은 이전 앱이 열지 못한다(알림 UX는 따로 결정).
- 출력: 1920×1080 30 fps SDR H.264/AAC MP4.
- 빌드: `cd app && scripts/build.sh`(Debug, `$HOME/Library/Developer/ON-THE-FRAME/DerivedData/Build/Products/Debug/OnTheFrame.app` — 내부 APFS 전용 DerivedData, `app/scripts/derived-data.sh`, 2026-10-24부터). 자체 검사는 `app/scripts/*-test.sh`.

## 구현된 것(요약)

영상·소리 파일 가져오기(MP3는 실제 파일 미검증), 여러 영상·오디오 레인, 연결된 영상·소리, 자르기·트림·옮기기·빈틈 삭제·리플 삭제, 실행 취소·다시 실행, 영상 클립 크기·위치, 소리 클립·레인 음량·음소거·페이드, 타임라인 클립 복사·붙여넣기(단일 선택 + 연결된 짝, 앱 안 클립보드), 프로젝트 저장·열기·재연결·최근 목록, 가져오기·내보내기 진행 표시, 내보내기 진행률·취소·실패 처리·출력 보호. 자세한 것은 [ROADMAP.md](ROADMAP.md) §S.3.

## 최근 소유자 확인(정성, 소유자 보고)

- 처음 보고한 저장·프로젝트 열기 증상이 해결되었다(`9d14a9f`).
- 복사·붙여넣기 네 가지: 재생 헤드에 연결된 영상·소리 쌍 붙여넣기, 실행 취소·다시 실행, 같은 위치 반복 붙여넣기가 겹치지 않는 맞는 레인 사용, 편집 가능한 텍스트 칸의 텍스트 복사·붙여넣기(타임라인 그대로).
- 자동 검사나 리뷰어 관찰이 아니며, 개별 검사 항목 전체의 통과로 읽지 않는다.

## 다음 작업(D-028, D-029, 작업 지시가 있을 때만)

1. 단축키 목록 정리와 V·C 도구 전환(D-027: 흔히 쓰는 기본 단축키, 사용자 화면에 비교 상표 없음, 완전 호환 주장 없음).
   - 2026-10-11 완료(D-030, [app/README.md](../app/README.md) §27): 자동 검사 `tool-test` 32개·관련 회귀 통과(합성 이벤트). 소유자 수동 확인 다섯 가지 통과(소유자 보고). 앱 아이콘(§26)은 소유자가 지금 모양을 받아들였다.
   - 안정화 체크포인트(D-029) 진행: CP-01 해결(2026-10-12, CP-01 커밋, [app/README.md](../app/README.md) §28). 끌기 중 편집 멈춤 방지, 끊긴 끌기 취소(D-031), 옮기기 누름 대기가 초점 잃음 뒤 남던 결함 수정(§28.6). 자동 검사(합성 마우스, 실제 앱 비활성 포함) 통과, 소유자 손 조작 ⌘Tab 확인 통과(옮기기·프리뷰·트림·창 밖 놓기, 소유자 보고). 처음 실패의 원인은 결론 내리지 않았다.
   - CP-03·CP-02 해결(2026-10-12, CP-02·CP-03 커밋, [app/README.md](../app/README.md) §29): 알림·시트·패널 중 파일 명령을 끄고 막음, 레인 삭제 확인을 프로젝트 회차·레인·클립에 묶음. 자동 검사 `fileguard-test`와 소유자 손 조작 확인(§29.5) 통과.
   - CP-04 해결(2026-10-12, CP-04 커밋, [app/README.md](../app/README.md) §30): 재연결 확인 중 프로젝트 교체 요청 거절(D-032), 늦은 재연결 결과 거름, 겹친 재연결 막음. 자동 검사 `relinkguard-test` 통과. 소유자 수동 확인 통과(§30.6, 생성 fixture·Debug 지연 20초, 손으로 본 경로는 ⌘O; 큰 파일 성능 검증 아님).
   - D-029 우선 네 항목(CP-01~CP-04)은 해결했다. 안정화 전체는 끝나지 않았다: CP-05~CP-14, DOC-01~DOC-11, 검증 빈틈(A-010, `ClipAudioTests`, 간헐 자체 검사 실패, TC-05 등)이 열려 있다.
   - 자막 전 안정화 기준선(2026-10-12, 브랜치 `chore/pre-subtitle-stabilization`, `d891f89`에서, 커밋하지 않음, [app/README.md](../app/README.md) §31): 엔진 전체 exit 1(85개 중 `ClipAudioTests.swift:258` 1개 실패, 간헐), CP-05(가져오기 쪽)·CP-06~CP-14 남음(코드 읽기). 자막 전 최소 기준 제안 P-011(소유자 미승인).
   - 소유자가 P-011을 자막 전 기준으로 받아들였다(D-033, 2026-10-12). 안정화 완료 선언이 아니며 오디오 단언 약화는 허락되지 않았다.
   - CP-08 해결(2026-10-12, CP-08 커밋, [app/README.md](../app/README.md) §32): 편집 명령 직전에 타임라인 누름 대기를 지운다. 자동 검사 `pendingpress-test` 통과, 소유자 손 확인 네 항목 통과(§32.5).
   - `ClipAudioTests` `:258` 진단(2026-10-12, 커밋하지 않음, [app/README.md](../app/README.md) §33): 저장·다시 열기가 아니라 AVFoundation 오디오 믹스의 페이드 아웃 경사 적용이 같은 입력에서도 몇 가지 결과(차이 2⁻²⁷–2⁻²⁶)를 낸다. 제품 결함은 찾지 못했다. 테스트 전용 진단 파일 `ClipAudioDiagnosticsTests.swift`(기본 실행에서 건너뜀).
   - P-012 채택(D-034): 다시 열기 비교를 모델·계획 정확 비교 + 두 채널 표본 차이 ≤ 1×10⁻⁶로 바꾸고 변이 검사를 더했다(D-034 커밋, [app/README.md](../app/README.md) §34). 엔진 전체 한 번 exit 0(89개 중 86개 통과, 건너뜀 3은 선택 실행 진단, 실패 0).
   - D-033 자막 전 최소 기준은 게시한 변경으로 채워졌다(엔진 전체 통과는 한 번, 반복 확인 없음). 안정화 전체 완료는 아니다(CP-05~CP-07·CP-09~CP-14, DOC, A-010, 간헐 자체 검사, 실제 MP3 열림).
   - 자막 설계 검토(2026-10-12, 제안 P-013, 소유자 미승인, 커밋하지 않음): [SUBTITLE-DESIGN.md](SUBTITLE-DESIGN.md). 자막 레인 + 미디어 없는 자막 항목, 형식 6, 사용자 정의 합성기 하나로 영상·자막(방식 A), T는 도구 고르기만, 단계 S1~S6.
   - S1 사용자 정의 합성기 동등성 조사(2026-10-12, 브랜치 `feature/subtitles`(`de9be25`에서), 커밋하지 않음, [SUBTITLE-DESIGN.md](SUBTITLE-DESIGN.md) §13·§14): 엔진 실험 합성기와 비교 테스트 6개. 섞인 fps·여러 레인·빈틈은 비트 단위로 같고 회전 방향·격자·경계도 같다. 소수 픽셀 위치 레이어 경계에서 기본(픽셀에 맞춤)과 실험(보간)이 달라 동등은 성립하지 않았다. 엔진 전체 exit 1(95개, 91개 통과, 건너뜀 3, 실패 1 = `testFractionalEdges`). 앱은 기본 합성기 그대로.
   - S1b(2026-10-12, 커밋하지 않음, [SUBTITLE-DESIGN.md](SUBTITLE-DESIGN.md) §15):
     - 경계는 경험 규칙으로 보정해 측정한 경우가 모두 맞았다.
     - 새 프로세스 첫 재생 12회(실험 7, 기본 5): 표시된 타임라인 프레임이 모두 맞았다. E2와 같은 조건은 아니라 E2는 닫지 않는다.
     - 취소: 직접 프로토콜 검사와 AVFoundation 관찰(취소 호출 18회, 요청 69개가 정확히 한 번씩 끝남).
     - 남은 차이: 크기 조절 보간 필터(세부 PSNR 약 28–29 dB, 평평한 곳 평균 약 1), SD·HD 섞인 원본의 출력 색 공간 선택(관찰 2회, 규칙 미확인).
     - 엔진 전체 exit 0(101개, 94개 통과, 건너뜀 7, 실패 0).
   - S1b 재검토(2026-10-21, 커밋하지 않음, [SUBTITLE-DESIGN.md](SUBTITLE-DESIGN.md) §16):
     - 경계 규칙(원본 문턱 0.25)이 배율·회전 20경우에서 맞았다.
     - 밝기 보간은 기본과 같다(최대 2). 남은 차이는 색 세부의 색차(미해결)다.
     - E2 조건 첫 재생 12회: 원본 오류 0. 사용자 정의 합성기 경로는 재생 시작에서 프레임 하나를 요청받지 않는다(9/9).
     - 엔진 전체 exit 0(104개, 95개 통과, 건너뜀 9, 실패 0).
     - `swift test`는 지금 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`가 필요했다(활성 developer directory가 CommandLineTools).
     - 빌드·산출물 합계 약 5.2 GiB(4 GiB 상한 넘음, 정리 안 함).
   - 방식 B 실험(2026-10-21, 커밋하지 않음, 실험 — 채택 아님, [SUBTITLE-DESIGN.md](SUBTITLE-DESIGN.md) §17):
     - S1/S1b는 조사 체크포인트 커밋 `ddcbe49`로 남겼다(동등 미성립, 방식 A 미채택).
     - 기본 합성기 + Core Animation 층(내보내기 `animationTool`, 프리뷰 `AVSynchronizedLayer`)
     - 통과: 원본 선택·시작 프레임(새 프로세스 3/3), 인코딩 전 경계·모양
     - 실패: 내보내기 V2. 도구만 붙여도 영상 충실도가 떨어진다(I프레임 53.0 → 33.3 dB). 일본어 자막 끝 잔상 10화소.
     - 프리뷰 자막 시각은 프로세스 안 측정이 항목 시각을 따르지 않아 증거 빈틈이다.
     - 권고: B를 기본 경로로 진행하지 않고, A·B 충실도를 같은 fixture에서 나란히 재 소유자 절충 결정에 쓴다(제안). → §18이 이 권고를 대체한다.
   - 방식 A·B 짝 비교(2026-10-21, 커밋하지 않음, [SUBTITLE-DESIGN.md](SUBTITLE-DESIGN.md) §18):
     - 같은 fixture·참조·영역·지표로 비교했다. 인코딩은 H.264(제품)와 ProRes 4444(대조, 무손실 아님) 둘이다.
     - A의 인코딩 전 출력은 이 배율(0.9)에서 기준과 비트 단위로 같다. 차이는 화소 가운데에 걸린 레이어 끝 한 행뿐이다(확정 결함).
     - 제품 H.264에서 A·B의 글자 밖 차이는 인코더 결정 차이 범위 안이다(입력이 거의 같은 B 글자 − B 빈 도구도 세부 Y′ 최대 40). 겉모습 절충이 강요되지 않는다.
     - B는 ProRes·리더 경로에서 색 태그가 빠지고 Y′가 +9–10 밝다(H.264 경로에서는 없음).
     - T1·V1은 H.264·ProRes 모두 통과했다. §17의 경계 잔상은 다시 나지 않았다(열림).
     - 비교 그림·출력: `app/.build/test-work/ab-compare/`
   - **다음 작업(제안, §18.6):** 어느 경로도 아직 요구사항을 충족하지 않는다.
     - 권고 하나: B 프리뷰 자막 시각을 소유자 화면 관찰로 확인하는 짧은 점검. 경계 프레임 ±1에서 멈춤 탐색하고, 결과는 소유자 정성 관찰로 표시한다.
     - 소유자 결정: 화면 관찰을 프리뷰 시각 증거로 받아들일지
     - A의 시작 프레임 빠짐과 B의 프리뷰 시각은 따로 열려 있다.
     - S2·S3는 그 뒤와 §12 결정 뒤에 한다.
   - 방식 B 프리뷰 소유자 화면 점검 준비(2026-10-21, 커밋하지 않음, [SUBTITLE-DESIGN.md](SUBTITLE-DESIGN.md) §19):
     - 소유자 결정: 화면 관찰을 수동 증거로 받아들인다(자동 증명·완전 일치와 구분).
     - 점검 창(테스트 전용): 경계 버튼 24개, 다시 재생, 다른 곳 갔다 돌아오기, 관찰 기록. 조작부 자동 확인은 통과했고, 자막 보임은 판정하지 않았다.
     - ~~경계 관찰~~ → 멈춤. 소유자 화면 사진(2026-10-21)에서 프레임 54–56에 일본어·두 줄 자막이 보이지 않았다(보이는 실패, [SUBTITLE-DESIGN.md](SUBTITLE-DESIGN.md) §20).
     - 프로세스 안 상태(연결·좌표·내용·시각·presentation 불투명도)는 모두 기대대로다. 실패는 화면 합성 쪽에 있다. 원인은 확정하지 못했다.
     - 대조 층 켠 재점검(소유자): 54에서 자막이 보였다. 55에서는 일본어만 사라졌고, 56은 같은 상태였다(수동 관찰).
     - 원인(프로세스 안에서 보임, [SUBTITLE-DESIGN.md](SUBTITLE-DESIGN.md) §21): 준비 전에 `AVSynchronizedLayer`를 항목에 묶으면 묶이지 않은 채 남는 경쟁 상태가 있었다(대조 층 끔 13번 중 10번).
     - 실험 수정: `readyToPlay` 뒤에 연결한다(8/8, 6/6 묶임). 지연·오프셋은 넣지 않았다.
     - 소유자 재점검(대조 층 끔, 수동, 멈춘 화면): 54 일본어·두 줄 보임, 55·56 일본어 숨김·두 줄 보임. 기대와 같다(§22.1). 재생 정확성이나 방식 B 승인은 아니다.
   - 일본어 내보내기 프레임 55 잔상(§22): 재현됨(같은 바이트, 10화소). 자막 글자가 아니라 배경 프레임 번호 "f=55" 위의 H.264 부호화 차이다(자막 없는 짝에서도 최대 12, ProRes 0). 기준은 바꾸지 않았고, 기록상 T1 실패로 남는다.
   - 새 경계 판정 방법(§23, 소유자 승인 2026-10-21: 시험 방법 정정이며 시각 완화·B 채택 아님): 짝 내보내기(전부 대 X만 뺌), 정확한 PTS·화면 코드, 색 가정 없는 글자 모양 통계 g, 무채색 시험 자막·변형(늦음·이름·약한 잔상)으로 검증했다.
     - 결과: **결론 없음(신뢰 불가).** §22 프레임 55는 숨김으로, 늦음·이름 변형은 모두 검출했다. H.264 잔상 한계는 ja 1/32, gray 1/8이다. 그러나 받아들임 조건 두 곳이 어긋났다(gray 시작−1 B 프레임의 상자 범위 차이, mixed-right 자막 없는 짝). 원인은 글자 밖 비교 화소가 같은 자리·블록이 아닌 통계 설계 결함이다. 문턱은 다시 맞추지 않았다.
     - 기존 T1은 무채색 gray를 보이는 프레임에서도 0으로 센다.
   - 지역 대조 판정(§24, 개발 한 번 + 보류 검증 한 번, τ 1.563 고정): **보류 받아들임 실패.**
     - 평평·무늬 경계 조건에서는 깨끗한 경계와 자막 없는 짝이 τ 아래였다. 늦음·이름·k 1/2는 모두 검출했고, 한계는 유색 1/16, 무채색 1/8이다.
     - "f=NN" 조건에서는 깨끗한 끝 프레임 85·86과 자막 없는 짝이 τ를 넘었다. 이 조건에서는 신뢰할 수 없다.
     - §23 실패 다시 보기: gray 34(B 프레임)와 mixed-right 자막 없는 짝은 배경만의 차이다. gray 34의 미리 나타나는 압축 차이(최대 42)는 화질 문제로 계속 보고한다. 보류 "f=NN" 85·86은 결론 없음이다.
   - "f=NN" 프레임 85의 ProRes 대조 한 쌍(§25): 전체 프레임 차이 0(프레임 84는 자막 사각형 안에만 차이). H.264 차이를 압축 차이로 보는 해석을 뒷받침한다(증명 아님). 판정기 개발은 멈췄다.
   - 조사 정리는 [SUBTITLE-DESIGN.md](SUBTITLE-DESIGN.md) §26에 있다. 실험 결함, 소유자 관찰, 내부 상태, 압축 차이, 남은 제품 질문으로 나눴다. ProRes 밝기·태그 관찰은 실험 대조 경로의 것이고, 지원하는 H.264 출력의 막힘이 아니다.
   - 소유자 ×1 재생 촬영(§27, ChatGPT가 카메라 프레임을 본 결과, 파일은 이 세션에 없음): 두 번 모두 f=54 일본어 보임, f=55부터 사라짐. 다시 재생 1의 전환 프레임에 흐릿한 섞임이 있다(측정 모호성, 결함으로 확인 안 됨). 자막 하나의 끝 경계에 대한 뒷받침 증거일 뿐이다.
   - 소유자 화질 비교 준비(§28): `app/.build/test-work/owner-quality/compare-baseline-B-baseline-B.mov`(기존 H.264 두 개를 재인코딩 없이 이어 붙임, 기준 → B → 기준 → B).
   - 채택 판단(§29): 방식 B 미채택, R-30 미증명. 남은 요구는 소유자 화질 판단과 재생 중 타이밍 근거의 충분성 결정이다.
   - 소유자 관찰(§30.1, 주관적): 처음에는 차이 없음. 2–3번 다시 재생 뒤 B 구간이 글자 밖에서 "약간 자글거리는 느낌". 회색 자막 직전의 번쩍임·사각형 변화는 없음.
   - 도구만 다른 비교(§30.2): `app/.build/test-work/owner-quality/compare-baseline-Bempty-baseline-Bempty.mov`(0–4 s·8–12 s 기준, 4–8 s·12–16 s B-empty, 둘 다 자막 없음, 재인코딩 없음, 480프레임 원본과 같음 확인)
   - 소유자 관찰(§31.1): B-empty 구간이 분명히 더 자글거리고 아른거린다. **결정: 이 화질 차이가 있는 한 방식 B를 채택하지 않는다.** 방식 A도 미채택이다.
   - 조사(§31):
     - 구성의 설정 불일치는 없다. 렌더 크기·배율·층 기하·색 속성이 같고, 도구 유무만 다르다.
     - 원본 대비 측정에서 B-empty는 밝기 오차가 더 크지 않다. 그러나 색차 오차(전체 |ΔCb|·|ΔCr| 약 +27–30%)와 색차 오차의 프레임 간 흔들림(잡음 띠 +45%, 전체 +54%)이 크다.
     - 원인 단계(렌더링·변환·인코딩)는 미확인이다. 교정 시험은 하지 않았다(불일치 없음).
   - 방식 B 내보내기 화질 조사는 멈췄다(소유자 지시, 2026-10-22).
   - 대안 구조 검토(§32, 가설·미승인·구현 없음): 기본 합성기 프리뷰 + 동기 층 자막, 사용자 정의 합성기 내보내기.
     - 자막 데이터(래스터·사각형·순서·구간)는 공유할 수 있다. 다만 보임 판정 장치(CA 키 프레임 ↔ 합성기 정수 프레임)와 화면 합성이 달라 일치 증명이 따로 필요하다.
     - 프리뷰 시작 프레임 빠짐과 도구 경로는 피한다. 그러나 내보내기의 사용자 정의 합성기 위험(가장자리 행, 배율 색차, BGRA·H.264 화질: §18.4 세부 오차 A 6.5 = B 빈 도구 6.5 > 기준 4.4)은 A 직접과 같다.
     - R-30·D-006은 같은 경로를 요구하지 않는다. 그러나 이 구조와 O-11 판정 기준에는 소유자 결정이 필요하다.
   - 바로잡음(§33.1): 방식 A를 고르는 것이 프리뷰 프레임 빠짐을 받아들인다는 뜻이 아니다. A·H 모두 미승인이다.
   - A-empty 비교 준비(§33): `app/.build/test-work/owner-quality/compare-baseline-Aempty-baseline-Aempty.mov`
     - 구간: 0–4 s·8–12 s 기준, 4–8 s·12–16 s 실험 합성기, 자막 없음
     - 영상 재인코딩 없음, 480프레임 원본과 같음 확인
     - 기존 지표에서 A-empty의 색차 오차 흔들림은 B-empty와 거의 같다(전체 2.39 대 2.36, 기준 1.54). 판정은 소유자 관찰로 한다.
   - 소유자 관찰(§34.1): A-empty 4–8 s는 뚜렷하지 않았고, 12–16 s(같은 원본 되풀이)에서는 아른거림이 보였다.
     - **결정:** 지금 A 내보내기는 미채택이고, 지금 모습의 H도 막힌다. B도 미채택이다. 소유자 비교는 멈춘다.
   - 원인 가르기(§34, 새 내보내기 없음):
     - 원본 4:2:0 평면 대비, 기본 합성기 인코딩 전 출력은 원본과 비트 같다.
     - A 합성기 출력은 합성기 없이 4:2:0 → BGRA → 4:2:0만 왕복한 것(P3)과 지표가 같다. 색차 |Δ| 1.2–1.4, 흔들림 1.44, 밝기 거의 그대로, 치우침 없음.
     - 세 내보내기의 `avcC`는 같다.
     - 처음 보이는 차이는 RGB 왕복 변환이다. 내보내기 세션 안 변환이 같다는 것과 B 경로는 미확인이다.
   - 4:2:0 복사 합성기 실험(§35, 테스트 전용, 구조 승인 아님):
     - 실제로 받은 원본·낸 render context 형식이 모두 420v였다.
     - 인코딩 전 활성 바이트가 원본과 모두 같다.
     - 내보내기 영상 슬라이스가 기준과 같다: 120표본 중 119개 압축 데이터 같음, 나머지 하나는 SEI 2바이트만 다르고 디코딩 같음.
     - 색차 지표도 기준과 같다(흔들림 1.362).
     - 이 fixture에서 BGRA 왕복이 측정된 차이의 기여 요인임을 뒷받침한다. 소유자 아른거림의 원인 증명은 아니다.
     - 자막·배율·여러 레이어·프리뷰 일치는 세우지 않는다.
   - 4:2:0 위 자막 하나 발자국 합성 가능성 실험(§36, 테스트 전용, 구조 채택 아님, overlap-yellow [30, 45)):
     - 인코딩 전에 글자 없는 프레임은 모두, 글자 있는 프레임은 선언한 발자국 밖이 원본과 비트 같다(단언 통과).
     - 형식은 420v뿐이고, 원본 선택·PTS·120프레임이 맞다.
     - 내보내기는 자막이 나오기 전 1–29프레임이 기준과 같은 압축 데이터다. 30부터는 인코더가 발자국 밖도 바꾼다.
     - RGB 경로와의 색 일치, 배율·여러 레이어·프리뷰 일치는 미검증이다.
   - 바로잡음(§36.4): 압축 표본의 PTS는 미디어 시각이다(편집 목록, 표시 = 미디어 − 2프레임). 그래서 §23.4의 "gray 34는 35를 참조하는 B 프레임" 원인 서술은 미확인으로 바뀌었다(차이 자체는 그대로).
   - 시각 바로잡기 범위(§37.0): 현재 후보(§35·§36)의 경계·보존·원본 선택 판정은 모두 표시 시각을 썼다. 결론은 바뀌지 않는다.
   - 4:2:0 자막 후보(§37, 실험 후보·미채택): 흰 ko-left [10, 40)와 노란 overlap-yellow [50, 65).
     - 인코딩 전 단언이 모두 통과했다: 숨김 프레임 같음, 발자국 밖 같음, 안쪽 밝기 정확, 경계 맞음.
     - 알파 독립 확인(§37.4): 미리 곱한 식에서 알파는 한 번만 곱해지고 오프셋도 맞다. 노랑의 알파 0–1에서 독립 RGB 섞기와 ≤ 0.45 차이다.
     - 안쪽 색은 흰색만 정확하다. 노랑은 8비트 양자화로 ≤ 0.9 차이다.
     - 참조 대비 밝기는 반올림뿐이다. 색차는 가장자리 띠에서 평균 약 1, 최대 약 15다(근사).
     - H.264 뒤 안쪽 색 손실은 방식 B와 비슷하다. 프레임 9(시작 직전)는 인코더 쪽에서 기준과 다르다.
   - 소유자 관찰(§37.5): 배경 잡음은 줄곧 아른거린다. 후보 구간에서 "TA"의 "A" 둘레 아른거림이 눈에 띄었다. 영상 전체가 더 아른거린다고는 느끼지 않았다. 전체 통과·실패는 기록하지 않았다.
   - "TA" 조사(§37.5, 기존 파일만):
     - 합성 발자국과 겹치지 않고, 인코딩 전 화소는 원본과 같다. 합성 결함이 아니다.
     - 원본 fixture 자체가 약 1초마다(프레임 29·87·116, 동기 프레임 위치) "A" 모양이 바뀐다. 기준에도 같은 변화가 있다.
     - 후보는 인코딩 뒤 기준과 다르지만, 원본 대비 오차·화면 변화가 기준과 같거나 작다.
     - 소유자 관찰은 풀리지 않은 것으로 남긴다. 반복 보기 요청은 멈춘다.
   - otf-TA로 반복하는 화질 비교는 끝냈다. "TA" 관찰은 지각적으로 미해결이다. 다만 인코딩 전 보존 단언이 자막 합성이 그 자리를 직접 바꾸었을 가능성을 배제한다.
   - 구조 검토(§38, 설계만):
     - 한 videoComposition 안에서 기본 합성기 → 사용자 정의 자막을 잇는 문서화된 API는 없다.
     - 중간 파일 두 번 내보내기는 비용이 커서 권하지 않는다.
     - 4:2:0 합성기 안에서 영상까지 다시 만드는 것은 퇴행 위험이 커서 권하지 않는다.
     - **권하는 구조 R(미승인):** 프리뷰는 기본 합성기 + 동기 자막 층. 내보내기는 리더(기본 합성기, 420v) → 4:2:0 자막 단계 → `AVAssetWriter`. 대가는 프리셋 내보내기에서 리더·쓰기로 바뀌는 것(인코더 설정 직접 지정)이다.
   - 리더 → 쓰기 실험(§39, 자막 없음, R 미채택):
     - §18 타임라인(otf-TA + 1280×720 무늬, 원본 화소당 0.9 출력 화소)에서 기본 합성기 리더가 420v(709, Left)를 냈다.
     - `AVAssetWriter`가 제품 출력 형식으로 120프레임, 4.0 s, 소리 있음을 썼다. `avcC`는 기준과 같다.
     - 참조(리더 출력) 대비 색차 흔들림은 쓰기 0.238, 기준 0.220이다. A·B 0.545와는 멀다. RGB 왕복 같은 손실은 보이지 않는다.
     - 실제 비트율은 7.0 Mb/s로 기준 7.9보다 낮다.
     - 레이어가 둘이면 기본 합성기가 아래 원본도 다시 그린다(위 레이어 밖 밝기 약 12%가 원본과 다름).
   - 리더 출력 호환 목록(§40, 새 내보내기 없음):
     - 기본 출력 형식은 단일 레이어 경우 420v이고, 두 레이어(섞인 색, §18)는 **BGRA**다.
     - 행렬은 709 또는 601(SD 크기·SD 바닥)이고, 색차 위치는 Left다. 첨부는 빈틈 프레임에서 바뀐다.
     - **리더는 반복·빈틈 프레임을 표본으로 다시 내지 않는다**(섞인 fps 348/420, 빈틈 211/225). 표본 길이는 비어 있다.
     - 원본 프레임 선택·PTS는 맞다. 전체 범위·10비트는 fixture가 없어 미시험이다.
   - 바로잡음(§39.5): §39 두 레이어 타임라인의 기본 출력은 BGRA였다. 그래서 §39가 보인 것은 "기준 대비 추가 손실 없음"이지 "RGB 단계 없음"이 아니다. 쓰기 비트율은 수용 기준이 아니다. 오디오 내용·인코더 정책·취소·진행률·출력 보호는 미해결이다.
   - **구조 R 시험 전용 원형 마일스톤(§41, 소유자 방향: R을 우선 후보, 제품 채택 아님):**
     - 프레임 펼치기, 4:2:0 자막(709 출력 정책), 쓰기, 임시 위치를 만들었다.
     - 섞인 fps·빈틈(앞·가운데·끝 검정)·SD·두 레인에서 프레임 수, 1/30 길이, 모든 프레임 원본, 자막 경계(반복 프레임·빈틈·끝)가 모두 제품 내보내기와 같거나 기대대로다.
     - 소리 내용은 기존 판정(진폭·무음·onset ±16)을 통과하고, 제품과 표본 수·onset이 같다.
     - 취소·오류는 기존 목적지와 임시 위치를 보존·정리한다.
     - 결함 하나를 고쳤다: 태그 없는 SD에 601 첨부가 붙는데 값은 709 → 출력 709 태그·값 그대로로 제품과 같게 함.
   - **남은 것:** 전체 범위·10비트·진짜 601 태그 입력(fixture 없음), 인코더 정책, 제품 진행률·저장 연결, 프리뷰 일치
   - **다음 작업(소유자 결정):** §41.6의 제품 구현 묶음과 남은 결정 다섯(인코더 정책, 입력 범위, 자막 기본값, O-11, 형식 6·S2/S3 착수)
   - **R 색 정책(§42, 2026-10-22):** 생성 SD·HD × 601·709·태그 없음 판으로 확인. 지금 제품 내보내기는 값을 바꾸지 않고 늘 709로 태그한다 → 진짜 601 태그 원본은 (229, 54, 35)로 어긋나 보인다(기존 제품 문제, 따로 보고, 고치지 않음). R은 리더에 709 색 속성을 지정해 모든 측정 경우에서 제품과 ±1 안에서 같게 맞췄다.
   - **첫 자막 기능(§43, 2026-10-22, 소유자 지시, 커밋하지 않음):** 자막 레인·항목(형식 6, 자막 없으면 5로 저장), 텍스트 도구 T, 자막 만들기·글 입력(IME·Esc·⌘Return)·모양·옮기기·트림·자르기·복사·붙여넣기·삭제, 동기 층 프리뷰, 자막 있는 내보내기만 구조 R(자막 없는 프로젝트는 기존 경로). CP-07·CP-10~CP-13을 함께 고침. 쓰기 설정 10 Mb/s·AAC 192 kb/s는 제안(인코더 정책 미승인). 자동 검사 결과는 [app/README.md](../app/README.md) §35. 프리뷰 화면 보임·재생 중 시각은 소유자 관찰이 남아 있다.
   - **소유자 정정(D-036, §44, 2026-10-22, 커밋하지 않음):** 위 첫 기능의 만들기 흐름(타임라인 누름 → 왼쪽 글 칸)은 의도와 달랐다. 이제 T로 프리뷰를 눌러 그 자리에서 바로 쓰고, V로 프리뷰에서 고르기·끌어 옮기기·두 번 눌러 고치기. 타임라인 누름은 만들지 않음. 자동 검사는 [app/README.md](../app/README.md) §36. 실제 입력기 조합·프리뷰 겉모습은 소유자 확인이 남아 있다.
   - **편집 칸 크기·줄바꿈(§44.6, 2026-10-23):** 점 글자 방식 — 캐럿·글자 하나 크기로 시작해 글만큼 자람, 출력 화면 안으로 자름. Return 유령 줄(이미 빈 줄 조각을 포함한 높이에 한 줄을 더함)을 측정으로 확인하고 고침. 자체 검사 통과 3번, Mac 사용 중 실행은 이벤트 전달 실패(§36.4).
   - **즉시 만들기·빈 자막·끌기·색(§45, D-037·D-038, 2026-10-23, 커밋하지 않음):** T 누름·메뉴 "자막 추가"가 진짜 자막(+레인)을 바로 만든다(§44의 미룬 만들기 대체). 빈 자막 허용(형식 6 버전 그대로, 이전 작업용 빌드는 빈 자막 파일 거부). 끝 줄바꿈 위치 어긋남 고침. 끌기: 이벤트마다 문서·정보 패널을 다시 계산하던 것을 없앰(프리뷰 이벤트당 중앙 62.5 → 7.0 ms, 측정 기록). 색: 시스템 색 고르개. 자체 검사·측정은 [app/README.md](../app/README.md) §37.
   - **색 팔레트·색 조정 세션(§46, D-039, 2026-10-23):** 팔레트 20색(정보 패널, 색 패널 상자 위), 멈춤과 무관한 한 세션 = 한 단계(0.4초 경계 없앰). 소유자 일반 확인(최근 자막 동작이 의도대로) — 항목별 통과·회귀 해결 아님. 자체 검사(63개, 앱 이벤트 경로)와 앞서 결론 없던 앱 회귀 여섯(이벤트 경로로 한 번씩 통과)은 [app/README.md](../app/README.md) §38. 소유자 수동 확인: 색 고르개·한 단계 실행 취소 흐름 맞음. 색 칸 배치 정리(§38.4, 최소 폭 160 pt 검사).
   - **첫 사용 가능 자막 체크포인트(§47, 2026-10-23, 로컬 커밋 `04d4b58`(엔진)·`c36923e`(앱)·`81fda71`(조사 시험)·문서 커밋, 푸시 안 함):** 소유자 수동 확인(일반 동작·색 흐름·배치·저장 다시 열기·내보낸 MP4 겉모습과 소리, 소유자 보고). 최종 리뷰로 결함 넷 고침. 긴 글: 화면 안 띠를 그리고(자르지 않음) 화면 밖·그리기 실패를 알리며, 그리지 못하면 내보내기 전에 거부(§47.4). Release 빌드에 검사 진입점 없음. 엔진 전체: 앞선 실행 exit 1(실험 합성기 섞인 fps 프리뷰 프레임 0 시험 하나, 간헐 추정), 최종 엔진 코드 실행 exit 0(159개, 건너뜀 39, 실패 0). `subtitle-test` 67개 통과(이벤트 경로). panel·gestureguard는 잠금이 풀린 뒤 이벤트 경로로 통과. 자세히 [app/README.md](../app/README.md) §39. 다음(제안): 커밋 순서 승인 뒤 외곽선·그림자·배경.
   - **자막 효과(§48, D-040, 2026-10-23):** 외곽선·그림자·배경, 공유 래스터, 형식 7(효과가 켜졌을 때만). 소유자 수동 확인(프리뷰·저장 다시 열기·내보낸 MP4 겉모습, 화소 단위 증명 아님). 검토·고침·측정한 최적화는 §48.5, 검증은 [app/README.md](../app/README.md) §40.
   - **앱 전체 검토 뒤 고침([app/README.md](../app/README.md) §41, 2026-10-23, 성능·안정화 체크포인트 — 이벤트 경로 네 검사 통과 뒤 게시):** Codex 읽기 전용 전체 검토 → 묶음 1(결함: 넘치는 정수 파일 열기 멈춤, 숫자 칸 멈춤, 자막 레인 + 새 영상 레인 실패, 세션 중 붙여넣기, 캐시 바이트 예산 되돌림 — 설계 §48.6, 자르기 도구 커서 사각형 멈춤) + 묶음 2(타임라인을 보이는 영역만 그림, 화소 같음 57/57, 500쌍 한 번 그리기 153 → 12 ms·재생 중 가장 긴 멈춤 648 → 23 ms). 체크포인트 전 Codex 검토 지적(상한을 편집·저장에도) 고침. 남은 것: 프리뷰 자막 그림 메모리(가상화 미착수 — 캐시 되돌림으로 풀리지 않음), 구성 계획 제곱, 재생 고정 부하, 측정 안 한 가설(§41.4, ROADMAP §S.6).
     - 체크포인트 나누기 제안: ① 엔진 결함(형식 읽기 상한·`NumericInput`·새 영상 레인 위치·캐시 되돌림 + 시험) ② 앱 결함(숫자 칸·붙여넣기 경계·자르기 커서 사각형 + 자체 검사) ③ 타임라인 그리기 범위(`TimelineNSView.draw` + `timeline-draw-test`) ④ 문서. ①②가 묶음 1, ③이 묶음 2. ②와 ③은 같은 파일(`TimelineView.swift`)을 바꾸므로 부분 스테이징으로 나눈다.
   - **자막 프리뷰 그림 메모리(설계 §49, [app/README.md](../app/README.md) §42, 2026-10-23~24, 자막 메모리 체크포인트):** 그림을 칠한 부분만 잘라 복사(`drawRect`), 프리뷰 층은 재생 헤드 근처 창(1초 전~10초 뒤)만 그림을 붙잡음, 렌더러 캐시는 64 MiB LRU, 그리지 못함 판정은 결과만 기억. 500개 층 그림 464 → 1.5 MB·재생 뒤 메모리 +975 → +45 MB, 2000개 +3.8 GB → +62 MB. 재생·탐색 중 가장 긴 멈춤은 약 10~20 ms 늘었다(§49.3). Codex 지적 넷(멈춘 채 한 칸씩 넘기면 빈 층, 먼 탐색 중 이전 프레임 자막, 빠르게 훑기 알림 경쟁 둘) 고침·회귀 검사(§49.6, 마지막 고침은 Codex 재검토 없음). `subtitle-window-test` 55개(표시 상태 트리 그림 비교, 화면 캡처 아님)·`subtitle-test` 73개(앱 이벤트 경로) 통과. 소유자 수동 관찰(2026-10-24): 빠짐·늦음·이전 자막 남음·겉모습 문제를 보지 못함(프레임 단위 증명 아님). 반복 탐색 뒤 메모리 +75 MB 근처에서 자리 잡음(2000개, 원인 미확인).
   - **타임라인 가로 확대를 재생 헤드 기준으로([app/README.md](../app/README.md) §43, 2026-10-24, 소유자 요청, 타임라인 확대 체크포인트):** 재생 헤드가 보이면 그 자리, 밖이면 보이는 영역 가운데를 지킴, 처음·끝은 스크롤 범위로 맞춤, 이어진 슬라이더 변경에 밀림 없음. `timeline-draw-test` 67개 통과. 소유자 수동 확인(의도대로 동작, 소유자 보고).
   - **오디오 스펙트럼([SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md), 2026-10-24~25, `feature/subtitles` — 엔진 분석·일정·그리기 부품, 앱·프리뷰·내보내기·저장 형식 연결 없음, 사용자 기능 아님):**
     - 설계·소유자 결정(2026-10-24): 자른 소스 조각은 연결 유지·복사본은 독립(→ 계보 키 `origin`), 클립 음량·페이드·음소거 + 레인 음량·음소거 반영(다른 오디오·전체 믹스 제외), 소스 없음이면 어떤 스펙트럼인지 밝히고 내보내기 거부, 자막 > 스펙트럼 > 영상, 로그 밴드, 공간 값은 캔버스 비례, 참고 그림 값은 잠정(D-S5). 남은 결정: 같은 계보 조각 겹침 때 내보내기(D-S8), 두 색·부드러움(D-S6, SP-2).
     - 시제품(엔진 시험 대상 `SpectrumPrototype/`, `OTF_SPECTRUM_PROTO=1`일 때만)으로 연결·분석·자원·내보내기 합성 확인(§9).
     - SP-0 프리뷰 타이밍 Debug 실험(§10, `app/scripts/spectrum-preview-test.sh`, Debug 전용): G-P 부분 확인·통과 아님 — 멈춤·탐색 뒤 실제 표시와 대체로 일치(전환 때 1~2콜백 어긋남), 재생 중 실제 표시는 자동 확인 못 함. 멈춘 뒤 영상 층이 한 프레임 앞을 보인 채 남는 경우가 있다(경계 직전 멈춤 — fixture에서 실제 위상과 반복 관계 §10.17, 실제 미디어 판별 범위에서도 관찰 §10.18). 멈춤 뒤 정밀 탐색(소유자: 한 칸 뒤로 보정이 거슬림)과 미루는 멈춤은 모두 미채택(DECISIONS 2026-10-24), 단계 닫음(§10.19), 제품 재생 그대로. 빌드 중 37 GB 컴파일 캐시 사고는 DerivedData를 내부 APFS로 옮겨 해결(§10.11–§10.12).
     - SP-0 (3) 엔진 분석·일정(§11·§11.1): `SpectrumAnalysis.swift`·`SpectrumAnalysisScheduler.swift` — 분석·파일 디코딩·덩어리/밴드 캐시·상한·합치기·취소·세션 무효, 디코딩·FFT는 전용 작업자 큐(협력 스레드를 막지 않음). 시제품 일정 결함(세션 바꾼 뒤 같은 덩어리 요청이 끝나지 않음) 재현·고침, 변이 검사 3개. 기본 시험 26개, 엔진 전체 219개(건너뜀 56, 모두 옵트인) 실패 0. 한계: AAC·44.1 kHz ALAC은 이 fixture만, MP3 미확인, 메모리는 짧은 기록(누수 증명 아님).
     - 엔진 수준 내보내기 점검·그리기 부품(§12·§13·§14): 시험 대상 안의 따로 둔 구조 R 경로로 프레임마다 다른 스펙트럼을 섞어 인코딩·디코딩 확인(생성 fixture, 인코딩 2조합·기하 6조합, 자막이 위, 소리 = 기준, 대상 보호·실패·취소 정리). 한 색 그리기를 엔진 `SpectrumRenderer.swift`(package API: `SpectrumStyle`·`SpectrumGeometry`·`SpectrumCanvas`)로 옮김 — 시제품과 같은 바이트, 입력 검사, 한 번 할당. 최적화 빌드 1080p 프레임당 분석 0.47·그리기+자르기 0.13–0.36·발자국 0.57–1.19(최대 2.22)·섞기 ≤0.22 ms(한 번 측정, 기준 아님). Release 빌드에 Debug 실험 진입점·코드 없음 확인(§14).
     - SP-1A 1단계(§15, 2026-10-25, 엔진만 — 앱 UI·프리뷰·내보내기 그리기 없음, 사용자 기능 아님): 소유자 결정 D-S8(겹침 경고·내보내기 거부)·프리뷰 통합 진행(멈춘 뒤 표시 어긋남은 받아들인 한계). 엔진에 스펙트럼 레인·클립(`Spectrum.swift`), 소리 계보(`Clip.origin`), 형식 8(스펙트럼 내용·계보가 있을 때만 — 소리를 자른 보통 프로젝트도 8, 계보·스펙트럼 없으면 5/6/7), 소스 목록·상태·겹침·내보내기 막음 판정, 편집(만들기·소스·모양·옮기기·트림·삭제, 리플이 함께 밂). 안전 장치: 스펙트럼이 든 계획은 내보내기 거부, 앱은 스펙트럼 프로젝트를 열지 않음. 처음 1단계 구현(P-S1 잠정 (다)) 때 시험: `SpectrumModelTests` 7개, 엔진 전체 235개(건너뜀 57) 실패 0, 앱 빌드·자체 검사 4개(`project`·`lane`·`copypaste`·`subtitle`) 통과 — 이전 기록, §15. P-S1 (나) 소유자 승인·구현(2026-10-25, §15.1): 소리 자르기는 늘 계보를 잇고, 붙여넣기는 새 계보, 이전 조각은 추측해 묶지 않음. 최신 시험(P-S1 (나) 뒤, 지금 코드): `SpectrumModelTests` 11개(새 4개), 엔진 전체 239개(건너뜀 57, 모두 옵트인) 실패 0(2회째 — 1회째는 화면 꺼진 동안 알려진 간헐 느림으로 1개 실패, 단독 다시 실행 통과), 앱 빌드·자체 검사 6개(`project`·`clipaudio`·`multilane`·`subtitle`·`lane`·`copypaste`) 통과, 변이 검사 2개. 235 → 239는 새 시험 4개다. 소유자 손 조작 확인은 하지 않았다. 형식 8 알림 UX는 따로 결정. 1단계·P-S1 체크포인트 커밋 `024703f`(로컬). 2A 타임라인 레인 표시(§15.2 — 자동 검증 통과, 소유자 보고 수동 확인 9/9 PASS): 레인 종류 정리, 읽기 전용 항목, 빈 스펙트럼 레인만 지움, 자체 검사 `spectrum-lane-test` 20개·기존 자체 검사 10개 통과 — 사용자가 스펙트럼 레인을 만들 길은 아직 없다. 소유자 화면 확인용 Debug 수동 창 `app/scripts/spectrum-lane-manual.sh`(§15.3). 소유자 보고 수동 확인 9/9 PASS(2026-10-26, §15.4, Debug 전용 fixture). 2A 로컬 체크포인트 커밋(푸시 안 함). 2B 정책 일곱 가지 승인(DECISIONS 2026-10-26). 2B-1(§15.5, 커밋 안 함): 스펙트럼 프로젝트를 열고 읽기 전용으로 되살림(1단계 임시 열기 거부 뺌), 자체 검사 `spectrum-lane` 32·`project` 23 통과, 소유자 확인 스크립트 `app/scripts/spectrum-project-manual.sh`, 소유자 확인 남음. 2B-2(§15.6, 커밋 안 함): 소리 클립 문맥 메뉴 "스펙트럼 추가"(Debug 전용), 누르면 고르기·Delete 삭제(Release 포함), 명령 보호, `spectrum-lane` 49 통과 — 스펙트럼을 모두 지우면 내보낼 수 있다. 소유자 손 확인은 2B 통합 확인으로 미룸(통과 아님). 2B-3(§15.7, 커밋 안 함): 클립 조정 패널 오디오 소스 드롭다운(값 = 계보 키, 지워진 소스는 그대로 "(없음 — 지워진 소스)"), 패널·타임라인의 늘 보이는 소스 경고 넷, 늦은 값 거름, `spectrum-lane` 59 통과. 2B 통합 소유자 확인(2026-10-26, 소유자 보고, §15.8): 만들기·고르기·소스 드롭다운·소스 바꾸기 실행 취소/다시 실행·저장 다시 열기·모두 지운 뒤 내보내기·내보내기 막음·소스 경고 넷 PASS로 검토됨, 명시한 미확인 항목(sourceKey 바이트, 실패 내보내기 대상 파일 보존, Release 손 조작, 삭제 실행 취소 각 단계, 재연결, 형식 8 호환 전체) 남음. 2B 로컬 체크포인트 커밋 `6d50a9b`(푸시 안 함). 2C 정책 여섯 가지 승인(DECISIONS 2026-10-26). 2C-1 끌어 옮기기(§15.9, 기준 커밋 `6d50a9b` 위의 작업): 스펙트럼 레인 안·사이 옮기기(Debug·Release), 같은 레인 겹침 거부, 스펙트럼 전용 붙음(엔진 `snappedSpectrumDelta`), Esc·초점 잃음·알림·프로젝트 교체 취소, `spectrum-lane` 77/77 — 소유자 실제 ⌘Tab(§15.9.1): 처음 FAIL(놓기처럼 확정), 기록 받은 재확인 PASS(스펙트럼·클립) — 처음 FAIL의 원인은 기록이 없어 모름, 간헐 이상으로 미해결 추적(`app/scripts/gesture-trace-manual.sh`로 FAIL 한 번을 잡는 것이 다음 단계), 제품 고침 없음. 소유자 PASS(§15.9.3): 같은 레인·다른 레인 옮기기·겹침 막기·실행 취소/다시 실행·Esc·옮긴 뒤 소스 경고·통제된 다른 이름으로 저장·다시 열기·옮긴 뒤 내보내기 막음. 앞선 다시 실행·다시 열기 불일치는 원인 미확정(소유자 확인 스크립트가 고정 fixture를 매번 지우고 다시 만듦 — 스크립트로 확인, 그 시험과의 관계는 증명 안 됨). Debug 끌기 진단 다듬음(§15.9.2 — 대상 종류·확정/취소·깊이·⌘ 추적 되돌림, Release에 없음). 다음(작업 지시가 있을 때): 2C-2(트림, 소스 밖 = 무음 안내) → 3단계(프리뷰) → 2C-3(모양 UI) → 4단계(내보내기). 형식 8 호환 알림·열기 때 모아 알리는 경고 UX는 결정 대기.
     - 열린 것: G-P 부분 확인, 멈춘 뒤 한 프레임 앞 표시(기존 재생 문제, 원인 가설만), F23976 기준 자막 선택 없음 1회(원인 미확인), 실험 코드 Sendable 경고 1개(Debug 빌드만), 실제 미디어 판별 안 되는 회차 약 절반, 소리 자동 측정 없음, 엔진 내보내기 시험 간헐 느림(ROADMAP §S.6, 원인 미해결, 단계 출력 `MLX`).
     - 다음(제안, 작업 승인 필요): 구조 R 제품 펌프 안 스펙트럼 자리(잠정 모양 값 명시, 앱 연결 없음). D-S5·D-S6는 한 색 단계를 막지 않음(D-S6는 SP-2). 제품 프리뷰 통합은 2026-10-25 소유자 결정으로 진행(SP-1A 3단계) — 멈춘 뒤 한 프레임 어긋남은 받아들인 한계, G-P 부분 확인 그대로, 멈춤 뒤 정밀 탐색·미루는 멈춤은 채택 안 함.
   - 자막 렌더링 구조 선택은 미정이다(A·B·H 미채택, 4:2:0 후보는 실험). 남은 구조 한계는 프리뷰(기본 합성기)와 내보내기(4:2:0 합성기)가 다른 경로라는 점, 그리고 변형된 영상이다.
   - 따로 기록한 소유자 요청(미구현): 소유자 요청(2026-10-12, 미구현, CP-01과 따로): 타임라인을 가장 작은 확대로 줄이면 시각 0부터 모든 레인의 가장 늦은 클립 끝까지가 보이는 영역 안에 끝에 작은 여백을 두고 들어오게 한다. 가로 스크롤을 그 범위가 보이게 되돌리고, 보이는 영역 크기가 바뀌어도 맞춘다. 작업 지시가 있을 때 한다.
2. 자막(R-20, R-21)과 T 도구.
3. 오디오 스펙트럼(R-10~R-12).
4. 프로젝트 보호·안정화.
5. 개인 사용 검증.

- 이미지 가져오기(R-01)는 충족되지 않은 원 요구사항이다. 1과 2 사이에 두자는 것은 리뷰어 권고(P-010)이며 받아들인 순서가 아니다.
- 상업 배포는 개인 사용 성공 뒤에만 검토하며, 활성화·결제·라이선스 인프라는 넣지 않는다(D-012, D-017).

## 체크포인트 리뷰(2026-10-11, `3444783`)

- [reviews/2026-10-11-checkpoint.md](reviews/2026-10-11-checkpoint.md): 코드·문서 읽기만 한 리뷰(재현 없음). 보통 CP-01(끌기 중 문맥 메뉴 → 강제 종료 가능), CP-02(레인 삭제 확인이 바뀐 프로젝트에 적용), CP-03(시트 중 파일 메뉴 실행), 낮음–보통 CP-04(재연결 ↔ 열기 경합), 낮음 CP-05~CP-14, 문서 불일치 DOC-01~DOC-11(나중 정리).
- 앞선 기본 리뷰의 `swift test` exit 1은 실패한 테스트가 확인되지 않았다. 2026-10-12 전체 실행의 유일한 실패는 `ClipAudioTests.swift:258`이다(같은 실패일 가능성이 높으나 미증명, [app/README.md](../app/README.md) §31.1).
- 해결 상태는 [ROADMAP.md](ROADMAP.md) §S.6에서 추적한다.

## 알려진 문제(자세히는 [ROADMAP.md](ROADMAP.md) §S.6)

- A-010 프리뷰 경로 프레임 0 불일치(가끔, 미해결, E2와 별개).
- `ClipAudioTests.testPreviewAndExportFollowHandEnvelope`: 간헐 실패. 실패 단언은 `:258`(다시 연 믹스의 표본 단위 정확히 같음), 차이 1–2×10⁻⁸. 진단: AVFoundation 오디오 믹스의 페이드 아웃 경사 적용 단계에서 같은 입력에도 결과가 갈림(저장·다시 열기 아님, [app/README.md](../app/README.md) §33). 무엇이 결과를 정하는지는 미확인. 2026-10-12 다시 열기 비교 정정(D-034) 뒤 엔진 전체 한 번 exit 0.
- 간헐 실패: `transform-test` 끌기 시작, `close-test`의 `hidden.quitPromptVisible`.
- 끌기 중 초점 잃음은 CP-01·D-031에서 다뤘다(자동 검사 + 소유자 ⌘Tab 확인, 손 마우스는 소유자 확인뿐, 페이드 손잡이 끌기는 손으로 보지 않음). 낮음: 손으로 만든 항등 변형의 빈 실행 취소 단계, 대기 알림이 있을 때 저장·열기 이어짐의 안전한 중단.
- 실제 MP3 미검증. 높은 부하의 프리뷰 프레임 누락·표시 레이어 갱신 지연(실험 기록 범위) 미해결. E2 미완료, E3-2~E3-6 미착수. 3시간·4K는 미입증 지원 목표.
- 검사 안전 사고: 초기 검사 판이 실제 저장 패널을 자동 확인해 일회용 폴더 밖에 검사 프로젝트를 저장했다. 그 파일은 그대로 두었고, 이전 소유자 파일이 대체되었는지는 알 수 없다. 실제 저장 패널을 자동으로 확인하지 않는다.

## 작업할 때 지킬 것

- 커밋·푸시·머지는 소유자가 요청할 때만, 강제 푸시 없음.
- 생성 fixture·일회용 폴더로 검증하고, 소유자 파일·미디어는 세션에 주어진 경로만. 실행 중인 소유자 앱을 끄지 않는다.
- 커밋하는 문서에 개인 경로·이름·자격 증명을 남기지 않는다.
