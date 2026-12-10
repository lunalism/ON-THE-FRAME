# 로드맵 — ON THE FRAME

## 현행 기능과 검증 경계

**2026-12-09 · Export 색 충실도·기하 교정(task 251, 검증 범위 안 종료).** 제품 Preview와 두 Export 경로가 같은 렌더링 composition(`ProductFrameCompositor`, `SourceColorNormalizer` 재사용, NON_SHARED CIContext)을 쓴다(D-064). SDR 출력은 Rec.709로 정규화하고 원색을 실제 변환한다(D-063: 선언 우선, 표기 없는 SD = 601 계열, HD 이상 = 709). 1920×1080 밖 렌더 크기와 SDR 밖 원본은 기본 합성기 BT.709 경로로 남는다. 제품 경로 가장자리 2999·2519·1499 DEFECT_ABSENT(기본 합성기는 여전히 DEFECT_PRESENT). Preview 어두움(C2 소유자 FAIL, 보존)의 원인은 출력 버퍼의 렌더 색 공간 첨부 누락이었다(S1 통제 진단). S2 교정 D-065를 적용한 후보 C3(`5f6459c1…`)는 자동 color 203·contract 69·Transform 11·LaneZoom 28·EditFix 30 모두 실패 0, Export 22개 파일이 C2와 디코드 비트 동일. 소유자: C3 중립 회색 밝기 교정 수락(검증 범위), M1 수락(표기 없는 SD 소유자 Export NOT_TESTED), M2 제한 PASS, M3 정정 7 PASS·2 NOT_TESTED(자막 미포함, 실제 결과물 `C3-M4.mp4`). **전역 Preview 수락 아님**(Preview correction ACCEPTANCE_PENDING), 색 패치 충실도·D2·`ColorPrimaries#2`·Engine 취소·생명주기 재시험·성능 수락 열림. 관문 불변: P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED, 형식 12. [설계 §0.80](PREVIEW-INTEGRATION-DESIGN.md#080-task-251--제품-합성기-연결-preview-표시-밝기-진단s1과-렌더-색-공간-첨부-교정s2-2026-12-09)

**2026-12-09 · Export 통합 기반(task 250).** 제품 Preview와 Export는 같은 계획 함수(`CompositionPlanner.plan`)와 AVFoundation 기본 합성기를 쓰고, 표시·자막 합성·인코더·색 태그에서 갈라진다(소스 참조 감사). 공유 composition 계약(설치된 Preview 항목 대 Export 계획의 프레임별 원본·원본 시각·변환·음량·자막)을 DEBUG 자체 검사로 만들었고 C1–C5가 실패 0이다. 독립 I_PCM 기준 단계 진단(RECORD): SD709는 패치 내부 단계마다 0(인코딩 뒤 ≤1), 시각 비트 정확. **SD601 원본은 두 Export 경로 모두 601 코드값을 709 태그 파일에 써서 의도한 색과 최대 21 코드값 차이(결함 확인, 미수정, 색 정책 소유자 결정 필요).** R-57 바뀐 LaneZoom 계약 28/28 통과. B1·C1 빌드, 영향 묶음 실패 0. 관문 상태 불변(E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED, P2 INCOMPLETE). [설계 §0.79](PREVIEW-INTEGRATION-DESIGN.md#079-task-250--export-통합-기반-처리-경로-감사-공유-composition-계약-원본-충실도-단계-진단-2026-12-09)

**2026-12-08 · UI·편집 워크플로 다듬기(task 249).** 기본 나눔 65/35(D-060), 타임라인 맞춤(빈·짧은·5분·1·3시간), 모든 레인 맞춤 보강, 재생 헤드 따라가기, 프레임 번호, Transform 숫자 끌기·Spectrum 미세 조정을 앱 계층에서 구현했다. **종료(소유자 최종 검토):** 소유자가 UI-04·UI-05(M2 6/6)·UI-06(M3 6/6)과 UI-03 접근성 교정(B4, M4: 작은 창에서 아래 오디오 레인 스크롤 접근 PASS)을 확인했다. 최소 세로 배율 0.55와 압축 파형 15 pt를 승인했다(D-061·D-062, 보통 배율 24 pt 유지). B4 자동 회귀는 전부 통과가 아니다: LaneZoom `waveform.readableAtMinimum`이 이전 계약 아래 FAIL로 보존되고, 바뀐 계약 재실행이 남는다. UI-01은 자동 검증까지만 기록한다. UI-07 색 선택기 점은 NOT_REPRODUCED(고치지 않음). 640 → 580 pt 타임라인 높이 급변은 향후 개선(R-58)이다. 영역 선택·여러 클립 편집 R-56은 다음 타임라인 사용성 묶음으로 기록만 했다. 다음 제안은 Export 통합으로 돌아가는 것이다. [설계 §0.78](PREVIEW-INTEGRATION-DESIGN.md#078-task-249--ui편집-워크플로-다듬기-자동-검증-통과-소유자-수동-대기-2026-12-08)

**2026-12-08 · 저장소 체크포인트와 저장공간 정리 제안(task 248, 유지보수).** 소유자가 Task 247과 D-057·D-058을 수락했다. B4 소스와 task 148–247 문서를 커밋해 `feature/spectrum-effects`에 push했다. 소유자가 승인한 정확한 목록(613항목)을 삭제했다. 관리 예산 합산은 13.56 GiB, 실측 회수량은 25.12 GiB이고 예상 밖 무결성 실패는 0개다. 병합된 브랜치 5개를 정리했고, 작업 브랜치는 `feature/export-integration`이다. 정리 원장 정책은 D-059다. 다음은 Export 통합(`feature/export-integration` 제안)이고, main 병합과 UI 다듬기는 유보다. 빌드·실행·새 시험은 없다. [설계 §0.77](PREVIEW-INTEGRATION-DESIGN.md#077-task-248--저장소-체크포인트와-저장공간-정리-제안-2026-12-08)

**2026-12-08 · 끊김 없는 소리·영상 편집과 ⌘K 대상 선택(SP-EXPORT-E4D 247).** 소리가 이어지는 조각을 한 구간으로 계획하고(D-057) 소리가 걸린 render-equivalent Split·Undo·Redo도 재생을 유지한다. ⌘K는 선택 클립 → 같은 레인 → 고른 레인 → 유일한 대상, Spectrum 선택 시 연결 소리 순으로 대상을 고르고 경계·빈 곳·모호하면 자르지 않는다(D-058). 빌드 4회(계획 2 + 교정 2) 성공, 자동 회귀 통과, G4 FAIL 0, 소유자 수동 20/20 PASS. PCM 판정 불가 2·10i NOT_RUN 유지. 커밋 없음. [설계 §0.76](PREVIEW-INTEGRATION-DESIGN.md#076-task-247--소리-포함-끊김-없는-split과-cmd-k-대상-선택-소유자-수동-20-pass-2026-12-08)

**2026-12-08 · 통합 회귀와 실제 영상 Preview 확인(SP-EXPORT-E4D 245).** 소유자가 T244를 수락했다. T244-03 앱의 G5 7개 suite는 모두 PASS다(EditFix 30, Transform 11, Lane 18, Shortcut 44, Preview 5, SpectrumOverlay 65, SpectrumLifecycle 25, 독립 검증기 4개 PASS, 자막 suite NOT_RUN). 새 소유자 영상 수동 확인은 **M1(P1) 9 PASS / 1 FAIL, M2(legacy) 8 PASS / 1 FAIL / 1 NOT_TESTED**다. FAIL은 두 경로 모두 그룹 2(Split)의 덮개 구간 위치 이동이고, P1에서는 밝기 증가가 함께 보였다. DEBUG 측정(빌드 2회, 제품 변경 없음)으로 층 배치·렌더 내용 위치·프레임이 덮개와 출력에서 같다는 것을 확인했다. 재생 중 Split이 멈추는 것은 기존 편집 동작이다. 위치 이동과 P1 밝기의 원인은 미확정이다(화면 표현 단계·표시 색 처리 가설). 국소 결함이 확인되지 않아 교정하지 않았고, 교정은 ACCEPTANCE_PENDING이다. [설계 §0.73](PREVIEW-INTEGRATION-DESIGN.md#073-통합-회귀와-실제-영상-preview-확인--g5-77-pass-수동-m1-91-m2-811-split-덮개-증상-원인-미확정-task-245-2026-12-08-g5-pass--수동-fail-1씩--교정-acceptance_pending)

**2026-12-08 · 연속성 마무리 묶음(SP-EXPORT-E4D 244).** 소유자가 T243을 수락하고 다시 만들기 상한을 원래 편집 요청마다 2회로 올렸다. 일상적 결함 자율 수정과 최종 G4 실행을 같은 날 계속 승인했다. 빌드 3회: 1차 컴파일 실패(actor 격리), 2차·3차 성공(경고 차이 0). 2차 앱 G4에서 S2b 도구 결함 FAIL, 3차 앱 2주기 G4는 ACTIVATION_FAILED였고 둘 다 보존한다. **최종 G4(T244-03 앱 그대로, 실행 1회): 413검사 FAIL 0·NOT_EXERCISED 0, 19/19 실행(18 PASS, S11 RECORD).** S2b 정정 PASS, S3 blank 0/205, S3d 상한 안 blank 0/121, 상한 소진 fallback 확인(blank 6/2 RECORD), 디코드 22/22. 해제 대기 단계 소진 경로는 실행되지 않았다. 교정은 ACCEPTANCE_PENDING이다. [설계 §0.72](PREVIEW-INTEGRATION-DESIGN.md#072-연속성-마무리-묶음--최종-g4-v5-1919-실행-완료-s2b-정정s3s3d-연속성-확인-task-244-2026-12-08-g1-pass-2--최종-g4-fail-0--이전-failactivation_failed-보존--acceptance_pending)

**2026-12-08 · 합치기 실행 검증(SP-EXPORT-E4D 243).** 소유자가 HIDIdleTime 출시 관문을 없애고(참고 기록만), 조사·구현·빌드·자동 검증을 승인 경계 안에서 묶는 개발 방식을 승인했다. T240 앱으로 세션 2회를 돌렸다. 대조기는 109/109 두 번, **G1 v2 PASS**(40/40, blank 0), G2 PASS, G3 COMPLETE, 진행 판정 PASSED였다. **G4 v4**는 19개 중 17 PASS, S11 RECORD, S2b FAIL이다. S2b FAIL은 검사 기준 시각 결함이며 원시 trace는 즉시 재검증·덮개 선행·blank 0을 보인다. S3c 같은 차례 합치기 PASS(blank 0, T238 7/2), S3d fallback 정확성 PASS이나 연속성은 부정(blank 7/2), S3 노출 10/4, S5b 실제 audioOnly 해제 PASS, 디코드 번호 18/18이다. 교정은 ACCEPTANCE_PENDING이다. [설계 §0.71](PREVIEW-INTEGRATION-DESIGN.md#071-합치기-실행-검증--g1-pass-g4-v4-실행-task-243-2026-12-0708-g1-pass--g4-17-pass--s2b-도구-결함-fail--s11-record--acceptance_pending)

**2026-12-07 · 합치기 실행 검증 재시도 — 준비 관문 재미충족(SP-EXPORT-E4D 242).** task 241의 PREPARATION_FAILED/NOT_RUN이 수락됐다. 사전 점검은 PASS였다. T241 fixture 재사용은 sandbox 접근 범위 때문에 안전하게 성립하지 않아 새 검증 복사본을 썼다. 준비 관문에서 HIDIdleTime 최대가 10.10초(idle 재시작 19회)로 기준 20초에 못 미쳐 다시 **PREPARATION_FAILED**가 됐고, 앱은 실행하지 않았다. 대조기·G1–G4는 NOT_RUN, 교정은 ACCEPTANCE_PENDING이다. 다음은 task 243(읽기 전용 HIDIdleTime 조사, 제안). [설계 §0.70](PREVIEW-INTEGRATION-DESIGN.md#070-합치기-실행-검증-재시도--준비-관문-재미충족-task-242-2026-12-07-preparation_failed--앱-실행-0--matcherg1g4-not_run)

**2026-12-07 · 합치기 실행 검증 — 준비 관문 미충족(SP-EXPORT-E4D 241).** task 240 구현·빌드와 S2b/S2c 기대값, 표본 구간 overlay 전이가 수락됐다. 사전 점검(T240 앱·소스·manifest·G4 v4 19개 목록)은 PASS였다. 첫 세션의 HIDIdleTime 준비 관문은 60초 안에 최대 8.17초로 기준 20초에 못 미쳐 **PREPARATION_FAILED**가 됐고, 앱을 실행하지 않았다(재시도 없음). 대조기·G1·G2·G3·G4는 NOT_RUN이며, 합치기·즉시 재검증의 실행 증거는 없다. 교정은 ACCEPTANCE_PENDING이다. 다음은 task 242(같은 계약으로 실행 재시도, 제안). [설계 §0.69](PREVIEW-INTEGRATION-DESIGN.md#069-같은-차례-탐색-합치기-실행-검증--준비-관문-미충족-task-241-2026-12-07-preparation_failed--앱-실행-0--matcherg1g4-not_run)

**2026-12-07 · 같은 차례 탐색 합치기와 G4 v4(SP-EXPORT-E4D 240).** task 239 설계를 수락했다. `ProjectStore.swift`에 같은 차례 탐색 합치기(디코드 중 다시 만들 수 있는 첫 탐색은 main queue에 재목표 작업 하나만 예약하고, 그 실행 전 탐색은 재생 헤드만 바꾼다; 실행 때 요청·번호·회차를 다시 확인)와 타임라인 변경 즉시 재검증(띄우지 않은 덮개를 바로 다시 만들어 덮개 없는 직접 재구성 선설치를 막음)을 넣었다. 다시 만들기 상한 1회·fallback·S3 덮개 내리기·1000 ms 상한은 그대로이고 새 시간 정책은 없다. `CoverContinuitySelfTest.swift`는 `covercontinuity-v4`(19개 시나리오: S3c 같은 차례 합치기, 새 S3d 다른 차례 fallback, S2b·S2c 즉시 재검증, undoUndo frame 100과 출력 소유, S5b 사전 조건 정정, S11 색 첨부·덮개 이미지 속성, S9/S10 레이어 전이). 정적 검토 PASS, guarded DEBUG 빌드 1회 **BUILD_SUCCEEDED**, 새 경고 0. 실행은 0회이며 교정 수락은 ACCEPTANCE_PENDING이다. 다음은 task 241(실행, 제안). [설계 §0.68](PREVIEW-INTEGRATION-DESIGN.md#068-같은-차례-탐색-합치기와-g4-v4-검증-정교화-task-240-2026-12-07-구현--정적-검토-pass--build_succeeded--새-경고-0--실행-0--acceptance_pending)

**2026-12-07 · 반복 탐색 연속성과 남은 G4 증거 설계(SP-EXPORT-E4D 239).** 읽기 전용 분석·설계(소스 변경·빌드·실행 0). task 238 관측과 S3b 교정 성공(시험 범위)을 수락했다. S3c 노출 경로를 확인했다: 같은 main-actor 차례의 연속 탐색 두 번이 상한 1회에 닿아 fallback → 덮개 없이 항목을 바꾸고, 새 항목 표시 준비 전까지 blank(P1 38–62 ms). 권장안(제안)은 최신 요청 합치기(같은 차례 탐색 합치기, 선택적으로 차례가 다른 재목표 N). S2b undoUndo 판독 공백의 원인은 frame 130이 fixture 의도 검정 구간(120–149)이라는 점(시나리오·검사 계약 한계). S5b는 소리만 계획이 P1 선택을 건너뛰어 `legacyFlagDisabled`로 기록되는 것이 소스 의미이며 검사 사전 조건이 틀렸다. T235 fixture 검증 수 34/34 재확인. G4 준비 지연 중 입력 있음(기록). 저장공간 약 26.53 GiB. 수정은 없고 교정 수락은 ACCEPTANCE_PENDING. 다음은 task 240(제안, 소유자 결정 필요). [설계 §0.67](PREVIEW-INTEGRATION-DESIGN.md#067-반복-탐색-연속성과-남은-g4-증거-설계-task-239-2026-12-07-읽기-전용--설계-제안--구현-없음)

**2026-12-07 · 덮개 경합 교정 실행 검증(SP-EXPORT-E4D 238).** task 237과 S2b `undoUndo`를 수락하고 T237 앱으로 실행했다(세션 2회, fixture 생성 0). 대조기 109/109 ×2, **G1 v2 PASS**(40/40, blank 0, 보통 편집의 거부·다시 만들기·fallback 0), G2 PASS, G3 RECORD, 게이트 통과. **G4 v3**: 18개 시나리오 중 PASS 15, INCOMPLETE 2(S2b undoUndo 출력 번호 판독 공백, S5b 검증 도구 경로 기대로 NOT_RUN), RECORD 1(S11), FAIL 0. S3b는 탐색 뒤 frame 200 덮개만 활성화(T235 FAIL은 역사로 보존). S3c는 fallback 논리 PASS지만 덮개 없는 교체 중 blank 7/2(연속성 부정 증거). T235 번호 fixture 검증 수는 36이 아니라 34/34로 정정 기록. 교정 수락은 ACCEPTANCE_PENDING. 다음은 task 239(읽기 전용, 제안). [설계 §0.66](PREVIEW-INTEGRATION-DESIGN.md#066-덮개-경합-교정-실행-검증-task-238-2026-12-07-대조기-109109-2--g1-v2-pass--게이트-통과--g4-v3-pass-15--incomplete-2--record-1--fail-0)

**2026-12-07 · 덮개 경합 교정 구현과 guarded DEBUG 빌드(SP-EXPORT-E4D 237).** task 236 설계를 수락했다. B안(상한 1회 재목표)과 소유권 재검증을 구현했다. 편집 덮개 요청은 요청·프로젝트·세대·탐색 번호·재생 헤드를 기록하고, 디코드가 끝나 띄우기 직전에 다시 확인한다. 쓸모없어진 결과는 띄우지 않는다. 원래 요청마다 한 번만 다시 만들고, 그다음은 명시적 fallback이다(노출 가능). DEBUG 전용 디코드 보류 훅(기본 nil, 최대 400 ms)을 넣었다. G4 v3는 18개 시나리오다(S2b Split→Delete와 undoUndo, S2c, S3b, S3c, S5a/S5b, S9 legacy, S9/S10 구간, S11 독립 기준). 정적 검토 PASS, guarded DEBUG 빌드 1회 **BUILD_SUCCEEDED**, 새 경고 0. 실행은 0회다: 교정 수락·결함 해결은 주장하지 않는다(ACCEPTANCE_PENDING). 다음은 task 238(실행, 제안) 승인이다. [설계 §0.65](PREVIEW-INTEGRATION-DESIGN.md#065-덮개-경합-교정-구현과-guarded-debug-빌드-task-237-2026-12-07-소스-구현--정적-검토-pass--build_succeeded--새-경고-0--실행-0--acceptance_pending)

**2026-12-07 · 덮개 경합 교정 설계와 G4 실패 분석(SP-EXPORT-E4D 236, 읽기 전용).** task 235 관측을 수락했다(대조기는 시험한 범위 안에서만). S3b 원인을 소스로 확인했다: 탐색은 해제 대기 중인 덮개만 내리고, 디코드 대기 중인 덮개는 그대로 둔다. 디코드가 끝난 뒤 프레임을 다시 확인하지 않는다. 교정 제안은 상한 1회의 새 목표 다시 만들기다(버림만 쓰면 덮개 없는 교체가 되살아난다). S5는 검사 가정이 맞지 않는 것이다(영상 미디어가 등록돼 있으면 planner가 의도된 검정 영상을 만들어 `ready`, audioOnly 분기 미도달). S2b의 Undo는 직접 재구성 경로라 INCOMPLETE를 유지한다(Split→Delete와 DEBUG 디코드 보류로 재현하자는 제안). 구현 없음. 다음은 task 237(구현 + 빌드 1회, 제안) 승인이다. [설계 §0.64](PREVIEW-INTEGRATION-DESIGN.md#064-덮개-경합-교정-설계와-g4-실패-분석-task-236-2026-12-07-읽기-전용--설계-제안--구현-없음)

**2026-12-07 · 실제 이벤트 대조기와 조건부 Preview 검증(SP-EXPORT-E4D 235).** task 234를 수락하고 T234 앱으로 실행했다. 두 세션 모두 회귀 v2 109/109 PASS. **G1 v2 PASS**(40/40 완료 NOT_REPRODUCED, 키 입력 40/40, 빈 표본 0). G2 PASS, G3 RECORD. 진행 게이트를 통과해 번호 fixture를 1회 생성했다(독립 검증 PASS). G4 1회 결과: PASS 11, **FAIL 2**(S3b 디코드 중 탐색 뒤 이전 프레임 덮개 표시, S5 audioOnly 대신 ready 해제), INCOMPLETE 1(S2b 겹침 창 미도달), RECORD 1(S11). 디코드 번호 일치 14/14. uptime 41,677~42,844 s로 보고된 위험 구간 밖이었다(안전 주장 아님). **Preview correction ACCEPTANCE_PENDING.** 다음은 task 236(S3b·S5·S2b 읽기 전용 분석과 설계, 제안) 승인이다. [설계 §0.63](PREVIEW-INTEGRATION-DESIGN.md#063-실제-이벤트-대조기와-조건부-preview-검증-task-235-2026-12-07-회귀-109109-2--g1-v2-pass--게이트-통과--번호-fixture-pass--g4-pass-11--fail-2--incomplete-1--record-1)

**2026-12-07 · timestamp 버림 규칙 수정과 실제 이벤트 회귀(SP-EXPORT-E4D 234).** task 233 관측을 수락했다(G1 v2 FAIL 유지). 보존된 실제 이벤트(쌍 42개와 기록만 있는 Space 20개)를 분석했다. 전달되는 정수 ns는 `trunc(t×1e9)`(42/42)이고, 기록은 `Double(N)/1e9`(62/62)다. 이에 맞춰 DEBUG `KeyMatch`의 보낸 쪽은 버림, 기록 쪽은 정확한 표현일 때만 받도록 고쳤다. 회귀 `keymatch-regression-v2`는 109행이다(실행 안 함, Python 재구현 계산 108 PASS와 계산 불가 1). guarded DEBUG 빌드 1회 BUILD_SUCCEEDED, 경고는 T232와 같다. 앱 실행 0. **Preview correction ACCEPTANCE_PENDING.** 다음은 task 235(G1 v2 → 게이트 → G4) 승인이다. [설계 §0.62](PREVIEW-INTEGRATION-DESIGN.md#062-timestamp-버림-규칙-수정과-실제-이벤트-회귀-task-234-2026-12-07-debug-구현--말뭉치-일관--정적-검토-pass--build_succeeded--회귀-v2-109행-미실행--실행-0)

**2026-12-07 · 키 대조기 회귀와 조건부 Preview 검증(SP-EXPORT-E4D 233).** task 232를 수락했다. T232 앱으로 G1 v2를 1회 실행했다. 대조기 회귀 35/35 PASS, 준비 관문 READY(V 탐침 consumed 귀속). 결과는 **G1 v2 FAIL**이다: NOT_REPRODUCED 23/40, INCOMPLETE 17/40(KEY_NOT_ROUTED), Space 확인 실패 11. 원인은 검증 도구 결함이다. KeyRouting 기록은 timestamp를 정수 ns로 버리는데 `KeyMatch`는 반올림해서, 소수 부분 0.67인 키가 모두 1 ns 차이로 빠졌다. 17개 모두 consumed 기록이 있고 편집도 적용됐다. 제품 쪽 기록은 40/40에서 빈 표본 0, 정확한 +2, g0+2 재구성 1회, `ready` 해제, timeout 0, 순서 유효였다. 진행 게이트 미충족 → G4 NOT_RUN. **Preview correction ACCEPTANCE_PENDING.** 다음은 task 234(버림 규칙 수정, 제안) 승인이다. [설계 §0.61](PREVIEW-INTEGRATION-DESIGN.md#061-키-대조기-회귀와-조건부-preview-검증-task-233-2026-12-07-회귀-3535-pass--준비-ready--g1-v2-fail검증-도구--게이트-미충족--g4-not_run)

**2026-12-07 · 키 이벤트 대조 수정과 guarded DEBUG 빌드(SP-EXPORT-E4D 232).** task 231 관측을 수락했다(T231 G1 FAIL 유지). DEBUG 공용 키 대조기 `KeyMatch`를 추가했다. 보낸 쪽은 이벤트 자신의 timestamp를 쓰고, 양쪽을 정수 ns로 정규화하며, 허용 오차는 두지 않는다. 키 코드·수정 키·작업 id·순서·재사용 금지로 귀속한다. 회귀 사례 35줄을 소스로만 추가했고(준비 관문 전에 세션 안에서 실행, 이번에는 미실행), 정적 검토 게이트는 PASS다. guarded 빌드 1회 **BUILD_SUCCEEDED**: 오류 0, 경고 41/31로 T230과 같음, 컴파일러 RSS 최대 1231.3 MiB, 213초. 앱 `228599c7…`, dylib `875fd644…`. 실행 0, 제품 동작 변경 0. **Preview correction ACCEPTANCE_PENDING.** 다음은 task 233(G1 v2 → 게이트 → fixture → G4) 승인이다. [설계 §0.60](PREVIEW-INTEGRATION-DESIGN.md#060-키-이벤트-대조-수정과-guarded-debug-빌드-task-232-2026-12-07-debug-구현--정적-검토-pass--build_succeeded--회귀-사례-미실행--실행-0)

**2026-12-07 · BlankRepro v2·조건부 G4 검증(SP-EXPORT-E4D 231).** task 230 빌드를 수락했다. T230 앱으로 G1 v2를 1회 실행했다: 창 준비 조건은 모두 참이었지만 V 탐침이 `PROBE_FAILED`로 판정돼 **G1 v2 FAIL**(40/40 NOT_RUN)이다. trace에는 탐침 키를 KeyRouting이 소비한 기록이 있다. 다만 확인 코드가 timestamp를 Double 비트로 정확히 비교했고, 이벤트 값이 정수 ns로 반올림돼 1 ULP 차이가 나서 놓쳤다. 이는 DEBUG 검증 도구 결함이고 판정은 유지한다. 진행 게이트 미충족 → 번호 fixture·G4 NOT_RUN. 앱 세션 1회, 재시도·빌드·소스 변경 0. **Preview correction ACCEPTANCE_PENDING.** 다음은 검증 도구 수정 task 232(제안) 승인이다. [설계 §0.59](PREVIEW-INTEGRATION-DESIGN.md#059-blankrepro-v2조건부-g4-검증-task-231-2026-12-07-g1-v2-failprobe_failed--게이트-미충족--fixtureg4-not_run)

**2026-12-07 · BlankRepro v2 guarded DEBUG 빌드(SP-EXPORT-E4D 230).** task 229 구현을 소스 수준에서 수락했다. 빌드 전 고정 목록을 대조했다: 17개(변경 4·추가 3·불변 10)이며, task 229의 "16"은 보고 오류였다. guarded 빌드 1회: **BUILD_SUCCEEDED**, 오류 0, 207초, 최대 컴파일러 RSS 1236.5 MiB, 트리 1.82 GiB, guard 중지 없음, 저장공간 +0.38 GiB. 경고 41/31은 T226과 같은 집합이고 새 경고는 0이다. v2, 준비 관문·trace, G4 15개 시나리오, v1, L-4 계측이 바이너리에 들어 있음을 정적으로 확인했다. 서명은 유효하고 entitlement는 T226과 같다. 앱 `4d3603b3…`, dylib `328c40fb…`. **실행 0, Preview correction ACCEPTANCE_PENDING, T227 G1 FAIL 유지.** 다음은 task 231 실행 승인이다. [설계 §0.58](PREVIEW-INTEGRATION-DESIGN.md#058-blankrepro-v2-guarded-debug-빌드-task-230-2026-12-07-build_succeeded--새-경고-0--실행-0--acceptance_pending)

**2026-12-07 · BlankRepro v2·키보드 준비·G4 보강 구현(SP-EXPORT-E4D 229, DEBUG 소스·정적 검토만).** task 228 설계를 수락하고 구현했다. 새 파일 2개: `BlankReproV2SelfTest.swift`(`-OTFBlankReproV2Test`, `blankrepro-v2-result.json`, 경로별 정확한 전이, v1 규칙 결과 병기), `KeyboardReadiness.swift`(`EditTrace`, 10초 준비 관문, V 탐침, 직접 경로 대체 없음). 기존 파일: `ProjectStore`·`ContentView`·`KeyRouting`에는 DEBUG trace를 추가만 했고(역적용 해시로 확인), `OnTheFrameApp`에는 실행 분기를 넣었다. G4(`covercontinuity-v2`)에는 준비 관문과 S2·S8 보강, S2b·S3b·S6b, H-3 요약을 넣었다. v1·LaneSelfTest는 그대로다. A-010은 `-OTFLayerDiag`가 일반 재구성 경로의 시각 0 동일성 확인에 조건부로 적합하다(한계 기록). **컴파일·빌드·시험·실행 0. Preview correction ACCEPTANCE_PENDING, T227 G1 FAIL 유지.** 다음은 task 230 guarded 빌드 승인이다. [설계 §0.57](PREVIEW-INTEGRATION-DESIGN.md#057-blankrepro-v2키보드-준비g4-보강-구현-task-229-2026-12-07-debug-소스-구현--정적-검토만--컴파일실행-0--acceptance_pending)

**2026-12-07 · BlankRepro v2 계약과 키보드 준비 설계(SP-EXPORT-E4D 228, 설계만).** task 227 관측을 수락하고 **T227 G1 FAIL**을 그대로 두었다. 소스 추적 결과, 덮개 경로의 generation +2는 무효화 전용 증가(`stillRebuild`) 1개와 실제 재구성(`timelineChanged`) 1개다. T227 원시 표본 40/40에서 `g0+1` 적용 0, 새 항목은 `g0+2`에서만, 교체 1회로 확인했다. 의도된 설계이며 제품 의미는 바꾸지 않는다. 대체·늦은 callback의 실행 안전성은 NOT_ESTABLISHED다. 제안: v1을 보존한 별도 `blankrepro-v2`(경로별 정확한 전이, 무효화와 중복 재구성 구별, 사건 시각 기반 순서·해제 이유), 직접 경로 대체를 금지한 키보드 준비 관문, DEBUG trace. 소스로 찾은 위험 H-1(디코딩 대기 중 탐색 시 틀린 프레임 덮개 가능)·H-2(대기 중 두 번째 편집의 추가 재구성)는 미검증이다. **Preview correction ACCEPTANCE_PENDING.** 다음은 task 229 구현 승인이다. [설계 §0.56](PREVIEW-INTEGRATION-DESIGN.md#056-blankrepro-v2-계약과-키보드-준비-설계-task-228-2026-12-07-설계-제안--미구현--t227-g1-fail-유지)

**2026-12-07 · 프리뷰 연속성 교정 검증(SP-EXPORT-E4D 227).** task 226을 수락했다. T226 앱으로 G1(원래 BlankRepro 40작업)을 1회 실행했다. 빈 대리 표본은 40개 작업 모두 0이었다(T223 224개). 그러나 바뀌지 않은 계약에서 **40/40 INCOMPLETE**였다. 덮개 경로가 generation을 2 올려 판정 조건(증가 1)과 맞지 않기 때문이다. 이 충돌은 실행 전에 발견했고, 소유자 결정으로 계약을 바꾸지 않고 실행했다. 또 앱이 활성화되지 않아 40/40이 키 이벤트가 아닌 직접 저장소 동작으로 실행됐다. **G1 FAIL, 진행 게이트 미충족 → 프레임 번호 fixture 생성·G4 NOT_RUN.** G2: 덮개 표시 40/40, 교체 전 덮개 37/40(3개는 표본 해상도로 NOT_ESTABLISHED), 이른 해제 0, 상한 해제는 시간으로 배제, 해제 이유·대체 세대는 NOT_ESTABLISHED. G3: 명령 → 교체 중앙값 약 +12 ms(RECORD). **Preview correction ACCEPTANCE_PENDING, 검은 화면 원인 UNCONFIRMED.** 다음은 G1 계약 처리와 키 경로 사전 조건에 대한 소유자 결정이다. [설계 §0.55](PREVIEW-INTEGRATION-DESIGN.md#055-프리뷰-연속성-교정-검증-task-227-2026-12-07-g1-fail--진행-게이트-미충족--g4-not_run--acceptance_pending)

**2026-12-07 · 프리뷰 연속성 교정 빌드(SP-EXPORT-E4D 226).** task 225를 소스 수준에서 수락했다. guarded DEBUG 빌드 1회가 BUILD_SUCCEEDED였다(새 경고 0, guard 중지 없음, 교정·G4 검사 포함 확인, 서명 정상). 앱 실행과 fixture 생성은 하지 않았다. **Preview correction RUNTIME_UNVERIFIED, 검은 화면 원인 UNCONFIRMED.** 다음 제안은 task 227 자동 검증이다. [설계 §0.54](PREVIEW-INTEGRATION-DESIGN.md#054-프리뷰-연속성-교정-guarded-debug-빌드-task-226-2026-12-07-build_succeeded--실행-안-함--runtime_unverified)

**2026-12-07 · 프리뷰 연속성 교정 구현(SP-EXPORT-E4D 225, 미컴파일·미실행).** task 224 설계를 수락하고 A안을 소스로 구현했다. 영상 클립 Split·Undo·Redo가 영상 입력을 바꿀 때 편집 뒤 재생 헤드 프레임 덮개를 먼저 띄우고, 새 항목의 설치 회차가 소유한 표시 준비 뒤에 내린다. 덮개 상한은 1000 ms 안전 상한이며 해제 이유를 구분한다. Transform 덮개도 같은 해제 조건을 쓴다. DEBUG G4 검사와 프레임 번호 fixture 설계를 더했다. **Preview correction RUNTIME_UNVERIFIED, 검은 화면 원인 UNCONFIRMED, P2 INCOMPLETE.** 다음 제안은 task 226 빌드다. [설계 §0.53](PREVIEW-INTEGRATION-DESIGN.md#053-프리뷰-연속성-교정-구현-task-225-2026-12-07-구현정적-검토--미컴파일미실행--runtime_unverified)

**2026-12-06 · 프리뷰 연속성 교정 설계(SP-EXPORT-E4D 224, 미구현).** task 223을 수락했다. Split·Undo·Redo 재구성에 기존 still-cover(목표 상태의 재생 헤드 프레임 덮개 → 새 항목 표시 준비 뒤 해제)를 재사용하는 A안을 권장한다. 세대·항목 소유, 해제·대체·실패 규칙, 실제 검정 보존을 정의했다. 검증은 T223 기준 40작업 NOT_REPRODUCED 목표와 프레임 정확성·오래된 덮개 방지 추가 검사로 한다. 구현·빌드·시험은 하지 않았다. **검은 화면 원인 UNCONFIRMED, P2 INCOMPLETE, CIContext NON_SHARED, E4-d NO-GO, 공개 Spectrum Export 비활성, R-51 미충족.** [설계 §0.52](PREVIEW-INTEGRATION-DESIGN.md#052-프리뷰-연속성-교정-설계-task-224-2026-12-06-설계-제안--미구현) · [인계](HANDOFF.md)

**2026-12-06 · Split/Undo 빈 화면 자동 재현(SP-EXPORT-E4D 223).** T222 앱으로 1회 실행해 P1·legacy × 정지·재생 × Split·Undo 40개 작업이 모두 준비 상태 기반 대리 지표에서 빈 화면을 재현했다(키 입력 경로, 관측 완전). 빈 화면은 새 재생 항목이 표시 준비되기 전의 틈이며, P1(약 28 ms)이 legacy(약 8 ms)보다 길다. 물리 화면 증거와 원인 확정은 아니고, 제품은 바꾸지 않았다. 다음은 교정 설계(task 224) **제안**이다. **검은 화면 원인 UNCONFIRMED, P2 INCOMPLETE, CIContext NON_SHARED, E4-d NO-GO, 공개 Spectrum Export 비활성, R-51 미충족.** [설계 §0.51](PREVIEW-INTEGRATION-DESIGN.md#051-splitundo-빈-화면-자동-재현-실행-task-223-2026-12-06-4040-reproduced대리-지표--원인-미확정) · [인계](HANDOFF.md)

**2026-12-06 · 재현 자체 검사 guarded DEBUG 빌드(SP-EXPORT-E4D 222) BUILD_SUCCEEDED.** task 221 구현을 수락했다. 빌드 1회가 경고 증가 없이(41/31) 성공했고, 자원은 guard 한도 안이었다. 새 자체 검사는 debug dylib에 포함됐다. 앱 실행·fixture 생성·재현은 하지 않았다(정적 포함은 실행 검증이 아님). 다음은 task 223 실행 **제안**이다. **검은 화면 원인 UNCONFIRMED, P2 INCOMPLETE, CIContext NON_SHARED, E4-d NO-GO, 공개 Spectrum Export 비활성, R-51 미충족.** [설계 §0.50](PREVIEW-INTEGRATION-DESIGN.md#050-재현-자체-검사-guarded-debug-빌드-task-222-2026-12-06-build_succeeded--실행-안-함) · [인계](HANDOFF.md)

**2026-12-06 · Split/Undo 빈 화면 재현 자체 검사 구현(SP-EXPORT-E4D 221, 미컴파일).** task 220을 수락했다(원인 UNCONFIRMED). P1·legacy, 정지·재생, Split·Undo 8조합을 각 5회 재는 DEBUG 자체 검사를 추가했다. 기존 4 ms 빈 화면 표본 정의를 그대로 쓴다. 제품 동작은 바꾸지 않았다. 컴파일·실행·재현은 하지 않았다. 다음은 빌드(task 222)와 실행(task 223) **제안**이다. **P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, CIContext NON_SHARED, E4-d NO-GO, 공개 Spectrum Export 비활성, R-51 미충족.** [설계 §0.49](PREVIEW-INTEGRATION-DESIGN.md#049-splitundo-빈-화면-재현-자체-검사-구현-task-221-2026-12-06-debug-자체-검사-구현--미컴파일--미실행) · [인계](HANDOFF.md)

**2026-12-06 · 프리뷰 검은 화면·초과 재구성 조사(SP-EXPORT-E4D 220, 읽기 전용).** task 219를 L-4_MEASURED_RECORD로 수락했고 CIContext 비공유 구조를 유지한다(공유·최적화 보류, 성능 수락 PENDING). 편집 때 잠깐 보인 검은 화면은 자르기·되돌리기가 덮개 없이 프리뷰 항목을 바꾸는 P1·legacy 공통 경로가 가장 가능성 높은 원인이다(추정, 지속 시간 미측정). 초과 설치 8개는 앱이 실행한 별개의 편집 명령이며 중복 재구성이 아니다. 파일 선택 문제는 UX 결함 후보로 등록했다. 소스·빌드·실행 변경 없음. **열린 문제:** 자르기·되돌리기 시 프리뷰 검은 화면(재현 검사 제안 task 221), 파일 선택 UX 후보. **P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, E4-d NO-GO, 공개 Spectrum Export 비활성, R-51 미충족.** [설계 §0.48](PREVIEW-INTEGRATION-DESIGN.md#048-프리뷰-검은-화면과-초과-재구성-조사-task-220-2026-12-06-읽기-전용-조사--원인-추정) · [인계](HANDOFF.md)

**2026-12-06 · L-4 M2 런타임 측정(SP-EXPORT-E4D 219, 앱 실행 1회).** task 217 DEBUG 앱을 소유자가 고정 대본(정지 10, 재생 10, legacy 대조 5)으로 조작했고, 917초에 guard 중지 없이 정상 종료했다. 판정은 **L-4_MEASURED_RECORD**(검토 항목 있음)다. CIContext 초기화 호출은 콜드 24.8 ms, 반복 중앙값 15.6 ms였다. 수명 주기 기록은 모두 맞았다(합성기 48 생성=분리=해제, 렌더 실패 0). 소유자는 편집할 때마다 잠깐 검은 화면을 P1·legacy 모두에서 보았다(원인 미확인). 성능 수락이나 P2 수락이 아니다. **P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, E4-d NO-GO, 공개 Spectrum Export 비활성, R-51 미충족.** [설계 §0.47](PREVIEW-INTEGRATION-DESIGN.md#047-l-4-m2-런타임-측정-세션-task-219-2026-12-06-l-4_measured_record--검토-항목-있음) · [인계](HANDOFF.md)

**2026-12-06 · 표적 Engine 회귀와 저장공간 검토(SP-EXPORT-E4D 218, 시험 1회, 정리 없음).** task 217을 수락했다. P1 시험 62개를 guard 아래 1회 실행해 모두 통과했다(**PASS_FOCUSED_ENGINE_REGRESSION**, 새 경고 0, T211과 같음). 진단이 꺼진 경로만 확인한 것이며, 전체 Engine 수락이나 L-4 측정이 아니다. 저장공간 관리 기준(30 GiB 조사, 35 GiB 소유자 검토, 39.25 GiB guard)을 기록했다. 관리 산출물은 19.87 GiB로 정상 구간이고, 정리 후보는 읽기 전용으로 목록만 만들었다(삭제 없음). 다음은 L-4 측정 세션 **제안**이다(task 219, 미승인). **P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, E4-d NO-GO, 공개 Spectrum Export 비활성, R-51 미충족.** [설계 §0.46](PREVIEW-INTEGRATION-DESIGN.md#046-focused-engine-회귀와-저장공간-검토-task-218-2026-12-06-pass_focused_engine_regression--정리-없음) · [인계](HANDOFF.md)

**2026-12-06 · L-4 계측 guarded DEBUG 빌드(SP-EXPORT-E4D 217, 빌드 1회, 실행 없음).** task 216 계측을 소스 수준에서 수락했고 guarded DEBUG 빌드 1회가 **BUILD_SUCCEEDED**였다(오류 0, 새 경고 0, guard 중지 없음, 컴파일러 최대 1237.2 MiB/1280). 산출물에 계측 이벤트 5종이 들어 있음을 정적으로 확인했다. 앱 실행과 시험은 하지 않았고 L-4는 아직 측정되지 않았다(P2 INCOMPLETE). 다음은 M2 격리 세션 계약 **제안**이다(task 218, 미승인). **P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P3 NOT_STARTED, E4-d NO-GO, 공개 Spectrum Export 비활성, R-51 미충족.** [설계 §0.45](PREVIEW-INTEGRATION-DESIGN.md#045-l-4-계측-guarded-debug-빌드-task-217-2026-12-06-build_succeeded--실행-없음) · [인계](HANDOFF.md)

**2026-12-06 · L-4 DEBUG 계측 구현(SP-EXPORT-E4D 216, 소스만, 미컴파일·미실행).** 승인된 M2 계측 D1–D5를 DEBUG 전용으로 넣었다. normalizer 생성, 첫·두 번째·이후 렌더, `CIContext` 초기화 호출, item 재구성 시작→설치, 프로세스 물리 footprint다. `-OTFPreviewDiagnostics`가 없으면 동작하지 않고, Release와 P1 활성화는 바뀌지 않는다. 컴파일·빌드·시험·실행을 하지 않았으므로 L-4는 아직 측정되지 않았다(P2 INCOMPLETE 그대로). 다음은 guarded DEBUG 빌드 계약 **제안**이다(task 217, 미승인). **P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P3 NOT_STARTED, E4-d NO-GO, 공개 Spectrum Export 비활성, R-51 미충족.** [설계 §0.44](PREVIEW-INTEGRATION-DESIGN.md#044-l-4-debug-계측-구현-task-216-2026-12-06-구현--미컴파일--미실행) · [인계](HANDOFF.md)

**2026-12-02 · P1 조건부 기술 수락과 L-4 측정 설계(SP-EXPORT-E4D 215, 소유자 결정 + 설계 제안).** 소유자가 P1을 **CONDITIONALLY_ACCEPTED_TECHNICAL**로 정했다. P2는 **INCOMPLETE**, P3는 **NOT_STARTED**다. 한계는 A3 나머지 회귀(P3로), 드문 취소 미실행, mono09 INCONCLUSIVE, Reader 시간 범위 공백, 물리적 화면 표시 미검증이다. 제품 활성화·공개 Export·Release 배포·최종 수락은 허용하지 않았다. L-4는 기존 진단으로 직접 잴 수 없어 최소 DEBUG 계측과 격리 세션 1회를 **제안**했다. P3 실행 전에 L-4 측정이 필요하다. **E4-d NO-GO, 공개 Spectrum Export 비활성, R-51 미충족.** [설계 §0.43](PREVIEW-INTEGRATION-DESIGN.md#043-p1-조건부-기술-수락과-l-4-측정-설계-task-215-2026-12-02-결정-기록--측정-설계-제안) · [인계](HANDOFF.md)

**2026-12-02 · P1/P2 기술 수락 검토(SP-EXPORT-E4D 214, 문서만, 결정 대기).** 수락 표를 갱신했다. P1의 이전 차단 요소(플래그 꺼짐 회귀, Release 격리·동작)는 시험한 범위 안에서 충족됐다. P2는 드문 취소 미실행과 L-4 측정 0 때문에 미완료다. 소유자 결정 목록과 수락 선택지를 만들었고, 권고는 P1 조건부 기술 수락 + P2 미완료 유지다. **P1/P2 수락 PENDING, E4-d NO-GO, 공개 Spectrum Export 비활성, R-51 미충족.** [설계 §0.42](PREVIEW-INTEGRATION-DESIGN.md#042-p1p2-기술-수락-검토-task-214-2026-12-02-검토결정-대기) · [인계](HANDOFF.md)

**2026-12-02 · 플래그 꺼짐 앱 자체 검사 통과(SP-EXPORT-E4D 213, 제한된 범위).** task 192 DEBUG 앱과 task 211 판정기를 다시 빌드하지 않고 썼다. P1·진단 인수 없이 샌드박스 앱 자체 검사를 1회 실행했다. 62/62가 통과했고 행 목록은 2026-11-23과 같다. `otf-dev verify`도 통과했다(export 235/235, 29.97·VFR 원본 timed 378/378, 경계·onset 일치). 판정 **PASS_FLAG_OFF_APP_SELFTEST** — 두 레인 레거시 경로만 대상이며, 여섯 레인·자막·Spectrum·이미지·P1 켜짐은 다루지 않는다. 전체 앱 회귀나 수락이 아니다. 정본 `selftest.sh`의 결함은 검증 인프라 백로그(제안)로 기록했다. **E4-d NO-GO, 공개 Spectrum Export 비활성, P1/P2 수락 보류, R-51 미충족.** [설계 §0.41](PREVIEW-INTEGRATION-DESIGN.md#041-플래그-꺼짐-앱-자체-검사-회귀-task-213-2026-12-02-pass_flag_off_app_selftest) · [인계](HANDOFF.md)

**2026-12-02 · 앱 자체 검사 회귀 준비(SP-EXPORT-E4D 212, 조사·설계만).** 소유자가 task 211을 제한된 판정 그대로 수락했다. `app/scripts/selftest.sh`와 관련 도구를 읽기 전용으로 검사했다. 그 결과 스크립트를 그대로 실행하면 저장소 안에 쓰고, guard 없이 Swift 빌드를 하며, 빌드 실패를 가려 오래된 판정기를 쓸 수 있고, 증거 폴더를 지운다. 그래서 외부 `Results/` 실행 계약을 **제안**했다. 기존 task 192 DEBUG 앱, task 211 `otf-dev`, 기존 생성 fixture를 해시 검사 뒤 재사용할 수 있어 새 빌드는 필요하지 않다. 기대 결과는 앱 검사 62행과 내보내기 판정 2개다. 빌드·fixture 생성·시험·앱 실행은 하지 않았다. **E4-d NO-GO, 공개 Spectrum Export 비활성, P1/P2 수락 보류, R-51 미충족.** [설계 §0.40](PREVIEW-INTEGRATION-DESIGN.md#040-앱-자체-검사-회귀-준비-task-212-2026-12-02-조사설계) · [인계](HANDOFF.md)

**2026-12-01 · Engine 전체 회귀 완료(제한된 판정, SP-EXPORT-E4D 211, 소스 변경 없음).** 보정한 실행 환경으로 필터 없는 Engine 시험을 1회 실행했다. 684개 모두 실행됐고, 필수 506개 중 502개 통과·4개는 알려진 결함으로 실패했으며 건너뜀은 0이다. 영상 probe 19/19, 결합 캐시 시험 7/7, 수정 시험 4/4, P1 관련 62/62가 통과했고 새 경고는 0이다(종료 코드 1, 실패 줄 16). 2.25× 가장자리 시험의 단언 기록 하나가 빠지는 현상은 소유자 승인 예외 범위 안이다. 판정 **NO_NEW_REGRESSION_WITH_KNOWN_FAILURES_AND_REPORTING_GAP** — 깨끗한 PASS나 수락이 아니다. 가장자리 결함 3개와 표기 없는 SD 색은 R-51 열린 항목이다. **E4-d NO-GO, 공개 Spectrum Export 비활성, P1/P2 수락 보류, R-51 미충족.** [설계 §0.39](PREVIEW-INTEGRATION-DESIGN.md#039-보고-공백-예외를-둔-engine-전체-회귀-task-211-2026-12-01-no_new_regression_with_known_failures_and_reporting_gap) · [인계](HANDOFF.md)

**2026-12-01 · 2.25× 단언 기록 차이 조사(SP-EXPORT-E4D 209–210, 소스 변경·재빌드 없음).** 영상 probe 필수 19/19를 수락했고, 결합된 C 시험 7개의 실행을 승인했다. 가장자리 시험의 기계어는 모든 빌드에서 같다. `swift test`에서 14를 기록한 번들이 직접 xctest 실행에서는 15를 기록했다. 따라서 task 204와의 상관관계는 원인이 아니며, 원인은 미확립이다(렌더링 값은 같음). 진행 관문을 충족하지 못해 전체 suite(task 210)는 **실행하지 않았다**. **E4-d NO-GO, 공개 Spectrum Export 비활성, P1/P2 수락 보류, R-51 미충족.** [설계 §0.38](PREVIEW-INTEGRATION-DESIGN.md#038-225-단언-기록-차이-조사-task-209210-2026-12-01-209-원인-미확립--210-not_executed) · [인계](HANDOFF.md)

**2026-12-01 · 필수 시험 범위 보정과 2.25× 단언 조사(SP-EXPORT-E4D 206–208, 소스 변경 없음).** 소유자가 task 203·204를 수락했고, `StillImageProbeTests` 19개를 M에 두며 `OTF_STILL_PROBE_RUN`을 필수 실행 환경에 넣었다. 표적 1회에서 영상 probe 필수 시험 19개가 모두 통과했다. 그러나 2.25× 가장자리 시험의 단언 하나가 기록되지 않는 현상이 단독 실행에서도 재현됐고 원인은 미확인이다(출력은 같은 값). 같은 변수가 C 시험 7개를 함께 켜는 결합도 발견했다. 그래서 전체 suite(task 208)는 **실행하지 않았다**. task 205 FAIL / INCOMPLETE 유지. **E4-d NO-GO, 공개 Spectrum Export 비활성, P1/P2 수락 보류, R-51 미충족.** [설계 §0.37](PREVIEW-INTEGRATION-DESIGN.md#037-필수-시험-범위-보정과-225-단언-조사-task-206208-2026-12-01-206-조사-완료--207-중지--208-not_executed) · [인계](HANDOFF.md)

**2026-12-01 · HEAD 비교·시험 계약 수정·Engine 전체 회귀(SP-EXPORT-E4D 203–205, 시험 전용 수정, 제품 동작 변경 없음).** 소유자가 task 202 분류와 실행 계약(필수 `OTF_MODEL03_RUN`)을 승인했다. HEAD f5b4209 대 후보 표적 비교(61개)에서 새 회귀는 0이고 기존 실패 6개는 값이 같다. 오래된 형식 기대값 2곳과 환경 변수 처리 2곳을 시험에서만 고쳤다. Engine 전체 1회는 **FAIL / INCOMPLETE**다: 684개 모두 실행, 중단 0, 통과 495·실패 4·건너뜀 185, 종료 코드 1. 이전 통과 시험 회귀 0, 수정 시험과 P1 관련 62개 통과. 그러나 필수(M)로 분류된 `StillImageProbeTests` 19개가 클래스 수준 opt-in 게이트로 건너뛰어졌고(분류 결함), 2.25× 가장자리 시험의 단언 하나가 설명 없이 기록되지 않았다. 가장자리 결함 3개와 표기 없는 SD 색은 R-51 열린 항목으로 남는다. **E4-d NO-GO, 공개 Spectrum Export 비활성, P1/P2 수락 보류, R-51 미충족.** [설계 §0.36](PREVIEW-INTEGRATION-DESIGN.md#036-head-비교시험-계약-수정engine-전체-회귀-task-203205-2026-12-01-203-비교-완료--204-소스-검사-통과--205-failincomplete) · [인계](HANDOFF.md)

**2026-12-01 · Engine 회귀 계약과 실패 조사(SP-EXPORT-E4D 202, 조사·설계만, 제품 동작 변경 없음).** 소유자가 R3 충족을 수락했다. task 201 중단의 원인은 기존 넓은 실행 계약에 있던 필수 `OTF_MODEL03_RUN`(실행마다 새 빈 폴더)을 실행기가 빠뜨린 것이다. 미실행 159개 중 119개가 필수 회귀(Timeline·자막·Transform·파형·정지 이미지 코덱/모델 등)다. 형식 기대값 실패 2개는 HEAD 상수와 충돌하는 오래된 시험 기대값이고 최소 수정안을 제안했다. 가장자리 실패 3개와 표기 없는 SD 색 실패 1개는 2026-11-24(P1 이전) 실행에서도 같은 값으로 실패했고 R-51과 연결된 열린 항목으로 남긴다. 전체 suite 계약(M 506·C 24·X 5·D 149)과 HEAD f5b4209 대 후보의 표적 비교(시험 실행 2회)를 제안했다. **E4-d NO-GO, 공개 Spectrum Export 비활성, P1/P2 수락 보류, R-51 미충족.** [설계 §0.35](PREVIEW-INTEGRATION-DESIGN.md#035-engine-회귀-계약과-실패-조사-task-202-2026-12-01-조사설계) · [인계](HANDOFF.md)

**2026-12-01 · R3 완료와 Engine 전체 회귀(SP-EXPORT-E4D 200–201, 제품 동작 변경 없음).** Release 앱 보완 실행에서 저장·다시 열기, 이미지·DEBUG 제한, 새 프로젝트의 진짜 1초 내보내기(1.0초·30프레임·1920×1080, 소유자 육안 차이 없음)를 확인해 **R3를 충족**했다(task 199+200, 로컬 검증 산출물 범위). 이어 P1 플래그를 끈 Engine 전체 시험을 1회 실행했지만 **FAIL/INCOMPLETE**다: 684개 중 525개를 실행한 뒤 한 시험이 환경 변수 `OTF_MODEL03_RUN`을 강제로 풀다 중단됐고, 통과 391·건너뜀 126·실패 7(오래된 형식 기대값 2, 환경 전제 1, 알려진 끝 열·행 결함 3, 표기 없는 SD 색 1), 159개 미실행. P1 관련 시험 62개는 통과했다. 내보내기 범위 UX·성능 측정은 백로그 제안이다. **E4-d NO-GO, 공개 Spectrum Export 비활성, P1/P2 수락 보류, R-51 미충족.** [설계 §0.34](PREVIEW-INTEGRATION-DESIGN.md#034-r3-완료와-engine-전체-회귀-task-200201-2026-12-01-r3-충족--engine-fail) · [인계](HANDOFF.md)

**2026-12-01 · R3 Release 실행 확인(SP-EXPORT-E4D 199, 제품 동작 변경 없음).** task 197 Release 앱을 소유자가 1회 조작했다. 시작, 가져오기·재생(SD709·SD601·09-monochrome·톤), seek·분할·트림·Undo/Redo, Spectrum 만들기, **Spectrum이 있으면 저장 패널 전에 내보내기 차단**, Spectrum을 지운 뒤 일반 내보내기 완료(1920×1080, 소유자 육안 차이 없음), 정상 종료에서 결함이 관측되지 않았다. 판정은 **INCOMPLETE_EVIDENCE**다: 저장·다시 열기와 이미지·DEBUG 제한의 실행 확인을 하지 못했다. 내보낸 파일 길이가 타임라인 길이를 따른 것(D-020, 일반 삭제는 길이 유지)을 처음에 결함으로 잘못 분류해 중지했기 때문이다. 분류는 철회했다. 실행 1회, 재실행 없음. **E4-d NO-GO, 공개 Spectrum Export 비활성, P1/P2 수락 보류, R-51 미충족.** [설계 §0.33](PREVIEW-INTEGRATION-DESIGN.md#033-r3-release-실행-확인-task-199-2026-12-01-incomplete_evidence) · [인계](HANDOFF.md)

**2026-12-01 · Release 정적 격리 검증 완료(SP-EXPORT-E4D 198, 제품 동작 변경 없음).** 소유자가 task 197 로컬 검증 산출물의 `get-task-allow`를 이 산출물에만 허용했다(배포 산출물에는 금지, 배포 서명·공증 별도 검증 필요). 같은 산출물로 남은 정적 검사를 마쳤다: **R2_PASS_LOCAL_VERIFICATION_ONLY**. DEBUG 하네스·증명·진단·P1 활성화·테스트 hook·DEBUG Spectrum Export·이미지 가져오기 활성화가 실행 파일 문자열·기호·dSYM 어디에도 없고(`-OTF` 문자열 0개), Engine P1 코드는 남아 있지만 참조되지 않으며, Spectrum 사전 차단 문구가 있다. 빌드·실행·재서명은 없었다. Release 실행 동작(R3)과 배포 준비는 **미검증**. 자원 정책 감사 항목: 컴파일러 hard 한도의 독립 강제 부재. **E4-d NO-GO, 공개 Spectrum Export 비활성, P1/P2 수락 보류, R-51 미충족.** [설계 §0.32](PREVIEW-INTEGRATION-DESIGN.md#032-release-정적-격리-검증-완료-task-198-2026-12-01-r2_pass_local_verification_only) · [인계](HANDOFF.md)

**2026-12-01 · Release 빌드 R1 통과, R2 entitlement에서 중지(SP-EXPORT-E4D 197, 제품 동작 변경 없음).** 이 빌드 1회에만 컴파일러 RSS 임시 한도(1792/1920/2048 MiB)를 두고 Release 구성 그대로 빌드했다. **BUILD SUCCEEDED**, 앱 모듈 컴파일러 최대 1391.6 MiB(getrusage 1397.6 MiB), 새 경고 0, 컴파일 조건에 DEBUG 없음. 정적 검사에서 arm64·minos 15.0·임시 번들 ID·엄격 서명·dSYM은 통과했지만, 서명 entitlement에 Xcode가 넣은 `get-task-allow`가 있어 승인 체크리스트에 따라 멈췄다. DEBUG 격리 문자열·기호 검사는 하지 않았고 앱도 실행하지 않았다. 정본 자원 정책은 바뀌지 않았다. Release 격리·제품 동작은 **NOT_VERIFIED**. **E4-d NO-GO, 공개 Spectrum Export 비활성, P1/P2 수락 보류, R-51 미충족.** [설계 §0.31](PREVIEW-INTEGRATION-DESIGN.md#031-release-빌드-임시-rss-한도-r1r2-task-197-2026-12-01-r1-통과--r2-entitlement-실패) · [인계](HANDOFF.md)

**2026-12-01 · guarded Release 빌드 R1(SP-EXPORT-E4D 196, 제품 동작 변경 없음).** 경로만 바꾼 gate 사본과 임시 번들 ID로 Release 빌드를 1회 시도했다. 컴파일 설정은 Release 그대로(`-O`, whole-module, DEBUG·`OTF_IMAGE_IMPORT` 조건 없음)였고, Engine은 끝까지 컴파일됐지만(최대 1261.3 MiB) 앱 모듈 whole-module 컴파일이 1289.5 MiB로 컴파일러 RSS 조기 중지 1280 MiB를 넘어 **guard가 빌드를 멈췄다**. 실행 파일은 없고 정적 검사(R2)는 하지 않았으며 앱은 실행하지 않았다. Release 격리·제품 동작은 **NOT_VERIFIED**, P1 기술 수락 차단 요소로 남는다. 다음 단계는 소유자 결정(Release 전용 한도 등)이 필요하다. **E4-d NO-GO, 공개 Spectrum Export 비활성, P1/P2 수락 보류, R-51 미충족.** [설계 §0.30](PREVIEW-INTEGRATION-DESIGN.md#030-guarded-release-빌드-r1-task-196-2026-12-01-guard-중지) · [인계](HANDOFF.md)

**2026-12-01 · P1 수락 준비와 Release 검증 설계(SP-EXPORT-E4D 195, 설계·문서만, 제품 동작 변경 없음).** 소유자가 task 191–194를 수락하고 Reader 지속 시간 조사를 종료했다(Reader 시간 범위는 공백, mono09 INCONCLUSIVE 보존). 종료 수명 주기 공백은 수명 주기·메모리 감사로 넘겼다. P1/P2 수락 준비 표를 만들었다: **P1 기술 수락 차단 요소는 플래그 꺼짐 회귀 미실행과 Release 격리·제품 동작 미검증**이다. 소스상 P1·parity·진단은 모두 `#if DEBUG` 안이지만, 이 코드가 들어간 뒤 Release 빌드는 없다. Release 빌드·정적 검사·소유자 실행 절차와 P3 회귀 범위를 제안했다. R-51 초기 충실도 범주 8개(영상 5, 정지 이미지 3)가 승인됐고 범주별 증거 요건을 정리했다(수치 기준 없음). 제안 순서: Release 검증 → 플래그 꺼짐 회귀 → P1 기술 수락 검토 → P3. **E4-d NO-GO, 공개 Spectrum Export 비활성, P1 수락 보류, R-51 미충족.** [설계 §0.29](PREVIEW-INTEGRATION-DESIGN.md#029-p1-수락-준비release-검증-설계p3-회귀원본-충실도-로드맵-task-195-2026-12-01-설계) · [인계](HANDOFF.md)

**2026-12-01 · Reader 타이밍 진단과 원본 충실도 관문(SP-EXPORT-E4D 191–194, 제품 동작 변경 없음).** Core Media 타이밍 API 5종을 검토하고 DEBUG 하네스에 기록했다(191). guarded 빌드 통과(192, 새 경고 0), SD709 회귀 **MATCH**(193), mono09는 **INCONCLUSIVE 유지**(194): 직접 픽셀 8/8 MATCH, Preview 출력 순서 CONSISTENT, 그러나 Reader 합성 출력 표본 86개 모두 다섯 소스의 지속 시간이 무효라 Reader 시간 범위를 확립할 수 없다. task 189 `outstanding=1`은 종료 수명 주기 INCOMPLETE_EVIDENCE로 남는다. 소유자 지시로 **원본 충실도(영상·정지 이미지)를 v1.0 필수 출시 관문**으로 기록했다(R-51, D-052). **아직 확립되지 않았다.** 수치 허용 오차·지원 포맷·색 공간 보장은 정하지 않았다. **E4-d NO-GO, 공개 Spectrum Export 비활성, P1 수락 보류.** [설계 §0.28](PREVIEW-INTEGRATION-DESIGN.md#028-reader-타이밍-진단과-원본-충실도-관문-task-191194-2026-12-01-194-inconclusive) · [인계](HANDOFF.md)

**2026-11-30 · 활성 P1 종료 확인과 Preview/Reader parity 설계(SP-EXPORT-E4D 172–173, 제품 동작 변경 없음).** 재생 중 Command-Q 정상 종료에서 활성 P1 항목이 분리됐고 그 시점 요청 2,512건 반환·미완료·이상 징후 0이다. 분리 뒤 활동과 합성기 해제는 증거 불충분, CIContext 해제는 메모리 감사로 미룬다. 앱 Preview/Reader 바이트 parity 설계를 기록했고, task 174에서 소유자 승인(보정 포함) 뒤 DEBUG 하네스를 구현했고, task 175에서 저장공간 정리 뒤 guarded DEBUG 빌드가 성공했고, task 176 SD709 자동 실행에서 **MATCH**(소유자 수락, 원래 범위; task 180 SD709 회귀 MATCH(기본 프로필, CbCr 대조 포함, [설계 §0.22](PREVIEW-INTEGRATION-DESIGN.md#022-sd709-회귀와-cbcr-대조-task-180-2026-12-01-확인--match)); task 187–190: 하네스 구현·빌드 통과·SD709 MATCH·mono09 **INCONCLUSIVE**(픽셀 8/8 MATCH, Preview 출력 순서 CONSISTENT, Reader 표본 지속 시간 무효로 Reader 시간 범위 UNRESOLVED, [설계 §0.27](PREVIEW-INTEGRATION-DESIGN.md#027-반복-표본-출력-parity-순서-task-187190-2026-12-01-190-inconclusive)); task 186 반복 표본 계약 검토([설계 §0.26](PREVIEW-INTEGRATION-DESIGN.md#026-반복-표본-parity-계약-검토-task-186-2026-12-01-제안)); task 183–185 조건부 순서: 빌드 통과, SD709 회귀 MATCH, mono09 **INCONCLUSIVE**(반복 프레임 1002가 PLAY·Reader에 없음, [설계 §0.25](PREVIEW-INTEGRATION-DESIGN.md#025-조건부-검증-순서-task-183185-2026-12-01-185-inconclusive)); task 182에서 하네스 오디오 레인을 조건부로 고쳤다([설계 §0.24](PREVIEW-INTEGRATION-DESIGN.md#024-하네스-오디오-레인-수정-task-182-2026-12-01-구현-미컴파일미실행)); task 181 mono09 실행은 표본 대응 CONFIRMED 뒤 하네스 장면 결함으로 **NOT_RUN**([설계 §0.23](PREVIEW-INTEGRATION-DESIGN.md#023-mono09-실행-task-181-2026-12-01-not_run--하네스-장면-결함)); 09-monochrome 프로필은 task 178에서 구현, task 179 guarded 빌드 성공(새 경고 0, [설계 §0.21](PREVIEW-INTEGRATION-DESIGN.md#021-프로필-하네스-debug-빌드-task-179-2026-12-01-확인--컴파일만)) [구현 §0.20](PREVIEW-INTEGRATION-DESIGN.md#020-parity-하네스-프로필-구현-task-178-2026-12-01-구현-미컴파일미실행); 설계는 task 177 [§0.19](PREVIEW-INTEGRATION-DESIGN.md#019-실제-미디어-09-monochrome-parity-프로필-설계-task-177-2026-11-30-제안); 멈춘 탐색·PLAY × 프레임 5·15 바이트 동일, [설계 §0.17](PREVIEW-INTEGRATION-DESIGN.md#017-sd709-앱-previewreader-바이트-parity-task-176-2026-11-30-확인--match))가 나왔다(빌드 기록 [설계 §0.16](PREVIEW-INTEGRATION-DESIGN.md#016-저장공간-정리와-parity-하네스-debug-빌드-task-175-2026-11-30-확인--컴파일만)). (구현 기록 [설계 §0.15](PREVIEW-INTEGRATION-DESIGN.md#015-previewreader-parity-하네스-구현-task-174-2026-11-30-구현-미컴파일미실행)). **E4-d NO-GO, 공개 Spectrum Export 비활성, P1 수락 보류.** [설계 §0.13–§0.14](PREVIEW-INTEGRATION-DESIGN.md#013-활성-p1-종료-확인-task-172-2026-11-30-확인--부분) · [인계](HANDOFF.md)

**2026-11-30 · P2 계측 앱 실행 확인(SP-EXPORT-E4D 171, 제품 동작 변경 없음).** 계측을 켠 실행 2회(P1 꺼짐/켜짐, 표본 수집 없음)에서 소유자 수동 확인이 모두 정상이었다. 설치 경로를 직접 기록했다(P1 38건, SD601·혼합 fallback 8건). 합성기 38개의 요청 11,673건이 모두 반환됐고 이상 징후는 0이다. 드문 취소 시나리오와 활성 P1 상태 종료는 발생하지 않았고(NOT_EXERCISED), CIContext 해제는 증거 불충분으로 메모리 감사로 미룬다. 장부 시험은 보조 증거다. 표본 수집 없이 오디오 끊김은 재현되지 않았다(인과 미확인). 재생 헤드 자동 스크롤 제안은 유지한다. **E4-d NO-GO, 공개 Spectrum Export 비활성, P1 수락 보류.** [설계 §0.12](PREVIEW-INTEGRATION-DESIGN.md#012-p2-계측-앱-실행-확인-task-171-2026-11-30-확인--부분) · [인계](HANDOFF.md)

**2026-11-30 · P2 진단 계측 Engine 검증(SP-EXPORT-E4D 168–169, 제품 동작 변경 없음).** task 168 guarded Engine 실행은 54/55였다(동시 스냅숏 시험의 설계 결함). task 169에서 그 시험을 보정하고 DEBUG 초기화 seam, 진단 ON 시험 7개, 취소 반환 대상 분류, 합성기 없는 항목 분리 기록을 더해 **62/62 통과, 건너뜀 0**이다. 가짜 요청 기반 장부 수준 증거이며, 완료 호출 진입과 반환을 구분한다. 앱 쪽 로그, 실제 AVFoundation 수명 주기, CIContext 해제는 미검증이다. 오디오 끊김(미확인)과 재생 헤드 자동 스크롤 제안은 아래 기록 그대로다. task 170 guarded DEBUG 앱 빌드는 BUILD SUCCEEDED(새 경고 없음)로 계측이 앱 구성에서 컴파일됐다. 실행 검증은 아니다([설계 §0.11](PREVIEW-INTEGRATION-DESIGN.md#011-p2-계측-포함-debug-앱-빌드-task-170-2026-11-30-확인--컴파일만)). **S2B legacy C7 FAIL, E4-d NO-GO, 공개 Spectrum Export 비활성, P1 수락·P2 runtime 검증 열림.** [설계 §0.10](PREVIEW-INTEGRATION-DESIGN.md#010-진단-계측-engine-검증-task-168169-2026-11-30-확인--장부-수준) · [인계](HANDOFF.md)

**2026-11-30 · P1 DEBUG 앱 빌드·실행 확인과 P2 진단 계측(SP-EXPORT-E4D 165–167, 제품 동작 변경 없음).** guarded DEBUG 앱 빌드가 성공했다(task 165). 소유자가 조작한 실행 2회(P1 꺼짐/켜짐)가 모두 정상이었다(task 166). P1 합성기 활동은 SD709와 소유자 실제 영상에서 stack 표본으로 간접 관측했다. 설치 경로와 fallback 사유는 관측할 수 없었고, Preview/Reader 바이트 일치는 검증하지 않았다. 표본 수집 직후의 짧은 오디오 끊김은 간섭이 의심되지만 미확인이다. task 167에서 DEBUG 전용 경로 로그와 P2 생명주기 계측(`-OTFPreviewDiagnostics`)을 구현했다(컴파일·실행 전). 재생 헤드 자동 스크롤은 앞으로의 UI 제안이다. **S2B legacy C7 FAIL, E4-d NO-GO, 공개 Spectrum Export 비활성.** [설계 §0.8–§0.9](PREVIEW-INTEGRATION-DESIGN.md) · [인계](HANDOFF.md)

**2026-11-30 · P1 취소 장부 구현과 Engine 52/52(SP-EXPORT-E4D 164–165, 제품 동작 변경 없음).** 요청 수락·취소를 하나의 lock 아래 장부로 묶어, 취소 전에 수락된 요청이 취소 반환 전에 완료되게 했다. guarded Engine 실행에서 52/52가 통과했다(건너뜀 0). 이것은 가짜 요청을 쓴 장부 수준 증거다. 실제 AVFoundation 취소 안전은 P2 runtime 검증으로 남는다. task 165에서 guarded DEBUG 앱 빌드 1회를 한다(앱 실행 없음). 아래 159–163 문단의 "아직 구현하지 않았다"는 이 문단으로 대체한다. **S2B legacy C7 FAIL, E4-d NO-GO, 공개 Spectrum Export 비활성.** [설계 §0.7](PREVIEW-INTEGRATION-DESIGN.md) · [인계](HANDOFF.md)

**2026-11-30 · P1 Engine 검증 42/42와 취소 안전 검토(SP-EXPORT-E4D 159–163, 제품 동작 변경 없음).** guarded Engine 시험 실행을 작업마다 1회씩 했다. task 162에서 42/42가 통과했다(건너뜀 0, 통제된 SD709 fixture의 Engine 범위). P1 출력은 직접 Normalizer 출력, DEBUG S1 출력과 가시 바이트가 같다. 시험의 기준 Reader 디코딩은 `alwaysCopiesSampleData = false`일 때만 독립 YUV와 일치했다(원인 미확인, 제품 정책 아님). task 163 취소 안전 검토의 권고는 좁은 보정 구현이며, 아직 구현하지 않았다. 앱 빌드·실행과 P1 수락은 하지 않았다. **S2B legacy C7 FAIL, E4-d NO-GO, 공개 Spectrum Export 비활성.** [설계 §0.5–§0.6](PREVIEW-INTEGRATION-DESIGN.md) · [인계](HANDOFF.md)

**2026-11-30 · 제품 Preview P1 통합 승인(SP-EXPORT-E4D 158, 제품 동작 변경 없음).** 소유자가 통합 경계 B2와 P1 범위를 승인했다(D-051). P1은 base 영상만 다루고, DEBUG 실행 인수로만 켜지며, 기본은 기존 Preview다. 적격하지 않은 미디어는 계획 단계에서 기존 경로를 쓴다. 생명주기와 generation 안전성은 필수 구현 요건이다. 승인된 것은 소스 작성뿐이며, 컴파일·빌드·실행은 별도 승인이 필요하다. P1 구현은 커밋하지 않는다. overlay 색 변환식(O-2), overlay 이중 구조(O-5), Export 어댑터(O-7)는 미룬다. **S2B legacy C7 FAIL, E4-d NO-GO, 공개 Spectrum Export 비활성.** [설계](PREVIEW-INTEGRATION-DESIGN.md) · [인계](HANDOFF.md)

**2026-11-30 · 공유 재생 v3.2 DEBUG 런타임 1회와 REVIEW 수용(SP-EXPORT-E4D 155–157, 제품 동작 변경 없음).** task 154 계측을 guarded 빌드 1회(179.74초, 컴파일러 RSS 표본 최대 1236.1 MiB)와 실행 1회(43.26초)로 검증했다. 동결 V3.2 판정은 **`V3_REVIEW_REQUIRED`**다: 13/14 NO_FAULT_OBSERVED, encodedDomain/S01에서 종료 뒤 render callback 1회 REVIEW, FAULT 0. 소유자가 task 156 권고 A를 승인했다(D-050). 불확실성을 유지한 채 제품 Preview 통합 *설계*로 진행하며, 이것은 PASS나 구현 승인이 아니다. `renderTraceComplete` 정의 문제는 DEBUG 기술 부채로 미룬다. v3.2 검증기·문서와 DEBUG 계측은 별도 로컬 커밋 2개다(push 안 함). 바로 아래 task 154 문단의 "계측은 컴파일·실행·커밋 전"은 이 문단으로 대체한다. **S2B legacy C7 FAIL, E4-d NO-GO, 공개 Spectrum Export 비활성.** [기록](DECISIONS.md#2026-11-30-task-155156-결과와-review-수용소유자-승인-sp-export-e4d-v32-checkpoint-and-production-preview-design-157) · [인계](HANDOFF.md)

**2026-11-30 · 저장공간 회수와 공유 재생 계약 v3.2 런타임 전 보강(SP-EXPORT-E4D 154, 제품 동작 변경 없음).** 승인 목록 116개를 정리해 관리 예산을 22.20 → 12.10 GiB로 줄였다. S05 대체 판정의 계약 불일치를 고쳤다(D-049). 종료 뒤 관측과 시나리오 체크포인트를 추가했고, 시험 209개와 mutation 28/28를 통과했다. 계측은 컴파일·실행·커밋 전이다. **S2B legacy C7 FAIL, E4-d NO-GO, 공개 Spectrum Export 비활성.** [계약 §13](diagnostics/SHARED-PLAYBACK-V3.md) · [인계](HANDOFF.md)

**2026-11-30 · 공유 재생 계약 v3.1 정교화와 런타임 준비(SP-EXPORT-E4D 152, 제품 동작 변경 없음).** 소유자가 시작 프레임 이월 조건, `END_BOUNDARY_UNRESOLVED`, host 시각 역행 INCOMPLETE를 승인했다(D-048). 오프라인 검증기 v3.1은 시험 163/163, mutation 16/16을 통과했다. task 146·149 재연은 V3_INCONCLUSIVE로 그대로다. task 149 계측과 task 151·152 오프라인 결과는 각각 로컬 커밋했고 push하지 않았다. 새 DEBUG 런타임 계측은 컴파일·실행·커밋 전이다. **S2B legacy C7 FAIL, E4-d NO-GO, 공개 Spectrum Export 비활성.** [계약 §12](diagnostics/SHARED-PLAYBACK-V3.md) · [인계](HANDOFF.md)

**2026-11-30 · 공유 재생 검증 계약 v3와 오프라인 검증기(SP-EXPORT-E4D 149–151, 제품 동작 변경 없음).** 149 DEBUG 이벤트 추적으로 frame 0 중복의 특성을 밝혔다(DIAG149, 원인은 관측 불가). 150에서 계약을 설계했다. 소유자가 v3(D-044, STALE 허용 오차 0), D2 조건부(D-045), D3 encodedDomain 방향(D-046), D6 잠정 정책(D-047, 최종은 열림)을 승인했다. 151에서 오프라인 검증기를 구현했다(합성 시험 104/104, mutation 9/9). task 146·149 재연은 모두 V3_INCONCLUSIVE다(end-of-item과 재생 Preview/Reader 표본이 없음). 런타임 검증은 별도 승인이 필요하다. **S2B legacy C7 FAIL, E4-d NO-GO, 공개 Spectrum Export 비활성.** [계약](diagnostics/SHARED-PLAYBACK-V3.md) · [인계](HANDOFF.md)

**2026-11-29~30 · E4-d 공유 프레임 합성기 DEBUG 증명(SP-EXPORT-E4D 141–147, 제품 동작 변경 없음).** 3영역 검증기를 오프라인 프로토타입으로 만들었고(141), D2/D3/D6 결정 패키지를 준비했다(142, 결정은 열림). 현재 Preview의 최종 합성은 오프스크린 관측이 불가했다(143). 공유 합성기 설계를 검토했고(144), DEBUG Shared Frame Core가 Preview와 Reader 경로에서 같은 프레임을 바이트 단위로 만들었다(145, 프레임 1개 PASS). 창 없는 재생에서 고유 프레임 90개를 정확히 관측했지만 시작 frame 0이 두 번 전달되어 사전 규칙상 FAIL이다(146, 판정 유지, seek 대상 렌더 횟수 보고를 정정). 중복의 원인은 INCONCLUSIVE이고 v2 계약 재연 결과도 V2_INCONCLUSIVE다(147). **S2B legacy C7 FAIL, E4-d NO-GO, 공개 Spectrum Export 비활성.** [인계](HANDOFF.md)

**2026-11-27~29 · E4-d 색 정규화·기하 DEBUG 진단(SP-EXPORT-E4D 113–140, 대부분 커밋 안 함, 제품 동작 변경 없음).** S1 `SourceColorNormalizer`(126, 커밋 `795ebaf`)를 DEBUG 전용 S2A 경로로 실제 Export에 이었고(129, 단일 소스 기술 연결), S2B 혼합 소스는 130에서 Export FAIL이었다(원본 전환 때 색 첨부 전파, 131–133에서 원인을 분리했다). 134에서 `canConformColorOfSourceFrames`와 출처 검사로 Export는 완료됐지만 **legacy C7(기하) FAIL**(frame 20·21)이다. 136·139에서 인코딩 전 compositor 출력을 캡처했고, 차이는 인코딩 뒤에만 나타났다. 측정한 짝 경계에서 공간 이동은 관찰되지 않았다. 독립 기준과의 비교에서 남은 불일치는 D 왼쪽 경계 x=59 화소(경계 모델 불완전 가설)와 Cp13 색차 잔차(원인 미확정)다. 기하·색·인코딩 출력의 책임 분리안(`s2b-geometry-v1` 초안)은 제안이며 활성화하지 않았다. 정정: 129의 원본 시각 해석(QTMovieTime), 130의 거짓 완료 문구, 131의 자기 포함 manifest. **S2B FAIL, E4-d NO-GO, 공개 Spectrum Export 비활성.** 열림: D2·D3·D6, O-C7 결정, 인코딩 출력 충실도 한도. 관리 저장공간 조기 중지 39.25 GiB / hard 40 GiB. [인계](HANDOFF.md)

**2026-11-23 · DEBUG 전용 Spectrum MP4 내보내기 연결과 단계 시간 계측(SP-EXPORT-E4-a·b·c, 엔진 전용, Debug 자동 검증 통과, 소유자 육안 확인 대기, Release 검증 없음).** Spectrum 프레임 공급기를 DEBUG 전용 내부 진입점으로 제품 쓰기 경로에 이어 실제 H.264 MP4를 만들고 디코딩해 확인했다(E4-a, 고친 시험 13/13). 그 경로에 DEBUG 전용 단계 시간 집계를 넣어 엔진 시험 72/72와 앱 자체 검사 7묶음을 통과했다(E4-b, 공개 Spectrum 검사는 첫 실행 INCOMPLETE 뒤 승인된 재실행에서 통과, 시작 단계 무응답의 원인은 미해결). 최적화를 켠 DEBUG 엔진으로 한 번 잰 2초 fixture의 내보내기는 0.63~1.75초였고(E4-c, Release 성능이 아니다) 발자국 최적화는 보류했다. E4 단계 전체가 끝난 것은 아니며 공개 Spectrum Export는 계속 막혀 있다. Preview와의 직접 비교, 긴 내보내기, 실제 미디어, 실제 Release 성능, 누수는 검증되지 않았다. 128 MiB는 시험용 값이다. [결정 기록](DECISIONS.md#2026-11-23-debug-전용-spectrum-mp4-내보내기-연결과-단계-시간-계측sp-export-e4-abc) · [인계](HANDOFF.md)

**2026-11-23 · Spectrum 발자국 메모리 예산과 자격 분류(SP-EXPORT-E3, 엔진 전용, Debug 자동 검증 통과, Release 검증 없음).** Spectrum 프레임 공급기가 층을 하나씩 처리하며 그림·발자국의 동시 메모리를 할당 전에 예산과 견주고, 넘으면 층을 빼지 않고 멈춘다. 내보내지 못하는 이유의 분류와 한국어 안내 글을 엔진 안에 준비했다(앱에 이어지지 않음). 내부 발자국 예산과 자격 판정 장치가 시험한 한도 안에서 검증됐고 공개 Spectrum Export는 계속 막혀 있다. 128 MiB는 시험용 값이며 제품 한도가 아니다. 긴 내보내기의 메모리 안정성과 누수는 검증되지 않았다. [결정 기록](DECISIONS.md#2026-11-23-spectrum-발자국-메모리-예산과-자격-분류sp-export-e3-엔진-전용) · [인계](HANDOFF.md)

**2026-11-23 · 일반 타임라인 Spectrum 내보내기 프레임 공급기(SP-EXPORT-E2, 엔진 전용, Debug 자동 검증 통과, Release 검증 없음).** 임의 길이의 타임라인에서 보이는 Spectrum마다 프리뷰와 같은 분석·그리기 함수로 프레임을 내는 엔진 내부 공급기를 더했고, 쓰기 펌프가 프레임당 여러 발자국을 자막 아래에 차례로 합성하게 했다. 공급기는 구현됐고 시험한 한도 안에서 실행 검증됐으며, 자막 내보내기 펌프는 인코딩된 MP4로 회귀 검증됐다. 공개 Spectrum Export는 계속 막혀 있다. Spectrum이 든 MP4 출력, 인코딩 뒤 Preview/Export 일치, 긴 내보내기의 메모리는 검증되지 않았다. [결정 기록](DECISIONS.md#2026-11-23-일반-타임라인-spectrum-내보내기-프레임-공급기sp-export-e2-엔진-전용) · [인계](HANDOFF.md)

**2026-11-23 · Spectrum·파형 원본 시각 원점 정렬(SP-EXPORT-E1, Debug 자동 검증 통과, 소유자 수동 4/4 PASS, Release 검증 없음).** Spectrum 분석과 파형이 재생과 같은 기준 트랙 시작에서 원본 표본을 세도록 엔진을 맞췄다(프로젝트 형식 변경 없음). 생성 파일에서는 기준 트랙 시작이 0이 아닌 경우를 재현하지 못했으므로 방어적 정렬이며, 구현됐고 시험한 범위 안에서 수락됐다. 실제로 0이 아닌 트랙 시작을 보고하는 미디어의 호환은 계속 OPEN이다. 공개 Spectrum Export는 계속 비활성이다. [결정 기록](DECISIONS.md#2026-11-23-spectrum파형-원본-시각-원점-정렬sp-export-e1-소유자-수동-44-pass) · [인계](HANDOFF.md)

**2026-11-23 · 공개 Spectrum UX 체크포인트(Debug 자동 검증 통과, 소유자 수동 9/9 PASS, Release 검증 없음).** 소유자 승인에 따라 Spectrum 만들기를 Debug·Release 공통으로 열었다(오디오 클립 문맥 메뉴와 클립 조정 패널 단추, 같은 저장소 명령). 저장이 프로젝트를 형식 8 또는 11로 처음 올리면 쓰기 앞에서 확인하고("취소"는 아무것도 쓰지 않음), Spectrum 항목이 있는 프로젝트의 내보내기는 대상 파일을 고르기 전에 이유를 알린다. 프로젝트와 함께 연 미디어는 열린 프로젝트에 들어가고 열리지 않으면 알림과 함께 버린다. 알림·시트·패널 중에는 대기 작업을 시작하지 않고 닫으면 이어서 실행한다. 프로젝트 형식·엔진 렌더링은 바꾸지 않았다. **Claude Code 자동 검증:** 마지막 외부 Debug `SpPublicSelfTest-Validate-20261123-01`에서 일반 자체 검사 62/62, Spectrum overlay 65/65·playback 203/203·lifecycle 25/25, 이미지 적격성 34/34·3/3, `OpenImportSelfTest` 검사 18개가 PASS다. `ProjectSelfTest` 36/36, `ImageRelinkSelfTest` 79/79, 공개 Spectrum 검사 28개, 이미지 프로젝트 내보내기 사전 차단 검사 4개는 직전 빌드 `SpPublicOpenImport-Validate-20261123-01`의 PASS이며 마지막 빌드에서 다시 실행하지 않았다. **소유자 수동 확인(소유자 보고):** 두 입구로 만들기, 속성·타임라인 편집, 저장 형식 안내, 저장과 다시 열기, 내보내기 사전 차단, 재생과 Preview, Finder로 프로젝트와 미디어 함께 열기의 아홉 범주 **9/9 PASS**. **OPEN:** 공개 Spectrum Export(미구현)와 Preview/Export 일치, 기준 트랙 시작 오프셋, 실제 Release 구성 빌드, `SpectrumLaneSelfTest`(컴파일 자원 문제)·`SpectrumNumericScrubSelfTest` 미실행, 남은 원시 오류 표기. Softness는 v1.1 유보다. [체크포인트 기록](DECISIONS.md#2026-11-23-공개-spectrum-ux-체크포인트소유자-수동-99-pass) · [구현 결정](DECISIONS.md#2026-11-23-공개-spectrum-만들기저장-형식-안내내보내기-사전-차단) · [검증과 회귀 수정](DECISIONS.md#2026-11-23-공개-spectrum-실행-검증과-회귀-수정) · [함께 연 미디어](DECISIONS.md#2026-11-23-finder로-프로젝트와-미디어를-함께-열기소유자-승인) · [대기열](DECISIONS.md#2026-11-23-알림-중-작업-대기열소유자-승인)

**2026-11-23 · 레인 세로 맞춤과 확대 체크포인트.** 새 프로젝트의 여섯 레인 처음 맞춤(Auto Fit)과 왼쪽 레인 머리 패널의 선택에 따른 세로 확대(선택 없음 = 모든 레인, 레인 = 그 레인, 클립 = 그 클립의 레인), ⌥⌘= / ⌥⌘− 단축키, 모두 맞춤을 구현했다. 현재 구현값은 타임라인 자동 높이 한도 55%, 레인 배율 0.7~3.0, 단계 1.25이며 이후 바꿀 수 있다. 레인 높이는 화면 상태라 저장하지 않고 실행 취소에 들어가지 않으며, 엔진·프로젝트 형식은 바꾸지 않았다. **Claude Code 자동 검증:** 외부 Debug `LaneZoom-Validate-20261123-01`에서 323/323 PASS(LaneZoomSelfTest 26, 이전 회귀 278, LayoutSelfTest 19). **소유자 수동 PASS 7/7:** 처음 맞춤, 왼쪽 조작, 전체 확대, 레인 확대, 단축키, 창 크기·나눔선, 확대 뒤 편집. **미해결:** 높이 저장 없음, macOS 손쉬운 사용 확대/축소 단축키와의 겹침 가능성, 작은 조작 크기, 창 크기 경계의 급한 배치 변화, 여러 화면 크기 미확인, 범위 밖 회귀 묶음 미실행, 컴파일러 RSS 여유 부족. **다음 우선순위(미구현):** 자막 클립 글자 표시, 공개 Spectrum 생성·Export와 Preview/Export 일치, 기준 트랙 시작 오프셋 정렬. [체크포인트 기록](DECISIONS.md#2026-11-23-레인-세로-맞춤과-확대-체크포인트)

**2026-11-22 · 타임라인 구조 체크포인트.** 새 프로젝트의 기본 여섯 레인(V3·V2·V1·A1·A2·A3), 세로 스크롤 때 레인 머리 잘라내기, 고정 시간 눈금자를 구현했다. 프로젝트 형식·시간 기준은 바꾸지 않았고 기존 파일은 저장된 레인 배치 그대로 연다. **Claude Code 자동 검증:** 외부 Debug `StickyRuler-Final-Validate-20261122-01`에서 아홉 묶음 278/278 PASS(실제 가로 스크롤 범위 944 pt, 스크롤 372 pt에서 눈금자·클립 좌표 오차 0, 스크롤 200 pt에서 화소 차이 0/40,320). 앞선 276/278과 MultiLane 23/25는 시험 쪽 가정에서 나온 실패였고 제품 결함으로 판정하지 않았다. **소유자 수동 PASS:** 레인 머리 겹침 없음, 세로 스크롤 중 눈금자 고정, 눈금자·클립 가로 정렬, 탐색·Shift 스냅, 재생 중 화면 안정성. **미구현·미해결:** 처음 여섯 레인 Auto Fit, 레인별 세로 확대, 기존 저장 프로젝트의 예비 레인 자동 추가 없음, 범위 밖 이전 Debug 회귀 묶음 미실행, 컴파일러 RSS 여유 부족. **다음 단계(소유자 승인 방향, 당시 미구현):** 타임라인 세로 맞춤과 왼쪽 레인 머리 패널의 세로 확대. 이 두 항목(Auto Fit, 세로 확대)은 2026-11-23에 구현됐다(위 문단). [체크포인트 기록](DECISIONS.md#2026-11-22-타임라인-구조-체크포인트)

**2026-11-22 · FX-02C 이미지 기반 재생과 수동 Pause 체크포인트.** `15f2b694eabf0de30b4e238ecf792f42e6f8a612`에서 정지 중 이미지 접근 갱신, 접근이 유효할 때만 허용하는 이미지 프로젝트의 시작·종료 유지, Pause 프레임이 정확히 같을 때만 허용하는 수동 Pause 유지를 구현했다(Pause 위치 계산은 변경 없음). **Claude Code 자동 검증:** PNG + WAV 32/32, MP4 Pause 11/11, 합성 79/79, 이미지 접근 계약 35/35, 실제 MP4 15/16 1회 후 재실행 16/16. **소유자 수동 PASS:** 정지 후·0초 재생 시작, 자연 종료, 앱 전환, 일반 Space Pause, 빠른 Pause → Play, Pause → Seek, MP4 Pause, MP4 26.5초 부근. **미해결:** 빠른 Pause → Play 자동 측정 약 78 ms 공백, 간헐적 MP4 프레임 지연(과거 1회 빈 tick 2개, 원인 미상). 시험한 미디어·이 Mac에 한한 수락이다. [체크포인트 기록](DECISIONS.md#2026-11-22-fx-02c-이미지-기반-재생과-수동-pause-안정화-체크포인트)

**2026-11-21 · FX-02C 재생 안정화 체크포인트.** `feature/spectrum-effects`의 `7c4c7bbf8dbb395916015df9aa0afb7f689f6ffe`에서 이미지 없는 영상 기반 프로젝트의 Spectrum 재생 시작 유지, 0초 시작의 음수 item 시각 처리, 샘플 테이블 기반 반복 영상 프레임 진행(단일 1배속 편집 목록), PCM 덩어리 미리 디코딩, 자연 종료 유지를 구현했다. 2026-11-18의 Hue 기능 FX-02C와 다른 작업이다. **Claude Code 자동 검증:** 외부 Debug 빌드에서 합성·단위 79/79 PASS, 소유자 MP4 사본 0–35.5 s 연속 재생 16/16 PASS, 빈 Spectrum tick 0/5023(Spectrum 레이어 모델 기준). **소유자 수동 PASS(같은 빌드):** 0초 시작, 8·16·24·32초 구간, 33.4초·66.8초 반복 프레임, 자연 종료, Pause·Seek. 이 Mac의 한 MP4 종류에 한한 수락이며 모든 미디어 형식·앱 전체 수락이 아니다. 여러·앞쪽 자르기 편집 목록, VFR, 24/25 fps 원본은 미검증이고 색인이 꺼지면 반복 프레임 공백이 남을 수 있다. [수락 기록](DECISIONS.md#2026-11-21-fx-02c-재생-안정화-실제-mp4-수락) 빌드 산출물은 외부 APFS 볼륨에 둔다([정책](DECISIONS.md#2026-11-21-빌드-산출물을-외부-apfs-볼륨으로)).

**새 OPEN(2026-11-21):** Digital Spectrum Hue/색 보간에서 막대 진폭이 매우 작으면 중심 기준선 근처에 작은 외딴 점이 보일 수 있다. 유보한 시각 품질 개선이며 재생 깜박임·Softness와 별개다. [기록](DECISIONS.md#2026-11-21-digital-spectrum-hue-보간의-저진폭-점open)

**2026-11-20 · Softness v1.1 유보.** 소유자 결정으로 Softness 완성 작업(정수 0–100, Digital 안쪽 feather, Analog 바깥 feather 재검토, 성능, Inspector, Preview·Export 일치, 저장 호환 검증)은 **v1.1 목표**로 옮겼다. v1.1은 출시 약속이 아니다. `feature/spectrum-effects`의 `f208e2c`(Softness Preview pilot·요청 시간 계측·Feather 최적화 A·oracle 시험)는 **컴파일·시험하지 않았고** 구현 완료나 성능 검증 완료가 아니다. 정적 소스 검토 기준으로 일반 Preview·Export는 Softness 0 경로이고, Inspector에 Softness가 없으며, 양수 Preview는 DEBUG 빌드와 실행 인수가 모두 필요한 Digital pilot에서만 그린다. Format 11·appearance v3와 저장된 양수 값은 유지한다. [유보 결정](DECISIONS.md#2026-11-20-spectrum-softness-v11-유보)

**v1.0 Spectrum의 남은 작업(2026-11-21 갱신, 2026-11-22 일부 갱신):** 이미지 기반 Spectrum 재생 깜박임(2026-11-22 체크포인트에서 시험한 PNG + WAV의 시작·자연 종료·Pause 소유자 PASS, 빠른 Pause → Play 자동 측정 공백과 간헐적 MP4 프레임 지연은 미해결), 다른 영상 형식의 반복 프레임 처리 검증, Digital Hue 저진폭 점(유보한 시각 품질), Native Inspector 7 FAIL/4 SKIP, 내부 Undo/Redo Seek 지연, 기본 Spectrum Preview 검증, 기본 Spectrum Export 통합(공개 Export 비활성), `f208e2c`의 Release 컴파일·회귀 시험, 남은 편집기 기능, end-to-end 회귀 검증. 빌드·시험 실행은 별도 승인을 받는다.

**2026-11-19 · SPECTRUM-FX-02D-1B.** Softness 0–100을 Spectrum 스타일에 보존한다. 양수는 Format 11 appearance v3로 저장하며 일반 Preview의 양수 적용, Inspector 편집, 소유자 Mac의 시각 강도 수락은 후속 범위다. 실제 음악의 FHD 직렬 진단에서 1024밴드 대각선 Digital 100%의 p95는 두 구간 각각 111.76ms와 112.27ms였다. [저장 계약](DECISIONS.md#2026-11-19-spectrum-softness-모델과-저장-계약)

**2026-11-18 · Spectrum 재생 전환.** 소유자 실기에서 지속 재생의 오디오 반응과 자연 종료 후 끝 위치·최종 정지 Spectrum 복원은 **PASS**, 시작 깜박임과 자연 종료 깜박임은 각각 **FAIL**이었다. 시작 프레임 사전 준비는 합성 검사에서 시작 레이어 공백 중앙값을 44.5ms에서 38.6ms로 줄인 성능 최적화다. 수동 끝점 Seek는 당시 요청 프레임과 화면 결과가 확인되지 않아 별도 미해결이다. [종료 표시 결정과 소유자 확인](DECISIONS.md#2026-11-18-spectrum-자연-재생-종료)

**2026-11-18 · SPECTRUM-FX-02C.** FX 브랜치에서 색조 보간을 정수 입력·직접 scrubbing·Preview·Undo와 연결했다. Spectrum은 Format 11 appearance v2로 저장하며 v1과 Format 10은 Hue 0으로 연다. 서명 Debug 빌드와 집중 자동 검증이 통과했다. 소유자 실기에서는 180° 직접 입력과 주파수축 색 변화, 두 원색 유지, 360° 스크러빙과 Undo/Redo, Format 11 저장·재열기가 **PASS**였다. [색조 보간 결정](DECISIONS.md#2026-11-18-spectrum-fx-02c-정적-색조-보간)

**2026-11-18 · SPECTRUM-FX-02B-CLOSE-02 이력.** Inside/Outside Color와 Format 11 appearance v1 구현을 완료했다. 소유자는 호환성 정정 이전의 서명된 Debug 앱에서 두 색의 독립 편집, Preview 그라데이션, 두 색의 Undo/Redo, 저장 후 두 색과 그라데이션 복원을 확인했다(핵심 6/6 PASS). 후속 COMPAT-01에서 Format 8의 금지된 색상 필드가 UTF-16에서 열리던 문제를 정정했다. 당시 최종 코덱 검사 19개와 별도 엔진 회귀 11개가 통과했다. 정정본의 물리 수락은 미검증이다. [수락 범위와 호환성 검증 이력](DECISIONS.md#2026-11-18-spectrum-fx-02b-close-02-핵심-수락과-호환성-정정)

UX-02는 계획된 v1.1로 유보하며 공개 Spectrum Export는 비활성이다. 아래 FX-01C-CLOSE-01·FX-01B-CLOSE-01·DOC-ALIGN-01 요약은 당시 이력이다.

**2026-11-18 · SPECTRUM-FX-01C-CLOSE-01 구현 완료·소유자 핵심 수락:** `feature/spectrum-effects` @ `6f4de7908fa38457c41469e65105485c575d75c3` 위의 Analysis Window·Audio Offset 구현에 대해 소유자가 실제 Mac에서 확인한 **핵심 직접 관찰 9항목 PASS**를 기록한다. 이전 자동 8개 앱/helper 그룹의 1230 PASS와 엔진 fixture 정정 이력은 별도 증거이며 이번 CLOSE에서 빌드·제품 검사를 재실행하지 않는다. 수락 범위·물리 미시험 경계는 [아래 기록](#spectrum-fx-01c-핵심-수락과-다음-제안), 로컬 커밋 승인은 [결정 기록](DECISIONS.md#2026-11-18-spectrum-fx-01c-close-01-핵심-수락과-로컬-체크포인트)을 따른다. 원격 push·merge와 FX-02 구현 승인은 없으며 아래 FX-01B-CLOSE-01·DOC-ALIGN-01 문단은 당시 이력이다.

**2026-11-18 · SPECTRUM-FX-01B-CLOSE-01 현재 상태:** `feature/spectrum-effects`는 통합 main `90ce4db48ea07e216afe709a5f920628f005eb2a`에서 시작했다. 시작/끝 주파수·밴드 수 세 Inspector 필드는 구현 완료이며, 이전 RECOVERY의 **763 PASS / 0 FAIL / 0 SKIP**와 소유자가 직접 확인한 **핵심 관찰 10항목 PASS**를 구분한다. 이번 CLOSE-01에서는 빌드·제품 검사를 재실행하지 않는다. 최초 memory-pressure 중지와 별도 승인 복구 성공 이력, 수동 미시험 항목은 [아래 수락 범위](#spectrum-fx-01b-핵심-수락과-다음-단계)에 남긴다. 이번 승인은 로컬 체크포인트 범위이며 원격 게시·merge 승인이 아니다. 아래 DOC-ALIGN-01 Git 표와 과거 실행 수치는 당시 이력이다. UX-02는 planned v1.1 deferred WIP·미수락이며 현재 FX 브랜치에 없다([수락·체크포인트 경계](DECISIONS.md#2026-11-18-spectrum-fx-01b-close-01-핵심-수락과-로컬-체크포인트)).

**2026-11-17 · DOC-ALIGN-01 문서 정렬.** 소유자가 확정한 방향은 macOS **Composition-first Music Visual Editor**다. 음악 중심의 이미지·영상·오디오 구성, 자막·오디오 반응형 Spectrum, Preview·최종 영상 내보내기를 우선한다. 현재 완전한 Composition 시스템이나 After Effects 전체 기능이 구현됐다는 뜻은 아니다. 고급 전환은 **유보**한다([방향·문서 권위 amendment](DECISIONS.md#2026-11-17-doc-align-01-현행-방향과-문서-정렬)).

| Git 구분 | 확인한 기준 |
| --- | --- |
| 게시된 feature/subtitles / origin/feature/subtitles / live remote | f2b80444b439ad59a3870da3350a1385d388552a, ahead/behind 0/0 |
| 현재 문서 브랜치 | docs/audit-alignment-20261117, 위 feature 커밋에서 시작. 문서 정렬 변경은 미커밋·미스테이징 |
| local main | 44943eadabdf5a37d5242d614e7279813126dfde, 자동 변경하지 않음 |
| live remote main | fe79fd91997eebb951315a9e398942e6711ec2ae. 소유자가 GitHub 웹에서 이전 feature 기준30e02a54를 병합했다고 확인. 해당 기준과 tree 동일 |

**상태 용어:** 구현 / 자동 검증 보고 / 소유자 수동 수락 / 커밋·게시 / 부분 / 미해결 / 미구현 / 유보는 별도 판정이다. 아래 소유자 수락과 자동 수치는 각 과거 실행의 범위이며 이번 문서 정렬에서 재실행하지 않았다. 공개 Release 지원·장시간·다른 하드웨어·전체 parity로 확대하지 않는다.

| 게시된 체크포인트 | 커밋 | 수락·검증 상태 |
| --- | --- | --- |
| PREVIEW-SEEK-01 | 15c721f596ac0840a1a12d933988bfa7bd86b9dc | 구현·자동 검증 보고·시험한 seek 시나리오 owner 5/5 PASS·게시. 내부 Undo/Redo 지연 조사는 OPEN |
| PREVIEW-IMAGE-01 | b7a571e098c8e71c6f837dd0c8d345851bd1f2f6 | playback intent 구현·자동 검증 보고·owner 6/6 PASS·게시 |
| SPECTRUM-UX-01 | 30e02a54ae67e36959d8baef10f04dd01e3d8eef | 7필드 직접 scrub 구현·자동 검증 보고·owner 6/6 PASS·게시 |
| GIT-HYGIENE-01 | 783ae4ba3a765b0e7f58d68a7af7b95099fd2efd | .DS_Store 무시 규칙만 게시. 로컬 파일을 삭제한 작업이 아님 |
| SPECTRUM-ZERO-01 | f2b80444b439ad59a3870da3350a1385d388552a | 공유 zero 점·실제 내장 overlay 정정·자동 검증 보고·owner 6/6 PASS·게시 |

| 현재 기능 | 구현과 노출·검증 경계 |
| --- | --- |
| 미디어·타임라인 | 영상·오디오 가져오기, 여러 레인·연결·트림·분할·이동·복사/붙여넣기·변형·오디오 gain/mute/fade·Undo/Redo 구현. 2026-11-22: 스냅 켜기/끄기(옮기기·트림·Shift 재생 헤드, 경계 ▼/▲ 표시), 같은 레인 덮어쓰기 붙여넣기, 빈 레인 장식 제거 — 자동 검증과 소유자 수동 PASS([기록](DECISIONS.md#2026-11-22-타임라인-스냅덮어쓰기-붙여넣기화면-정리-체크포인트)). 같은 날 오디오 클립의 실제 PCM 스테레오 파형(위 L·아래 R, 오디오 레인 64 pt, 메모리 전용) — 자동 검증과 소유자 수동 PASS, 기준 트랙 시작 오프셋 등은 OPEN([기록](DECISIONS.md#2026-11-22-타임라인-스테레오-파형-체크포인트)). 같은 날 새 프로젝트의 기본 여섯 레인, 레인 머리 잘라내기, 고정 시간 눈금자 — 자동 검증 278/278과 소유자 수동 PASS([기록](DECISIONS.md#2026-11-22-타임라인-구조-체크포인트)). 2026-11-23: 여섯 레인 처음 맞춤(Auto Fit)과 왼쪽 레인 머리 패널의 선택에 따른 레인 세로 확대(⌥⌘= / ⌥⌘−, 모두 맞춤, 높이는 저장하지 않는 화면 상태) — 자동 검증 323/323과 소유자 수동 7/7 PASS([기록](DECISIONS.md#2026-11-23-레인-세로-맞춤과-확대-체크포인트)). 모든 포맷 지원을 뜻하지 않음 |
| 이미지 | DEBUG && OTF_IMAGE_IMPORT 빌드와 -OTFEnableImageImport 실행 인수 모두 필요. 한정된4096px/ICC·Display P3 입력과 ColorSync→sRGB Preview 표현. 원본·전체 해상도 descriptor는 보존하며 검증/Preview용 일시적 proxy의 긴 변은 최대2048px다. full-resolution 4K Preview/Export·무제한 이미지·공개 Release 지원 아님 |
| 자막 | 글·모양·효과·Preview·자막 포함 일반 Export 구현. 전체 Preview/Export parity 수락과 별개 |
| Spectrum 생성·소스 | 2026-11-23: 생성을 Debug·Release 공통으로 열었다(오디오 클립 문맥 메뉴, 클립 조정 패널 단추 — Debug 자동 검증 PASS, 소유자 수동 PASS, **Release 검증 없음**, [결정](DECISIONS.md#2026-11-23-공개-spectrum-만들기저장-형식-안내내보내기-사전-차단) · [체크포인트](DECISIONS.md#2026-11-23-공개-spectrum-ux-체크포인트소유자-수동-99-pass)). 그 전에는 Debug 전용이었다. 기존 항목의 소스 선택·계보·이동·트림·편집은 별도 경로. sourceKey·시간/소스 매핑과 겹침/누락 판정 유지 |
| Spectrum 숫자 | 기존7개와 FX-01B 주파수/밴드3개·FX-01C 창/오프셋2개·FX-02C 색조 보간 필드의 정수 UI·숫자 자체 mouse scrub·live Preview·한 gesture Undo·취소 구현. FX-01B 이전 자동763 PASS·소유자 핵심10관찰, FX-01C 이전 자동1230 PASS·소유자 핵심9관찰을 구분. Escape·deactivation 등 물리 미시험 경계는 아래 기록을 따름. untouched legacy milli를 몰래 정수화하지 않음. 기존 slider·ColorPicker 유지 |
| Digital / Analog | Digital 양수 막대와 Analog 유지. 유효하게 완료된 정확한0높이 Digital은 기존 중심·밴드 수·두께·색·알파의 독립 점. missing/pending/stale·비활성 구간을 가짜 무음으로 바꾸지 않음 |
| Seek·이미지 playback | temporary timing nil에서 eligible Spectrum 작업 보존, exact PTS/token/source/generation/revision/epoch 검증 유지. 이미지 재구성 중 Play는 session/generation/item/readiness/seek 확인 뒤1회 소비, Pause·무효화로 취소 |
| 저장·열기 | 실제 Spectrum 항목은 Format 11에서 Softness가 0이면 appearance v2, 양수면 v3로 저장한다. v1·v2와 지원되는 레거시 단색은 Softness 0으로 읽는다. Softness가 v1.1로 유보돼도 v3 읽기·쓰기와 저장된 양수 값을 유지한다(앱 경로 보존은 정적 검토, 실행 미검증). Spectrum이 없는 파일은 콘텐츠에 맞는 형식을 사용한다. 2026-11-23: 형식 8·11로 처음 올리는 저장 앞의 확인을 더했다(형식 선택 규칙은 그대로 — Debug 자동 검증 PASS, 소유자 수동 PASS, [결정](DECISIONS.md#2026-11-23-공개-spectrum-만들기저장-형식-안내내보내기-사전-차단)). 프로젝트와 함께 연 미디어는 열린 프로젝트에 들어가고 열리지 않으면 알림과 함께 버린다([결정](DECISIONS.md#2026-11-23-finder로-프로젝트와-미디어를-함께-열기소유자-승인)). [앱·이미지·raw 경로별 형식](PRODUCT.md#현행-프로젝트-형식과-기능-경계) |
| Export | 일반 자막 포함 FHD30 SDR H.264/AAC 경로와 gated 내부 이미지·Spectrum 검증을 구분. **공개 Spectrum Export 비활성**. 2026-11-23: Spectrum 항목이 있으면 대상 파일을 고르기 전에 알림으로 막는다(엔진 거부는 그대로 — 영상·이미지 프로젝트 Debug 자동 검증 PASS, 소유자 수동 PASS(시험한 프로젝트), [결정](DECISIONS.md#2026-11-23-공개-spectrum-만들기저장-형식-안내내보내기-사전-차단)). 내부 shared renderer 증거로 전체 parity를 선언하지 않음 |

01C의 기존 실제 실행 보고: engine85·실제 내장 overlay61·zero Preview23·playback146·image intent130·scrub138·Draft/Store223 각각 PASS/0 FAIL/0 SKIP, Seek18/18 캡처·raster66/66 일치. Native Inspector는138 PASS/7 FAIL/4 SKIP이며 같은 기준선 실패가 남는다. 실제 내장 결과와 이전 진단 복사본·초기 실행기 오류·소유자 수락을 구분한 원본 기록은 아래에 보존한다. Preview/내부 Export의5프레임 비교·31프레임 prepare·120프레임 checkpoint는 한정된 증거다.

**OPEN:** Native Inspector7 FAIL/4 SKIP, 내부 Undo/Redo Seek 설치 지연53.6→116.2ms median 조사(화면FPS 아님), 장시간 성능·다른 하드웨어·full Preview/Export parity 미검증, 공개 Spectrum Export 비활성. A-010 등 기존 독립 문제는 §S.6에서 그대로 추적한다. 과거01C의 .DS_Store 차이와 PARTIAL은 당시 보존 검사 기록이며 현재 체크포인트가 미게시라는 뜻이 아니다.

### SPECTRUM-FX-01B 핵심 수락과 다음 단계

**소유자 물리 Mac 확인 — 아래 10개 관찰만 PASS:**

1. 이미지와 WAV 재연결 성공.
2. 세 분석 control 표시 확인.
3. 시작/끝 주파수 편집 동작.
4. Frequency Bands의 1과 1024 입력 수락.
5. 잘못된 주파수 순서 거부.
6. 반대쪽 주파수를 자동으로 바꾸지 않음.
7. 숫자 자체의 수평 scrubbing 동작.
8. 완료한 scrub을 Undo 한 번으로 복원.
9. Redo로 편집 값을 복원.
10. 저장하고 다시 열어 편집 설정 유지.

소유자는 확인 후 앱을 닫았다. 이 핵심 수락을 **Escape 취소·앱/창 deactivation 취소·모든 focus/keyboard edge case·빠른 반복 scrub·성능/화면 FPS·전체 Preview/Export parity·장시간·다른 하드웨어**의 수동 검증으로 확대하지 않는다. 해당 항목은 이번 FX 소유자 수동 확인에서 미시험이다. 기존 Native Inspector7 FAIL/4 SKIP과 내부 Undo/Redo Seek 지연 조사도 닫지 않는다.

- **이전 자동 증거:** RECOVERY 보고의 numeric native284·실제 SwiftUI Inspector43·FX Preview87·playback146·image intent130·overlay61·cached subtitle10·한정 internal Export2, 합계 **763/763 PASS**다. Seek 오디오/이미지 각9개, 총18개 캡처와 한정 raster66/66 일치는 별도다. 최초 FX-01B의 엔진89·실제 미디어 엔진42 PASS는 RECOVERY에서도 이전 실행 이력으로 구분했으며 763에 다시 합산하지 않는다. 위 제품 회귀는 이 CLOSE-01에서 재실행하지 않았다. 이번에는 소스·문서·Git diff 일관성만 확인한다. native 합성 입력·설치 CGImage 관측은 물리 손 입력이나 화면 표시 시각의 증거가 아니다.
- **빌드 이력:** 최초 FX-01B Debug 시도는 memory pressure2로 안전 중지(exit −15)됐고 Swift compiler 오류로 확정하지 않았다. 이후 별도 승인 RECOVERY에서 제품 빌드1회가 성공했고 서명·소스 fingerprint를 확인했다. 기존 guard를 유지했으며 중지 빌드를 자동 재시도하지 않았다.
- **입력 준비와 미해결 UI 경계:** 앞선 이미지 fixture 실행·원본 재연결 문제 이력은 보존하며, 이후 이미지와 WAV의 재연결 성공은 위 소유자 관찰로 확인됐다. 실제로 사용한 재연결 절차나 launcher는 확정하지 않는다. 이미지 기능은 기존 build/runtime gate를 그대로 요구하며, gate-off에서 이미지 재연결 행이 숨겨지고 File > 미디어 재연결의 이미지 처리가 동작하지 않는 별도 UX 문제는 이번 FX에서 수정하거나 닫지 않았다.
- **호환·범위:** 기존 analysis 필드와 Format 10 persistence를 사용하며 schema·FFT·오디오 시간 의미를 바꾸지 않았다. 공개 Spectrum Export는 비활성이다. 한정된 내부 Export 검사와 핵심 수락으로 full Preview/Export parity를 선언하지 않는다.

DOC-ALIGN-01 당시 **미구현 계획 순서**는 SPECTRUM-UX-02 → SPECTRUM-FX-01 → SPECTRUM-FX-02 → SPECTRUM-SHADOW-01이었다. 후속 소유자 지시로 UX-02는 **planned v1.1 deferred WIP·미수락**으로 분리했고 FX-01B 세 분석 필드의 구현과 핵심 수락을 먼저 마쳤다. **CLOSE-01 당시 다음 계획은 FX-01C의 Analysis Window(`windowMs`)·Audio Offset(`offsetMs`) UI였으며, 후속 명시적 FX-01C 작업 승인으로 현재 구현·한정 자동 검증과 핵심 수락을 확인했다.** centered window·offset 부호·오디오 경계·trim/move 의미를 유지하고 Adobe Audio Duration 동등성은 미검증이다. CLOSE-01 자체가 FX-01C 구현을 승인했던 것으로 소급 해석하지 않는다. 다른 FX·Shadow와 UX-02의 별도 가이드/핸들 작업도 자동으로 승인하지 않는다. 빌드·시험 전에는 [승인 절차와 자원 안전](../app/README.md#현재-실행-승인과-자원-안전)을 먼저 확인한다.

### SPECTRUM-FX-01C 핵심 수락과 다음 제안

소유자는 실제 Mac에서 아래 **9개 핵심 관찰을 PASS**로 보고했고, 이 확인 중 추가 문제는 보고하지 않았다. 모든 조건의 수동 회귀를 검증했다는 뜻은 아니다.

1. Analysis Window 정수 입력.
2. Analysis Window 숫자 자체의 수평 scrubbing.
3. Audio Offset +500ms 입력.
4. Audio Offset −500ms 입력.
5. Offset 변경 뒤 Preview가 눈에 보이게 갱신됨.
6. Analysis Window Undo/Redo.
7. Audio Offset Undo/Redo.
8. 저장·다시 열기 뒤 Analysis Window 300ms 유지.
9. 저장·다시 열기 뒤 Audio Offset −500ms 유지.

- **구현 완료 범위:** 오디오 분석의 창 길이(1–1000ms, 2pt/ms)·오프셋(−10000–10000ms, 1pt/ms), 기존4pt 문턱·정수 native 편집·전체 style 검증·한 scrub Undo·취소를 연결했다. Store 두 허용 목록 외 모델/FFT/renderer/schema/계보 변경은 없다. Maximum Height와 다른 필드 위치를 유지한다.
- **시간·안전:** centered half-open 분석 창·기존 표본 반올림·offset 부호·clip/file 밖0·보수적 overlap 거절·정확 frame/source/세대 검증을 유지한다. 한정 내부 Export 결과로 full parity를 선언하지 않는다.
- **이전 FX-01C 자동 증거(이번 CLOSE에서 재실행하지 않음):** 첫 시도의 Debug1회 성공·서명/App Sandbox/source152 일치. 8개 앱/helper 그룹 합계 **1230 PASS/0 FAIL/0 SKIP**이며 numeric443·실제Inspector95·설치Preview190·playback146·image130·overlay61·cached자막10·실제미디어155가 각각 PASS/0 FAIL/0 SKIP, Seek18개/raster66/66·잘림0. 엔진 최초99개는98 PASS/새fixture1 FAIL, 기존ripple안전 규칙에 맞게 fixture만 정정한1개 재실행은1 PASS다. 서로 다른99개의 최신 결과가 PASS이며 전체재실행은 아니다. 합성 timing/경계/계보·한정 실제 internal worker4설정154prepare/18비교를 포함하며 자세한 범위는 [결정 기록](DECISIONS.md#2026-11-18-spectrum-fx-01c-분석-창과-오디오-오프셋)을 따른다. 최대 단일1226.4MiB·aggregate1746.8MiB·관리약17.00GiB·pressure1, 자원중지/자동재시도0. 기존 FX-01B 수치와 owner 핵심10관찰은 과거 별도 증거다.
- **물리 미시험과 입력 경계:** Escape·앱/창 deactivation 취소·모든 focus/keyboard edge case·물리 UI의 극단 offset 경계·장시간·다른 하드웨어·측정 FPS·전체 Preview/internal Export parity는 소유자 수락에 포함되지 않는다. 저장값300/−500은 소유자의 직접 관찰이며 특정 디스크 파일·경로를 이번에 검사했다는 뜻이 아니다. 사용한 launcher·재연결 절차도 추정하지 않는다. 이미지가 든 프로젝트의 custom Debug와 `-OTFEnableImageImport` 요구 및 helper bookmark가 owner sandbox 접근을 보장하지 않는 제약은 그대로다.
- **유지되는 OPEN과 다음 제안:** native Inspector7 FAIL/4 SKIP·내부 Undo/Redo Seek 지연·image gate-off 재연결 UI, 장시간/다른 하드웨어/full Preview/Export parity 미검증·public Spectrum Export OFF. schema·migration 변경은 없다. UX-02는 planned v1.1 deferred WIP·미수락이다. **다음 제안 단계는 SPECTRUM-FX-02 설계 검토**이며 범위·구현은 미승인·미구현이다. 별도 소유자 검토 전 시작하지 않는다. 이번 CLOSE는 수락 기록과 로컬 체크포인트만 승인하며 push·merge는 하지 않는다.

## 이전 실행·수락 기록

아래 날짜별 “현재”, 미커밋·승인 대기·PARTIAL은 작성 당시의 상태다. 기존 결정·실패·검증 범위를 보존하며 최신 게시·기능 판정은 위 현행 표를 따른다. §S의 현행 요약도 위 표와 함께 읽는다.

**2026-11-17 · SPECTRUM-ZERO-01C — 소유자 수락 6/6 PASS / 실제 내장 overlay 61 PASS / 보존 확인 PARTIAL / 11파일 체크포인트 승인 대기.** feature/subtitles @ 30e02a54ae67e36959d8baef10f04dd01e3d8eef, upstream/live remote와 일치한다. 기존 구현·회귀·문서 11파일을 단일 커밋으로 제안하며 staging/commit/push는 하지 않았다([수락·회귀 경계](DECISIONS.md#2026-11-17-spectrum-zero-01c-소유자-수락과-회귀-계약-정리)).

- ✅ **소유자 수동 수락 6/6 PASS:** paused 0초 점, 모양·간격·색, 음악 반응, 활성 구간, 편집·Undo/Redo, 기존 Seek·이미지 재생을 실제 Mac의 01B에서 확인했다는 소유자 보고다. 자동 결과·장시간·다른 하드웨어·전체 parity 수락과 구분한다.
- ✅ **계약 정리:** 유효한 Digital 0 분석을 nil로 기대한 내장 검사 한 곳을 실제 최소 원 래스터·독립 기하·프레임/소스 식별 검사로 바꿨다. 제품 렌더러·FFT·시간 매핑·모델·UI·검증 guard는 바꾸지 않았다. 기존 missing/pending/stale/비활성 검사도 유지한다.
- ✅ **이번 자동 검증:** 엔진 전체 85, 실제 내장 overlay 61, zero Preview 23, playback 146, image intent 130, scrubbing 138, Draft/Store/지속성 223이 각각 PASS/0 FAIL/0 SKIP다. Seek 18/18·raster 66/66 일치이며 실제 내장 결과를 이전 임시 진단 복사본으로 대체하지 않았다. native Inspector 138 PASS/7 FAIL/4 SKIP 중 scrubbing 33/33·ColorPicker 5/5 PASS이고 기존 실패 7개는 그대로다. 최초 이미지 진단의 인자 오류 1 PASS/18 FAIL와 정정 후 130/130의 증거도 보존했다.
- **빌드·검증 한계:** 새 Debug 빌드 1회 성공, current source/서명 확인. 기존 한도·예측 guard를 유지했고 task 최대 단일 약 1219.9MiB·aggregate 1879.8MiB·관리 디스크 15.78GiB·pressure 1, 자원 중지/자동 제품 재시도 없음이다. Preview/내부 Export 5프레임 전체 바이트 비교와 120프레임 checkpoint는 제한된 검사이며 전체 parity 수락이 아니다.
- ⏳ **보존 확인 PARTIAL:** 보호 untracked 5파일 중 루트 .DS_Store만 시작/최종 해시가 다르며 원인은 확인되지 않았다. 현재 파일·증거 사본을 보존하고 stage/복원/삭제하지 않았다. 나머지 보호 파일·원본 미디어·기존 프로젝트/서명 앱/증거·main·복구 참조는 유지됐으며 이 메타데이터는 11파일 제안에서 제외한다.
- ⏳ **열린 제한:** native Inspector 7 FAIL/4 SKIP, 내부 Undo/Redo Seek 지연 OPEN, 장시간·다른 하드웨어·전체 Preview/Export parity 미검증, 공개 Spectrum Export 비활성은 유지한다.

아래 SPECTRUM-ZERO-01은 최초 구현 당시 기록이다. 01B에서 Debug 빌드를 복구했고 수동 수락과 내장 검사 정리의 현재 상태는 위 01C를 따른다.

**2026-11-17 · SPECTRUM-ZERO-01 — 공유 렌더러 구현·엔진 범위 검증 / Debug 빌드 안전 중지, 앱 회귀·수동 수락 미완료.** feature/subtitles의 HEAD/upstream/live remote는 30e02a54ae67e36959d8baef10f04dd01e3d8eef다. 변경은 미커밋·미스테이징이며 commit/push/merge하지 않았다([구현·검증 경계·자원 중지](DECISIONS.md#2026-11-17-spectrum-zero-01-digital-0높이-최소-요소)).

- ✅ **공유 렌더러:** 유효한 Digital 0높이 밴드는 기존 중심·색·알파·두께 직경의 독립 원이다. 0초 전용 placeholder·양수 amplitude floor·연결 기준선을 넣지 않았다. Reaction 0/최대 높이 0도 같은 원을 사용하고, 양수 막대·Analog·FFT·시간/소스 매핑·frame validation·Format 10은 유지한다.
- ✅ **이번 엔진 검사:** 최초 85개 중 84 PASS/1 FAIL/0 SKIP, subpixel 8비트 색상 양자화의 기대값 정정 후 관련 7개는 7 PASS/0 FAIL/0 SKIP다. 나머지 78개와 합친 서로 다른 85개의 최신 결과가 PASS이며 전체 재실행은 아니다. 실제 내부 Export worker와 Preview coordinator의 5개 프레임 bands/래스터 일치, checkpoint 인코딩/디코딩과 public gate 거부를 포함한다.
- ⏳ **빌드·앱 검증:** 제품 빌드 1회는 기존 예측 RSS 중지로 BUILD INTERRUPTED, 재시도하지 않았다. 실측 단일 최대 약 1086.6MiB·aggregate 약 1449.3MiB·관리 디스크 약 15.33GiB·pressure 1이며 기존 signed 앱은 보존했다. 새 실행 가능한 Debug 앱이 없어 이번 앱 overlay·Seek·image playback·numeric scrubbing 회귀와 소유자 수동 확인은 아직 실행하지 못했다. 엔진 통과만으로 SPECTRUM-ZERO-01 전체 완료를 표시하지 않는다.
- ⏳ **기존 제한 유지:** native Inspector 7 FAIL/4 SKIP, 내부 Undo/Redo Seek 지연 OPEN, 장시간·다른 하드웨어·전체 Preview/Export parity 미검증, 공개 Spectrum Export 비활성. 선택 가이드/핸들 SPECTRUM-UX-02는 별도 미구현이다.

아래 01C/01B는 당시 감사·검증 이력이다. scrubbing 체크포인트는 이후 위 30e02a54ae67e36959d8baef10f04dd01e3d8eef로 게시됐고, 당시의 SPECTRUM-ZERO-01 미구현 상태는 위 후속 구현 기록으로 갱신한다.

**2026-11-16 · SPECTRUM-UX-01C — scrubbing 소유자 수락 6/6 PASS / 체크포인트 승인 대기.** feature/subtitles, HEAD/upstream/live remote는 b7a571e098c8e71c6f837dd0c8d345851bd1f2f6다. 일곱 파일의 구현·회귀·수락 문서 변경은 미커밋이며 staging/commit/push/merge하지 않았다([수락·체크포인트](DECISIONS.md#2026-11-16-spectrum-ux-01c-소유자-수락과-체크포인트-감사)).

- ✅ **소유자 수동 수락 6/6 PASS:** 일곱 필드 scrubbing, 클릭·정수 입력, live Preview·Undo/Redo, Escape·포커스 상실 취소, 기존 slider·ColorPicker, 기존 Preview 회귀를 소유자가 직접 PASS로 보고했다. 이번 소유자 보고는 아래 01B 자동 검증과 별개이며 01C에서 새 빌드·테스트·앱 조작은 하지 않았다.
- ⏳ **미해결 유지:** native Inspector 7 FAIL/4 SKIP, 내부 Undo/Redo Seek 지연 조사는 OPEN이다. 장시간·다른 하드웨어·전체 Preview/Export parity는 미검증이며 공개 Spectrum Export는 계속 비활성이다.
- ➡️ **SPECTRUM-ZERO-01 — 별도 미구현 요구:** 활성 Digital Spectrum은 유효한 zero-amplitude에서도 밴드별 작은 요소로 위치를 드러내고 0초 전용 예외 없이 실제 분석 반응·기존 위치/밴드 수/두께/색/모드를 사용한다. 현재 공유 renderer는 0높이 밴드를 건너뛰고 모두0이면 nil을 반환한다. 같은 renderer의 bounds/draw·빈 결과 계약과 Preview/내부 Export 회귀를 함께 다룰 후속 승인이 필요하다. 소스상 frame0 요청 경로는 있지만 실제 owner 세션의 지연/표시는 이번에 재현하지 않았다. 선택 기준선·핸들이 필요하면 SPECTRUM-UX-02로 별도 제안한다([감사·상태 구분·위험](DECISIONS.md#2026-11-16-spectrum-zero-01-미구현-요구와-소스-감사)).

아래 SPECTRUM-UX-01B는 당시 구현·자동 검증 보고이며 당시 수락 대기는 위 01C의 소유자 보고로 갱신됐다.

**2026-11-16 · SPECTRUM-UX-01B — 숫자 직접 드래그 구현·범위별 자동 검증 완료 / 소유자 수동 수락 대기.** 기준 feature/subtitles, 게시 HEAD/upstream/live remote는 b7a571e098c8e71c6f837dd0c8d345851bd1f2f6다. 이번 변경은 미커밋이며 staging/commit/push/merge하지 않았다([구현·검증·한계](DECISIONS.md#2026-11-16-spectrum-ux-01b-숫자-직접-드래그)).

- ✅ **구현:** 시작/끝 X·Y, 최대 높이, 두께, 반응 강도 숫자 자체를 Spectrum 전용 native 컨트롤로 드래그한다. 4pt 임계 구간, 좌표/높이 1pt·두께 6pt·반응 2pt당 정수 1 step, 기존 범위·기준선 검증을 사용한다. 짧은 클릭 전체 선택·직접 입력·Return/초점 이탈·Tab/Shift-Tab을 유지한다. 추가 slider·버튼·handle은 없으며 기존 두 slider·ColorPicker는 유지한다.
- ✅ **거래와 보존:** 전용 token/session/선택/revision/generation 검사, 한 번 놓기 Undo 한 단계, net-zero 0단계, Escape·앱/창/first-responder 상실·필드 해제 취소와 late event 거부를 구현했다. 원래 표시 정수로 돌아오면 시작 milli 값을 복원하며 untouched·0.5px legacy 정밀도를 바꾸지 않는다. 다른 편집·미디어 등록·저장·프로젝트 교체 경계와 기존 style-only Preview를 사용한다. 모델·FFT·Timeline 의미·Format 10·PTS/source/frame validation·공개 Export gate는 변경하지 않았다.
- ✅ **이번 자동 실행:** 집중 138, 키/미디어 경계 19, Draft/Store/persistence 223, playback 146, overlay 58, 이미지 playback-intent 130 모두 PASS/0 FAIL. Seek 18/18 캡처와 raster 66/66 일치다. 실제 Inspector의 새 scrubbing 33/33 PASS는 native 합성 이벤트와 real WAV/레이어 관측이며 물리 입력·화면 FPS 수락이 아니다.
- ⏳ **기존 실패·SKIP 유지:** 전체 native 입력은 138 PASS/7 FAIL/4 SKIP이다. 일곱 AXSlider 실패 이름은 과거 native/INPUT 기준 105 PASS/7 FAIL/4 SKIP과 같고 이번에 해결하거나 이전 바이너리를 새로 재실행한 것이 아니다. 외부 semantic AX·물리 slider·disclosure SKIP을 포함해 미검증을 숨기지 않는다.
- **빌드·증거:** 제품 빌드 두 번 성공, 선택적 메타데이터 보완 빌드 한 번은 예측 RSS로 중지하고 재시도하지 않았다. 현재 소스는 성공한 Final Debug와 62개 fingerprint가 일치한다. 기존 signed 앱·증거를 보존했고 단일 job, RSS·memory pressure·19.25/20GiB 디스크 중지 규칙을 유지했다. 검사 환경의 초기 실패·원인·재검사 범위는 위 결정 기록에 남겼다.
- ⏳ **소유자 수락 대기:** 실제 숫자 드래그와 창 밖 놓기·Escape·앱 전환·Undo/Redo·기존 slider/ColorPicker, 기존 Seek/이미지 playback 동작을 실제 Mac에서 확인해야 한다. 내부 Undo/Redo Seek 지연 조사는 OPEN, 장시간·다른 하드웨어·전체 Preview/Export parity는 미검증이고 공개 Spectrum Export는 계속 비활성이다.

아래 PREVIEW-IMAGE-01C는 당시 체크포인트 준비 이력이다. 해당 구현·수락 체크포인트는 위 b7a571e098c8e71c6f837dd0c8d345851bd1f2f6로 게시됐으며 이번 숫자 UX 수락과 구분한다.

**2026-11-16 · PREVIEW-IMAGE-01C — 구현 완료·소유자 수락 6/6 PASS / 체크포인트 제안 승인 대기.** 기준은 feature/subtitles, 마지막 게시 HEAD/upstream 15c721f596ac0840a1a12d933988bfa7bd86b9dc다. 이미지 재구성 중 Play 의도 보존과 Pause/Toggle·버튼/Space/메뉴의 구현, 관련 회귀 검사와 수락 문서 총 7파일을 단일 체크포인트로 제안한다. 변경은 미커밋이며 staging/commit/push는 실행하지 않는다([구현·자동 검증](DECISIONS.md#2026-11-16-preview-image-01b), [소유자 수락·범위](DECISIONS.md#2026-11-16-preview-image-01c)).

- ✅ **소유자 macOS 수동 수락 6/6 PASS:** 이미지 편집 직후 재생, Undo/Redo 직후 재생, Space·메뉴 재생, 반복 Undo/Redo와 Seek, Pause·Toggle, 기존 Spectrum Seek 회귀를 소유자가 직접 시험해 모두 PASS로 보고했다. 초기 미디어 재연결은 준비 상황으로 기록하며 별도 재현 근거 없이 재연결 자체를 새 결함으로 판정하지 않는다. 아래 자동 검증과 별도의 소유자 보고이며 장시간·다른 하드웨어·전체 Preview/Export 수락으로 확대하지 않는다.

아래 자동 수치는 보존된 PREVIEW-IMAGE-01B 증거의 기존 보고다. 이번 PREVIEW-IMAGE-01C에서는 빌드·테스트를 재실행하지 않았다.

- ✅ **기존 01B 집중 자동 검증 보고 130 PASS / 0 FAIL / 0 SKIP:** 보류 재생 한 번 소비, Pause 취소, 반복 Play, Toggle parity, 구세대·프로젝트·item 교체/실패, 설치 seek, AppKit 문맥 로컬 Space와 텍스트 입력 보호. 소유자 손 입력 검사가 아니다.
- ✅ **기존 01B 동일 재생 58사례 최초 요청 성공 7→58건:** 두 계열 A–H 각 3회와 준비 완료/구세대/queued 대조다. 보류 51건은 각 한 번 소비되고 준비 전 transport 시작 및 표본 651개의 승인 PTS 불일치는 0이었다. 실제 화면 표시 시각이나 전체 Preview 검증을 뜻하지 않는다.
- ✅ **기존 01B 빌드 회귀 보고:** playback 146(임시 nil 검사 23 포함), Draft/Store/persistence 223, overlay 58 모두 PASS. Seek 오디오/이미지 9개씩 총 18/18 캡처 완료, 잘못된 frame/PTS·nil 중 표시 0표본, authoritative style raster 66/66 일치다.
- **자원·검사 한계:** 성공한 첫/최종 signed Debug를 모두 보존했다. 메모리 압력으로 A–H 배치를 35사례 뒤 중지하고 정상 압력 회복 후 남은 19사례를 별도 프로세스에서 완료했다. 첫 background 집중 검사 120 PASS/7 FAIL은 AppKit 문맥의 최종 130 PASS와 구분하며 보조 프로브 컴파일 실패도 보존했다. 이 자동 계측은 물리 입력이나 화면 scan-out 계측이 아니며 수동 수락은 위 소유자 보고에 따로 근거한다.
- ⏳ **남은 성능 조사·미검증:** 소유자 6/6 수락과 별도로 내부 Undo/Redo Seek 53.6→116.2 ms 우려는 OPEN이다. 장시간 성능·다른 미디어/하드웨어·전체 Preview/Export parity는 미검증이며 공개 Spectrum Export는 계속 비활성이다.

아래 PREVIEW-SEEK-01C 단락은 당시 체크포인트 준비 이력이다. 해당 체크포인트의 현재 게시 HEAD는 위 15c721f596ac0840a1a12d933988bfa7bd86b9dc이며 이번 6/6 수락은 소유자의 직접 보고에 별도 근거하며 아래 당시 기록을 소급 변경하지 않는다.

**2026-11-16 · PREVIEW-SEEK-01C — 구현 완료·소유자 수락 기록 / 체크포인트 승인 대기.** 기준은 `feature/subtitles`, 게시 HEAD/upstream `c96a8f6f5cb9418ddb36fddc1e3e66344d0cfd38`다. PREVIEW-SEEK-01B의 임시 timing `nil` 처리 수정은 유효한 작업·결과를 기존 상한 안에서 보존하고, 복귀 시 정확한 현재 프레임과 원본 정체성을 재검증한다. 새 seek·세션/item/소스 교체 등 기존 definitive invalidation은 유지한다. 구현·회귀 3파일과 DECISIONS/ROADMAP 2파일, 총 **5파일**의 단일 로컬 체크포인트를 제안하며 staging·commit·push는 별도 승인 전까지 하지 않는다. 아래 이전 체크포인트·PARTIAL 기록은 당시 이력이다.

- ✅ **시험한 동작의 소유자 수락 5/5 PASS:** 일반 ruler seek, seek 직후 즉시 재생, 재생 중 seek, 빠른 연속 seek, Undo/Redo 후 seek. 소유자는 PREVIEW-SEEK-01B Debug 앱의 이 다섯 조건에서 눈에 띄는 Spectrum 공백·비정상 동작을 느끼지 않았다고 보고했다. 모든 seek 조건·하드웨어·장시간 성능 수락으로 확대하지 않는다([결정·수락 범위](DECISIONS.md#2026-11-16-preview-seek-01b-구현과-소유자-수락)).
- ✅ **구현 및 범위별 기존 자동 PASS:** playback 146(새 검사 23개 포함), Draft/Store/persistence 223, overlay 58. 전후 108개 내부 캡처에서 잘못된 frame/PTS 및 nil 중 표시 0표본, raster 378개 비교 불일치 0개. 이번 문서 작업에서 빌드·테스트를 재실행한 수치는 아니다.
- ⏳ **자동 검증 한계:** native 입력 **105 PASS / 7 FAIL / 4 SKIP**. 이전 INPUT 바이너리에서도 같은 실패 7개가 재현됐으며 해결로 표시하지 않는다. 전체 자동 검사 PASS를 주장하지 않는다.
- ⏳ **내부 설치 지연 성능 조사 OPEN:** 이미지 ruler seek 중앙값 **122.0→63.5 ms**, 재구성 완료 후 Undo/Redo seek **53.6→116.2 ms**(각 n=3). 내부 레이어 시각이며 화면 FPS가 아니다. 지연 증가·분산과 장시간 성능 미검증을 §S.6에서 유지한다. 전체 Preview/Export parity는 미검증, 공개 Spectrum Export는 비활성이다. 재구성 중 이미지 스타일 Undo/Redo 직후 즉시 play가 시작되지 않는 기존 별도 결함도 이번 "Undo/Redo 후 seek" 수락으로 닫지 않는다.

---

**SP-6D-03 · Format 10 / 반응 강도 개발 체크포인트 준비 (2026-11-13).** 현재 기준은 `feature/subtitles`, HEAD/upstream/live remote `8c4e12f8779802b6d53fea5d00f8136478a01bb9`, main `44943eadabdf5a37d5242d614e7279813126dfde`다. 제품·직접 시험 16파일과 ROADMAP/HANDOFF 2파일, 총 **18파일** 후보다. index는 비워 두며 별도 소유자 게시 승인이 필요하다. 아래 SP-5D 및 이전 승인 대기는 당시 역사 기록이다. **SP-6 전체 완료가 아니다.**

**구현 구분.** (A) Int 0…200 `reactionPercent`, legacy 기본100, 실제 Spectrum이 있으면 형식10, 이미지 전용9·빈 Spectrum 레인/계보8의 기존 규칙을 유지한다. 앱의 이미지 인식 persistence 경계는 1…10을 처리하지만 저수준 temporal ProjectFile은 9·이미지 인식 문서를 직접 읽지 않는다. 새 형식의 필수 정수 토큰·범위·unknown-field 검증, 혼합 이미지/Spectrum·temporal projection을 포함한다. (B) 공유 renderer는 유한 0…1 밴드에 강도를 곱해 0…1로 제한하고 100%는 원래 밴드를 그대로 쓴다. 0%는 기존 empty/무음 의미, 200%는 두 배 후 제한이다. 분석/PCM cache·타이밍·계보와 분리하며 Inspector 숫자/정수 slider·pause-for-edit·기존 history/선택/session 보호를 쓴다. 두께·반응 slider 세션 kind는 분리한다. (C) ColorPicker binding revision/continuous 갱신 회귀를 고치며 기존 P3→extended-sRGB 유한 채널 clipping·8-bit 양자화·alpha/숨은 스타일·stale 보호를 유지한다. (D) SpectrumOverlaySelfTest async Scenario/동기 pixel probe 분해는 기존 65개 검사와 diagnostics를 유지하는 Debug 컴파일 메모리 개선이다. (E) SP-6C-02 pending-latest 요청 병합·동일 confirmed paused frame 유지·revision/stale/cancellation 검사는 **잠정 유지**이며 native stutter 해결이 입증된 정책이 아니다.

**기존 자동 실행 — 이번 작업에서 재실행하지 않음.** SP-6B-03 **55/55 형식 시험 PASS**, 당시 앱 빌드는 RSS 조기 중지(exit -15)였다. SP-6B-07 async 분해 뒤 Debug 빌드·strict 서명 PASS(compiler 개별 관측 peak 446,272 KiB). SP-6C-01 **엔진15·live723 PASS**, signed Debug PASS. SP-6C-09 **엔진79·live732·Timeline57 PASS**, 구문 검사·단일 증분 Debug 빌드·strict 서명 exit0. 수치는 중복되는 기존 검사를 포함하므로 독립 coverage로 합산하지 않는다. live는 제품 메서드 추출과 Preview/document/notification 경계 대역이며 native 이벤트 전달·물리 화면 검사가 아니다. 병합 검사는 실제 session/coordinator/renderer/layer와 host/store 대역을 사용한다. 최초 Timeline 검사는 offscreen NSView needsDisplay 읽기 단언에서 exit -5였고, 실패 로그 보존·별도 소유자 승인 뒤 setter 호출을 기록하는 수정 진단 1회가 57 PASS였다. 이전 진단 컴파일 실패·RSS 중지·owner FAIL 기록도 보존한다.

**SP-6D-01 native Spectrum-only 지속성.** 소유자가 새 `app/selftest-work/sp5a06-owner-manual-20261112/fixture-sp6d01-20261113-01.ontheframe`에서 100→150 변경·dirty·저장·닫기·재열기, 150/Preview/미디어 복원·미수정·Undo 비활성을 확인했다. 별도 파일 검사는 **형식8→10·명시적 정수150 외 의미상 차이 없음**, ID/계보·bookmark/미디어·자막·두께3.125·alpha192·다른 style 보존을 확인했다. 원본 SHA-256 `0eed2cebb6326351bd70dd7e7c3f878b368c3c31096adb1bae37e8061d93c6ca`, 새 저장 사본 `c728633036bcbc0771eaeb0204578b7f946591730bf840c359e3753dea660d49`.

**SP-6D-02 native 혼합 지속성 — 준비와 편집을 분리.** 기존 생성 fixture `app/selftest-work/sp3c239/replay/mixed/test.ontheframe`(형식9, SHA-256 `928aa83e48249b103bda93e9cd5730f39f60b9850a7f48f13b58e5644c079481`)를 같은 폴더의 새 `fixture-sp6d02-20261113-01.ontheframe`으로 배타 복사했다. 초기 bookmark가 없어 세 미디어가 Sandbox에서 누락됐다. 일반 실행에는 JPEG 재연결 UI가 없어 소유자가 새 사본 준비 상태를 저장·정상 종료한 뒤 명시적으로 승인한 기존 **`-OTFEnableImageImport` 내부 Debug 인자**로 재실행하고 영상/WAV/JPEG를 직접 재연결했다. 준비 저장은 bookmark3개 추가·영상/WAV modifiedNs를 실제 파일 시각으로 갱신·형식9→10·reactionPercent100 명시화였다. 미디어 바이트는 변하지 않았다. 재연결 완료 baseline SHA-256 `e3a76fc0c75db95e817a2ceba59629b2daa95a39d63693e02dba8ad4437da769`. 그 뒤 소유자가 150 변경·저장·닫기·재열기하여 이미지/영상/소리/Spectrum·150·스타일·미수정·누락/재연결 경고 없음을 확인했다. 최종 SHA-256 `9cc4ee640214cfc53b1ed6d795abdbb1b30a6cf00749fd686cf4df1dce2eeed1`; 완료 baseline 대비 **reactionPercent100→150만 변경**, 이미지 descriptor·ID/sourceKey·오디오 계보·bookmark·자막·비Spectrum 데이터 보존. 이 fixture는 두께3·alpha255이며 분수 수동 근거는 SP-6D-01이다. 제한된 내부 혼합 경로 PASS이지 일반 공개 이미지 지원이나 공개 Spectrum export 승인이 아니다.

**성능은 미해결 FAIL.** 소유자는 두께·반응 slider native stutter를 반복 확인했다. 동기화한 SP-6C-06 기록의 751/754 입력·298/300 main 전달이 tracking 모드여서 완전한 tracking 차단으로 설명되지 않는다. main queue 중앙값 약21.38/37.46 ms·최대522.27/831.52 ms와 tracking 중 SwiftUI/AppKit layout 스택이 관측됐지만 원인은 미확정이다. 합성 burst 개선은 native smoothness가 아니다. SP-6C-07은 Timeline 표시988회 생략에도 owner FAIL이 유지됐고 trace가16,384행에서 잘려 서로 다른 gesture의 raw sample 수로 개선률을 계산할 수 없다. SP-6C-09에서 해당 Timeline 비교/조기 반환과 임시 profiling/menu/buffer/run-loop 계측을 제거했다. 역사 로그·정당한 기존 Debug 검사는 보존하며 현재 Timeline 소스는 공개 HEAD와 동일하다.

**한계와 다음 순서.** native old-app 형식10 거부는 DEFERRED(frozen header admission 자동 시험만 PASS), 전체 ColorPicker panel/focus/project 수명, 전체 Preview/export·물리 screen/audio parity·Release readiness는 미검증이다. 역사적 SP-4B 108.33 ms model-layer gap·약172.31 ms 첫 관측→첫 image 간격도 미해결이며 physical scanout 측정이 아니다. 공개 Spectrum export gate 유지. 다음은 **18파일 manifest 별도 게시 승인 → 독립 bounded Preview 성능 작업 범위 승인**이다. 후속 성능 작업은 같은 disposable fixture·정지 위치·창 크기·appearance·native gesture/계측 조건에서 trace 완결성·최종 revision/값·빈화면/stale 결과·history/계보 보존·소유자 부드러움 관찰과 지연 분포/긴 정지를 비교한다. 근거 없는 FPS/ms 목표를 만들지 않고 새 계측/빌드/변경은 후속 승인 범위에서 한다.

증거: `app/selftest-work/sp6b03-20261113-81be8d61/`, `sp6b07-20261113-3adc67cc/`, `sp6c01-20261113-83840dc7/`, `sp6c09-20261113-f97a6b6a/`, `sp6d01-20261113-a0644099/`, `sp6d02-20261113-20a9e5bd/`의 기존 보고/로그. 원본·시험 baseline·미디어·raw evidence·recovery ref3개와 제외 untracked5개(`.DS_Store`, `.claude/settings.json`, `app/.DS_Store`, `design/.DS_Store`, `app/diagnostics/spectrum-style-edit-check.py`)는 보존·후보 제외다. 이번 SP-6D-03은 문서 두 개만 수정하며 새 빌드/시험/앱 실행·종료/저장/staging/commit/push하지 않는다.

---

**SP-5D-10 · Live Spectrum Inspector 체크포인트 / 소유자 커밋 승인 준비.** 기준 브랜치 `feature/subtitles`, HEAD/upstream/live remote `3573c5520879093282d6f4a86bfe383f2d61f73f`다. 미커밋 제품 후보는 ContentView.swift·ProjectStore.swift·SubtitleUI.swift·KeyRouting.swift·PausedSpectrumOverlay.swift 5개와 두 문서 총 7개다. 이번 작업은 문서 두 개만 수정하며 빌드·테스트·앱 실행/종료·프로젝트 저장·staging·commit·push하지 않는다. 아래 SP-5C-11 승인 대기는 당시 기록이며 그 체크포인트는 위 HEAD로 게시됐다.

**구현 범위.** 시작/끝 X·Y·높이·두께의 새 픽셀 입력은 정수만 받는다. SPECTRUM-INPUT-01(2026-11-16 소유자 지시)은 기존 소수값도 최근접 정수로 표시한다(정확한 절반은 0에서 먼 쪽). 정수 문법·범위를 검증한 입력이 원래 표시 정수와 같으면 정확한 milli 원본을 보존하고, 다른 정수의 명시적 편집만 저장한다. Tab·Return·초점 이동의 동일 값 writeback은 편집으로 취급하지 않는다. 자동 검사와 소유자 native 수락은 별도 보고한다([표시 규칙](DECISIONS.md#2026-11-16-spectrum-input-01-spectrum-정수-ui소유자-작업-지시)). 변환 버튼은 없다. 두께 Slider는 1–64 px·1 px step이며 untouched legacy 값을 slider 표시만으로 쓰지 않는다. Spectrum에서만 RGB 숫자 입력과 Apply/Cancel을 제거했다. 숫자는 Return/포커스 이탈, 방향·모드는 유효 선택 즉시, slider·ColorPicker는 유효 변경마다 Preview에 반영한다. 숫자 불완전/무효 입력은 commit하지 않는다. 승인된 P3→extended-sRGB 유한 성분 clipping·최근접 8-bit 양자화와 alpha/숨은 스타일·ID/소스 계보·타이밍·형식 8을 유지한다. 기존 그룹·전체 폭 단일 클릭 헤더와 slider 아래 8pt 간격을 유지한다.

**history 경계·두 결함 수정.** Spectrum 전용 live 세션은 기존 Timeline/EditHistory를 재사용한다. slider 드래그 종료 한 번이 Undo 한 단계, 숫자/메뉴 유효 변경은 각각 한 단계다. ColorPicker는 패널 닫힘·키 포커스 이탈 또는 다른 편집/선택/Undo/저장 시작에서 세션을 끝낸다. 실제 native drag 종료 감지나 timer debounce가 아니다. 다른 문서 동작 앞의 기존 commitInlineEditIfAny에 세션 종료를 연결했다. SP-5D-09는 키보드 Undo 라우터에 빠졌던 Spectrum pending 세션을 포함하고, Undo/Redo의 색 이벤트 revision 및 패널 재활성화 보호를 추가했다. 정지 overlay refresh가 새 비동기 결과 전에 레이어를 삭제하던 경로는 style-only publication에서 같은 confirmed frame·item·seek proof의 기존 레이어를 유지하고 결과를 교체하도록 수정했다. 무효 source/failed 결과는 계속 지우며 전체 media-player·자막 재설치를 피한다. renderer 알고리즘·schema·entitlement·export 게이트 변경은 없다.

**기존 자동 실행 증거.** SP-5D-03은 **72 focused PASS**·compiler/executable exit 0, signed Debug 빌드 PASS다. SP-5D-05-07의 검사 대역 MainActor 컴파일 실패를 보존하며, SP-5D-08은 격리/호출 문맥을 수정해 타입 검사·컴파일·실행 exit 0, **161 PASS**(정수/legacy 72 + live 세션 89), signed 증분 빌드 PASS였다. SP-5D-09는 **291 PASS**(위 161 + 실제 renderer 64개 두께와 CALayer 검사 128 + 라우팅 조건 2), 타입 검사·컴파일·실행 exit 0, signed 증분 Debug 빌드 PASS다. Preview publication·notification 대상은 일부 대역이며 CALayer 검사는 전체 비동기 PlayerNSView 표시나 물리적 화면 연속성을 구동하지 않는다. 라우팅 2건도 native 키 이벤트 검사가 아니다. 증거는 `app/selftest-work/sp5d03-20261113/`, `sp5d0507-20261113/`, `sp5d08-20261113/`, `sp5d09-20261113/`에 보존한다. 이번 문서 작업에서 새 실행은 없었다.

**소유자 관찰과 실패 이력.** SP-5D-02에서 3.125 정밀값 표시 PASS 뒤 변환 버튼이 불필요하다는 의견으로 직접 입력 UI로 바꿨다. SP-5D-08 단계의 소유자 보고는 slider live Preview·한 단계 Undo/Redo·숫자 commit·ColorPicker live Preview·선택 전환 PASS, 간격 개선 수락이었다. 그러나 실제 ColorPicker Undo 그룹은 처음 FAIL, slider 깜빡임도 보고됐다. SP-5D-09 후 소유자는 ColorPicker Undo/Redo로 시작/최종 색·Preview·swatch가 일치하고, slider 변경이 깜빡임 없이 자연스러우며, 한 번의 드래그를 Undo/Redo 한 번씩으로 직전/최종 두께·Preview에 복원하고 다른 값·오류가 없음을 확인했다. 이는 해당 재시험 조건의 소유자 PASS이며 전 장치/프레임/수명 경로의 보장이 아니다. 당시 저장하지 않았다는 보고를 유지한다.

**보호 상태·한계·다음 제안.** SP-5D-10에서 실행 중인 ON-THE-FRAME 앱은 관측되지 않았다. 마지막 소유자 보고의 미저장 값은 정확한 최종 색/두께 숫자가 없고 현재 메모리 상태도 확인 불가다. 시험 프로젝트 `app/selftest-work/sp5a06-owner-manual-20261112/fixture-sp5d02-20261113-01.ontheframe`와 기존 `fixture-sp5b03m-20261112-01.ontheframe`의 저장 SHA-256은 각각 `0eed2cebb6326351bd70dd7e7c3f878b368c3c31096adb1bae37e8061d93c6ca`로 유지됐다. live 편집을 실제 새 프로젝트에 저장/재열기하는 소유자 지속성 확인, 현재 적용 hidden-field/계보의 독립 계측, 모든 native 패널·focus·프로젝트 교체·비 Spectrum 편집 경로는 미완료다. format 8 자동 왕복은 수동 지속성 PASS를 대신하지 않는다. 전체 물리 screen/audio·Preview/export parity 미검증, 공개 Spectrum export 게이트 유지, Release 준비 미승인, 역사적 SP-4B 시작 공백 미해결이다. Stage 5 전체 완료가 아니다. 다음은 7파일 manifest의 별도 게시 승인, 이후 제안인 Audio Analysis·반응 강도 controls 설계 검토(구현 별도 승인)다. 기존 진단·소유자 파일 5개, 시험 프로젝트/미디어·fixture·빌드·raw evidence는 제외·보존한다.

**SP-5C-11 · Inspector 체크포인트 준비 / 별도 게시 승인 대기.** `feature/subtitles`, HEAD/upstream/live remote 기준은 `c8935f280ff2de63ce1611b35a03115c13ec5532`다. 미커밋 제품 변경은 ContentView.swift 하나이며 최종 후보는 이 파일과 ROADMAP/HANDOFF 총 3개다. 소스 검토에서 이번 범위의 데이터 손실·보안 차단 문제는 확인하지 못했다. 이번 작업은 문서 두 개만 수정하고 빌드·테스트·앱 실행·프로젝트 저장·staging·commit·push하지 않는다. 아래 SP-5B-06 승인 대기는 당시 기록이며 ColorPicker 체크포인트는 위 HEAD로 게시됐다.

**현재 구현.** Spectrum 소스 선택·정보·경고는 보이게 유지하고 스타일을 ‘위치 및 크기’(시작/끝 X·Y, 높이), ‘모양 및 색상’(mode·두께·sides·RGB·ColorPicker)으로 묶었다. 두 DisclosureGroup은 기본 펼침이며 상위 View가 draft를 소유한다. 오류 안내·Apply/Cancel은 접히는 영역 밖에 있다. SP-5C-03 전용 DisclosureGroupStyle은 하나의 Button·전체 폭 contentShape로 화살표·제목·빈 헤더 영역을 한 번씩 토글하며 접근성 상태 안내를 제공한다. 기존 parser·Apply/Cancel·no-op/history·선택/session/generation 보호·alpha와 숨은 스타일·계보/타이밍을 유지한다. ProjectStore·renderer·schema·entitlement·공개 게이트 변경은 없다.

**승인된 색역 정책·진단 이력.** SP-5C-05의 실제 선택은 Display P3였고 extended-sRGB (-0.4899446368, 0.9771744609, -0.2887670100)이 엄격한 범위 검사에서 거부됐다. 미세 부동소수점 경계 오차가 아닌 의미 있는 색역 차이다. SP-5C-06 소유자 승인에 따라 성공한 extended-sRGB 변환의 유한 성분을 채널별 [0,1] clipping 후 최근접 8-bit 정수로 양자화한다. 이는 perceptual gamut compression이나 원래 P3 외관 보존이 아니다. 변환 실패·NaN·Infinity·불완전 성분은 거부하며 숫자 RGB 검증은 그대로다. 임시 DEBUG 로그 코드는 제거했지만 SP-5C-05 로그는 보존한다.

**기존 실행 증거.** SP-5C-01·SP-5C-03·SP-5C-06 증분 Debug 빌드 exit 0, 각 작업의 strict 서명 PASS 기록을 유지한다. SP-5C-06 회귀는 검사 소스 optional-chaining 구문 오류로 실행되지 않았다. SP-5C-07은 새 고유 검사 파일의 공백 두 곳만 수정하여 compiler/executable exit 0, **248/248 PASS**였다. 기록된 초록→(0,249,0), 원색·정수 왕복·clipping·경계·비유한 거부·draft/alpha/숨은 속성을 검사했다. nil 성분 검사는 실제 시스템 변환 실패의 재현이 아니며 전체 store/history·네이티브 패널 통합 검사도 아니다. 기존 증거는 `app/selftest-work/sp5c01-20261113/`, `sp5c03-20261113/`, `sp5c05-20261113/`, `sp5c06-20261113/`, `sp5c07-20261113/`에 보존하며 이번 작업에서 재실행하지 않았다.

**소유자 관찰·현재 저장 상태.** SP-5C-03M에서 두 섹션 제목·화살표·빈 공간의 단일 토글과 draft 유지/Cancel을 확인했다. 초기 초록 거부 뒤 승인 매핑으로 수정했고 SP-5C-08에서 이전 P3 초록이 오류 없이 RGB (0,249,0)·swatch에 반영되며 Apply 전 Preview 유지, Cancel·Apply·한 단계 Undo/Redo, 자막 선택 후 늦은 패널 이벤트 무영향, 헤더 토글·draft 유지가 소유자 PASS였다. E의 현재 메모리 숨은 속성/ID는 직접 확인하지 못해 당시 전체 결과는 PARTIAL, 지속성은 DEFERRED다.

SP-5C-09 저장 검사에서 `app/selftest-work/sp5a06-owner-manual-20261112/fixture-sp5b03m-20261112-01.ontheframe`의 RGB는 **(0,255,0)**, alpha 192·좌표 (320,600)–(1600,600)·높이 400·두께 3.125·mirrored/analog·분석 설정·Spectrum ID/계보·미디어 참조·형식 8은 유지됐다. 현재 SHA-256은 `0eed2cebb6326351bd70dd7e7c3f878b368c3c31096adb1bae37e8061d93c6ca`이며 이전 파랑 파일 `efa3ec5e07f87d556986ca2264109b71bd790a654c4df76499b55dc268849d68`과 다르다. 소유자는 이후 직접 저장·앱 종료했음을 SP-5C-11 지시문에서 확인했다. 이 확인은 (0,249,0) 관찰과 (0,255,0) 저장값 차이의 원인을 설명하지 않는다. 현재 메모리 상태 검증으로 확대하지 않으며 해당 hidden-field 검증은 미완료다. 보호 baseline `508281c62011a9f2205db8be61979ff046bb61b1dd3012454b0601d3192fbed2`와 이전 지속성 파일 `66e047b485cbccbf37cc56ecc123c64fd78fad213d64fa30b6924332502beef8`, 원본 fixture 해시는 유지됐다.

**다음 세션·미해결.** 먼저 정확한 3파일 manifest의 별도 소유자 커밋/게시 승인을 받아 체크포인트를 게시한다. 다음 개발 영역은 제안으로 Spectrum 반응 강도/Audio Analysis 설계 검토이며, 기존 모델·Preview/내부 export 일관성 요구를 먼저 확인하고 구현은 별도 승인한다. 저장 RGB 차이, 현재 메모리 hidden-field 확인, 모든 패널 수명·프로젝트 교체 경로, 좁은 폭·Tab/접근성·Dark/Light 전체 수동 검증은 남아 있다. 전체 Preview/export·물리 화면/오디오 parity 미검증, 공개 Spectrum export 게이트 유지, Release 준비 미승인, SP-4B 시작 공백 108.33 ms/첫 관측→이미지 약 172.31 ms 등 기존 한계를 유지한다. Stage 5나 공개 export 완료가 아니다. 로컬 진단·소유자 파일·시험 프로젝트/미디어·빌드·raw evidence는 게시에서 제외하고 보존한다.

**SP-5B-06 · Native Spectrum ColorPicker / 3파일 체크포인트 승인 준비.** SP-5B-03은 ContentView.swift만 확장하여 기존 숫자 RGB 옆에 SwiftUI ColorPicker(supportsOpacity: false)를 추가했다. 숫자→색은 명시적 sRGB의 R/G/B ÷255, 색→숫자는 extended sRGB 변환·유한성/0–1 검사 뒤 sRGB에서 가장 가까운 8-bit 정수로 양자화한다. 변환 실패·색역 밖 값은 안내 후 거부하고 임의 clamp하지 않는다. 유효한 숫자 triplet은 swatch에 반영하며 빈 값·무효 문자열은 덮어쓰지 않고 마지막 유효 swatch와 비활성 picker를 유지한다. picker는 RGB draft만 변경하고 기존 Apply/Cancel·no-op·한 단계 history·Preview 무효화를 사용한다. alpha와 위치/높이/두께/방향/모드/분석 설정은 보존한다. 선택 ID/revision·session·generation·기존 스타일·편집 가능 상태와 View 활성 여부로 이전 binding 이벤트를 거른다. renderer·형식·entitlement·공개 export 게이트 변경은 없다.

**기존 자동 실행 — SP-5B-03.** Xcode 27.2 증분 Debug 빌드 exit 0·strict signing PASS, 제품 변환 함수와 draft 추출 집중 검사 **232 PASS**, compiler/check exit 0이다. RGB 정수 왕복·반올림·색역 밖 거부·무효 숫자 보존·alpha/숨은 속성 보존을 검사했다. 관측 자원 한도 위반·중지 signal은 없었다. 기록은 `app/selftest-work/sp5b03-20261112/`에 보존한다. 이 검사는 전체 ProjectStore/SwiftUI 패널 통합 검사나 모든 변환 실패·비유한 색 입력의 검증이 아니며, 기존 62/62와 별도 결과다. 이번 문서 작업에서는 빌드·서명 검사·테스트를 재실행하지 않았다.

**소유자 관찰 + 저장 파일 검사 — SP-5B-03M A–K PASS.** 원색 빨강/초록/파랑 선택 시 정확한 RGB·swatch 동기화, 숫자 (40,180,220)의 청록 swatch 반영, 빈 값/256 보존·picker/Apply 비활성·Preview 무변경, Cancel의 원래 (255,80,80) 복원, Apply의 파랑 Preview/dirty 반영, 한 번씩의 Undo/Redo에 따른 정확한 RGB·swatch·Preview·dirty 복원을 소유자가 확인했다. 패널은 SLOW 자막 선택 후에도 남았지만 초록 선택 이벤트가 자막·Preview·SP RGB를 바꾸지 않았다. 이 stale 이벤트 수동 범위는 Spectrum→자막 선택 전환이며 프로젝트 교체 등 모든 수명 경로를 뜻하지 않는다.

소유자 별도 승인으로 새 `app/selftest-work/sp5a06-owner-manual-20261112/fixture-sp5b03m-20261112-01.ontheframe`만 저장·닫기·재열기했다. RGB (0,0,255)·swatch·파랑 Preview·영상/소리 유지, 누락 경고 없음·dirty 해제를 소유자가 확인했다. 저장 파일 검사에서 RGB 외 전체 Spectrum 값이 기준과 일치했다: alpha 192, 좌표 (320,600)–(1600,600), 높이 400, 두께 3.125, mirrored/analog, 분석 설정·Spectrum ID·source lineage·미디어 ID/참조·형식 8 유지. 새 파일 SHA-256은 `efa3ec5e07f87d556986ca2264109b71bd790a654c4df76499b55dc268849d68`이다. 이전 지속성 파일 `66e047b485cbccbf37cc56ecc123c64fd78fad213d64fa30b6924332502beef8`와 보호 baseline `508281c62011a9f2205db8be61979ff046bb61b1dd3012454b0601d3192fbed2`, 원본/미디어는 보존됐다.

**한계·다음 승인.** 전체 패널 수명·프로젝트 교체·모든 실패 색 변환과 전체 ProjectStore 경계 자동 검증은 남아 있다. 전체 Preview/export·물리 화면/오디오 parity 미검증, 공개 Spectrum export 게이트 유지, Release 준비 미승인, SP-4B 시작 공백 미해결이다. Stage 5 전체 완료가 아니다. 후보는 ContentView.swift·ROADMAP.md·HANDOFF.md 3개이며 진단·소유자 파일·시험 프로젝트/미디어·빌드·raw evidence는 제외한다. 이번 작업은 문서 두 개만 수정하고 staging·commit·push하지 않는다. 아래 SP-5B-04 승인 대기는 당시 기록이며 두께/방향/모드 체크포인트는 `4ec6cb8`로 게시됐다. SP-5A/SP-4B와 기존 검증 범위는 그대로 보존한다.

**SP-5B-04 · 두께·방향·모드 체크포인트 / 커밋 승인 준비.** 기존 SpectrumStyleDraft·Apply/Cancel·guarded setter를 확장했다. 두께는 기존 thicknessMilli의 0.5–64 px inclusive이며 소수점 이하 최대 3자리의 정확한 milli 변환·왕복을 지원한다. 비숫자·NaN/Infinity·범위 밖·초과 정밀도·overflow는 clamp 없이 거부한다. 방향은 above/mirrored/below, 모드는 digital/analog의 기존 enum과 명시적 Picker tag를 사용한다. 방향은 시작→끝 기준선의 수직 방향이며 항상 화면 위·아래를 뜻하지 않는다. 선택/session/generation·작업 제한, no-op·Cancel·한 Apply/Undo 거래, dirty-state·Preview 무효화·저장 표현·계보/타이밍을 유지한다. 위치·높이·RGB와 숨은 alpha·분석 설정을 보존하며 renderer·형식·entitlement·공개 export 게이트는 바꾸지 않았다.

**기존 자동 실행 — SP-5B-02.** Xcode 27.2 matching SDK·기존 APFS DerivedData·단일 작업 Debug 빌드 exit 0, strict signing PASS, 집중 SwiftPM **7/7 PASS**·exit 0이다. 두께 0.5/3.125/64 × 세 방향 × 두 모드의 18조합에서 모델·no-op·한 단계 Undo/Redo·형식 8 저장 복원·다른 속성/계보 보존을 검사했고, 무효 두께와 세 속성의 요청 무효화도 포함했다. 관측 자원 위반은 없었다. 당시 빌드 종료의 ibtoold 잔존 기록은 유지하며 종료시켰다고 주장하지 않는다. 증거는 `app/selftest-work/sp5b02-20261112/`에 보존한다. 이번 문서 작업에서 빌드·서명 검사·테스트를 재실행하지 않았다.

**소유자 관찰 — SP-5B-02M/RESUME.** A–I·K PASS: 컨트롤 표시, 최소/소수/최대 두께 변화, 0.499·64.001·3.1234·abc 거부와 Cancel 복원, 세 방향 차이, digital 막대/analog 연결선, 묶음 draft Cancel, 한 Apply·Undo·Redo로 세 속성/Preview 동시 복원, 재생 중 Apply 즉시 정지·갱신 및 안정 후 이전 스타일 잔상 없음을 확인했다. 재개 작업은 저장 금지였으므로 J는 당시 NOT TESTED / DEFERRED였고 baseline 파일 해시도 유지됐다. 이는 자동 검사가 아닌 소유자 보고다.

**별도 지속성 — SP-5B-02P PASS.** 승인 후 현재 두께 6 편집을 소유자가 같은 폴더의 새 `app/selftest-work/sp5a06-owner-manual-20261112/fixture-sp5b02p-20261112-01.ontheframe`에 다른 이름으로 저장했다. 새 파일에서 3.125 px·mirrored·analog를 함께 적용하고 그 파일만 저장·닫기·재열기하여 값·Preview·영상/소리 유지, 누락 경고 없음·dirty 표시 해제를 확인했다. 저장 파일 검사에서도 thicknessMilli=3125, sides=mirrored, mode=analog, 높이 400·alpha 192·좌표 (320,600)–(1600,600)·RGB (255,80,80)·분석 설정·형식 8 보존을 확인했다. 프로젝트 UUID `0F3F7EFB-0FB0-4141-A049-F3BD438D9492`, Spectrum ID `A987C93B-3615-4C7F-A68B-9C555773A0A6`, sourceKey `699350C6-A1D1-4E9E-8EC3-CA62D73AE839`와 미디어 ID/참조는 유지됐다. 새 파일 SHA-256은 `66e047b485cbccbf37cc56ecc123c64fd78fad213d64fa30b6924332502beef8`, 보호 baseline `fixture.ontheframe`은 `508281c62011a9f2205db8be61979ff046bb61b1dd3012454b0601d3192fbed2`로 유지됐다. 원본·미디어·역사 증거도 보존했다. 별도 J PASS를 이전 no-save 세션의 실행으로 소급하지 않는다.

**남은 한계·후속 승인.** 새 두께 문자열 parser, 전체 ProjectStore 경계의 숨은 속성 거부·stale selection/project 요청에 대한 새 자동 실행 검증은 남아 있다. 엔진 검사와 소유자 관찰이 그 전체 경계를 독립 계측하지는 않는다. 전체 Preview/export·물리 화면/오디오 parity 미검증, 공개 Spectrum export 게이트 유지, Release 준비 미승인, SP-4B 시작 공백 미해결이다. 이전 baseline 높이 350→400 저장 변경 원인은 미확정이며 400은 승인된 재개 기준이다. Stage 5 전체나 Spectrum export 완료가 아니다. 후보는 제품/테스트 네 파일과 두 문서이며 로컬 진단·소유자 파일·시험 프로젝트/미디어·빌드·raw evidence는 제외한다. 이번 작업은 문서만 수정하고 staging·commit·push하지 않는다. 아래 SP-5A-11 승인 대기는 당시 기록이고 해당 체크포인트는 `db4390e`로 게시됐다.

**SP-5A-11 · Spectrum 모양 편집 체크포인트 / 소유자 커밋 승인 준비.** SP-5A-10의 제한된 소스·증거 검토는 READY FOR CHECKPOINT PREPARATION이다. 후보는 제품 Swift 2개·엔진 테스트 2개·ROADMAP/HANDOFF 총 6개다. 구현은 미커밋이며 staging·commit·push는 별도 소유자 승인 대상이다. 이 작업에서는 두 문서만 수정하고 빌드·앱 실행·테스트를 재수행하지 않았다. 아래 SP-4B-21 게시 승인 대기 문구는 당시 기록이며, 해당 체크포인트는 이후 `9a7216f`로 게시되었다.

**구현 범위 — 개별 숫자 입력란 8개.** 선택한 기존 Spectrum 클립의 startX·startY·endX·endY·maxHeight·red·green·blue를 편집한다(7개가 아니라 8개). 좌표·높이는 소수점 이하 최대 3자리 px를 기존 milli-unit에 정확히 변환한다. 좌표 ±10,000 px, 최대 높이 0–1080 px, 기준선 길이 1 px 이상, RGB 정수 0–255를 검사하며 유한하지 않은 값·잘못된 숫자·범위 밖 값을 조용히 clamp하지 않는다. alpha·thickness·mode·sides·bands·주파수 범위·window·offset·floor dB는 이 UI에서 편집하지 않고 보존한다.

입력은 로컬 draft이며 Apply 전 프로젝트를 바꾸지 않는다. Cancel은 현재 스타일로 draft만 복원한다. setter는 선택 ID·선택 revision·프로젝트 session·generation·원래 스타일과 기존 alert/gesture/import/relink/export 제한을 확인한다. 유효한 변경 Apply 한 번은 기존 commit/history를 통한 Undo 거래 한 번이고, no-op Apply·Cancel은 history/dirty 상태를 변경하지 않는다. 기존 dirty-state·저장/복원·pause-for-edit·Preview 무효화 경로를 재사용한다. sourceKey·소리 계보·타이밍과 숨은 스타일을 보존하며 기존 형식 8·모델·renderer를 사용한다. renderer 수학·entitlement·공개 export 게이트는 변경하지 않았다.

**기존 자동 실행 증거 — SP-5A-05.** 실제 parser/setter와 선택 observer를 추출한 진단 assertions **62/62 PASS**, syntax/compiler/assertions exit 0, 집중 SwiftPM 엔진 테스트 **6/6 PASS**·exit 0이다. Xcode 27.2와 일치하는 macOS SDK를 명시하고 충돌하는 상속 SDKROOT는 해당 프로세스에서만 제거했다. PID/시작 신원 기반 자원 관측에서 승인 임계값 위반은 관측되지 않았다. 성공 검증 작업 중 제품 구현은 바뀌지 않았다. 진단은 실제 엔진 Timeline/EditHistory를 쓰지만 ProjectStore 주변 commit/invalidation에는 test double을 사용하므로 전체 store·UI 통합 검증으로 확대하지 않는다. 기존 로그는 `app/selftest-work/sp5a05-20261112/`에 보존하며 이번 문서 작업에서 새 테스트는 실행하지 않았다.

**소유자 관찰 — SP-5A-08/09, 자동 테스트와 별도.** 별도 시험 복사본의 video/WAV를 소유자가 정상 선택창에서 재연결했고 저장·재열기 후 영상·소리가 유지됐다. A–K 수동 확인 PASS: 기존 Spectrum 선택·8개 입력란 표시, 기준선 양끝/폭 변경, 최대 높이 변경, RGB 적용, Cancel 복원·Preview 유지, Apply의 Preview 변경, 한 단계 Undo/Redo, 저장·재열기 스타일/미디어 유지, 무효 입력 거부, 선택 변경 후 오래된 draft 제거, 재생 중 Apply 즉시 일시정지·Preview 갱신이다. 위치는 (192,600)–(1728,600)에서 (320,600)–(1600,600), 높이는 420→300→350, RGB는 (255,195,50)→(255,80,80)으로 확인했다. 이는 해당 시험 조건의 소유자 보고이며 전체 물리적 화면/오디오 parity 수락이 아니다.

**한계·보존 상태.** F 관찰 전부터 문서 수정 표시가 존재했다. 무효 입력의 내부 history는 독립 계측하지 않았고 stale draft 수동 검증은 선택 변경 경로였다. 전체 Preview/export parity·물리적 display/audio parity는 미검증, 공개 spectrum export는 계속 게이트 뒤, Release 준비는 승인되지 않았다. 기존 SP-4B 시작 모델 공백 108.33 ms·첫 관측→첫 이미지 약 172.31 ms와 기타 아래 Preview 한계는 미해결이다. 시험 복사본의 저장된 높이는 **350**, 마지막 소유자 보고의 미저장 앱 높이는 **400**이며 현재 앱 메모리 상태는 알 수 없다. 이번 작업에서 시험 프로젝트를 저장하거나 변경하지 않았다.

**진단 제외 — SP-5A-10 검토 결정.** `app/diagnostics/spectrum-style-edit-check.py`는 고정 로컬 toolchain/SDK 경로, 기존 엔진 빌드 산출물 의존, 소스 문자열 추출의 취약성과 제한된 이식성 때문에 untracked 로컬 진단으로 보존하고 체크포인트에서 제외한다. 삭제·수정·staging하지 않으며 기존 62/62 실행 증거는 유효한 역사 기록으로 유지한다. 소유자 파일·시험 프로젝트·미디어·빌드·raw evidence도 게시 대상이 아니다.

**SP-4B-21 · 문서 정리 / 소유자 게시 승인 대기.** SP-4B-20 읽기 전용 검토는 **READY FOR OWNER COMMIT APPROVAL**로 판정했다. 후보는 Swift 6개·Python 런처 1개·문서 2개 총 9개이며, staging·commit·push에는 별도 명시적 소유자 승인이 필요하다. SP-4B-21에서는 HANDOFF/ROADMAP만 갱신하고 빌드·앱 실행·시험을 재수행하지 않았다.

**기존 SP-4B-17 실행 증거.** Xcode 27.2 / macOS arm64 증분 Debug 빌드 exit 0, strict 서명 PASS, 기존 Sandbox entitlements 유지, 시작 프레임 선택 회귀 **17/17 PASS**. 회귀 직접 자식의 종료 자격·identity 확인 후 SIGTERM과 exit −15를 검증했다. 연속 검사는 선택 대기 180초 만료였으나, 소유자는 당시 선택창이 보였다고 확인했다. 이 결과는 이번 문서 작업에서 재현한 시험이 아니다.

**기존 SP-4B-19 — 내부 진단 capture·transport INTEGRATION PASS.** 소유자가 원본 fixture 폴더를 직접 선택했고 `scopeStarted=true`, 프로젝트 열기와 실제 읽기가 성공했다. 프로젝트 UUID `0F3F7EFB-0FB0-4141-A049-F3BD438D9492`, session/generation 1/2, 미디어 12초·종료 frame 360·경과 12.265초·728행이다. 관측된 PTS/source/64-band/image identity/geometry 불일치는 0이며 자막 전환은 미디어 시각 4.009937초·8.009949초다. 단일 OTFContinuous v1 PASS record는 result 408,619 bytes, trace 209,562 bytes·4,405 events이고 UUID·길이·SHA-256·EOF 검증을 통과했으며 trace truncation은 없다. 원본 네 해시·과거 증거는 보존됐다. 관측자·출력 정리는 `ownedResourcesReleased=true`; 획득한 폴더 scope는 최종 해시 검사·전송 뒤 defer로 해제하는 구조다. 개별 scope-stop 호출을 별도 계측한 결과로 확대하지 않는다. 종료 자격·시작 identity 재확인 후 직접 자식에 SIGTERM을 보내 exit −15를 회수했으며 잔존 직접 자식은 없었다.

**미해결 Preview 한계.** 역사적 시작 모델 레이어 공백 108.33 ms와 신규 첫 관측→첫 이미지 약 172.31 ms는 시간 정의가 같다고 가정하지 않는다. ready-empty 34행(ready 결과의 이미지 없음), no-selected-frame 12행, waiting 3행, 종료 경계 자막 관측 2행을 보존한다. 원인을 확정하지 않았으며 모델 관측은 물리 화면·오디오 수락이 아니다. 전체 Preview 시각 품질 PASS·무공백·전체 Preview/export parity·Release 준비를 주장하지 않는다. 공개 이미지·스펙트럼 export 활성화는 계속 게이트 뒤에 있다. **OWNER MANUAL ACCEPTANCE: DEFERRED — NOT PASS.**

**현재 Debug 계약·제한.** 전용 런처가 직접 자식에 socket FD와 run UUID를 상속한다. 소유자는 NSOpenPanel에서 원본 `app/selftest-work/sp4a01/color` 폴더 자체를 선택해야 한다. selection 신호는 실제 패널 가시성보다 앞설 수 있으므로 소유자 관측과 구분한다. PID·PPID·UID·실행 경로·시작 identity 및 종료 자격을 확인하고, 실패·timeout에서는 bounded wait·잔존 상태를 기록하며 자동 재시도하지 않는다. 현재 경로 검사는 고정 fixture 위치·승인 관리 루트를 전제로 하므로 범용 이식성을 주장하지 않는다. 빌드에는 기존 내부 APFS `$HOME/Library/Developer/ON-THE-FRAME/DerivedData-SP4B`와 Xcode 27.2의 process-local `DEVELOPER_DIR`을 사용한다. 전역 xcode-select는 변경하지 않는다. 새 실행은 별도 승인·자원 게이트를 따른다.

현재 호출 형식(이번 작업에서는 미실행): `python3 app/scripts/continuous-preview-check.py APP FIXTURE --output FRESH_DIR`; 독립 회귀는 `python3 app/scripts/continuous-preview-check.py APP --regression --output FRESH_DIR`. APP는 검증한 signed Debug 앱, FIXTURE는 원본 고정 폴더, FRESH_DIR은 승인 관리 루트 안에 미리 마련한 비어 있는 소유자 소유 고유 증거 디렉터리다. 호스트가 배타적으로 증거를 쓰며 역사적 결과·trace·실패 로그·앱·미디어를 덮어쓰거나 삭제하지 않는다. OTFContinuous v1 결과→trace 순서·bounded 길이·해시·EOF 계약을 유지한다.

기존 증거(저장소 기준·Git 게시 제외): `app/selftest-work/sp4b17-20261112/`의 build-result·regression/outcome, `app/selftest-work/sp4b19-20261112/integration/`의 header·report·trace·outcome·analysis. SP-4B-19 report SHA-256 `31d3ae5edd2dc49d6ba0ef2dd9c80fb94473a7551f6481fc0ebd875cfeb8962b`, trace SHA-256 `6390462dcdf03e72f979dc213e11a9001ba28df9b6e644b75bc9136ffc3a6ca6`. 다음은 최종 9개 파일 manifest에 대한 별도 소유자 게시 승인이다. 아래 SP-4B-16 및 이전 상태·검증 계획은 각 작업 당시 이력이며 현재 실행 예시·다음 지시를 대신하지 않는다.

**SP-4B-16 당시 기록 · PATCH READY — RUNTIME DEFERRED.** 연속 Debug 검사는 자식 앱의 소유자 조작 폴더 선택 후 선택 URL과 획득한 scope를 최종 해시 확인까지 유지한다. 고정 fixture 경로·해시 및 descriptor 기준 읽기 검사를 추가했다. OTFContinuous v1 결과/trace는 유지하고 stderr의 제한된 단계 메시지로 시작·선택·재생·전송 시간을 구분한다. Python 런처는 PPID/UID를 분리하고 모든 종료 경로에서 직접 자식을 제한 시간 기다리며 잔존 상태를 보고한다. `--regression`은 기존 17개 선택 검사를 새로 작성하지 않고 직접 자식에서 실행하고 호스트의 고유 폴더에 결과를 쓴다. Swift Debug/default 구문·Python AST·diff와 소유권 경로를 정적으로 검토했다. 빌드·앱 실행·새 17/17 판정은 없으며 SP-4B-14의 signed 앱·권한 실패 증거는 보존했다. 당시 계획했던 실행의 후속 결과는 위 현재 요약을 따른다. 시작 모델 공백 108.33 ms와 OWNER MANUAL DEFERRED — NOT PASS는 유지한다.

**SP-4B-09 · SIMPLIFICATION PATCH READY.** Debug 연속 관측은 staging 파일과 rename 게시를 제거하고 전용 런처가 상속한 소켓으로 결과·trace를 한 번 전달한다. 런처는 디스크에 증거를 쓰지 않는다. Swift/Python 구문과 diff를 확인했다. 앱 빌드·실행은 보류했다. 과거 12초 관측의 108.33 ms 시작 모델 공백과 실제 화면 수동 판정은 미해결이다.

**SP-4B-08 · BLOCKED.** 실패 정리의 삭제는 제거됐으나 JSON 쓰기와 최종 rename은 staging 이름을 다시 해석한다. 첫 쓰기 후 이 이름이 심볼릭 링크로 교체되면 다른 디렉터리에 trace를 만들 수 있고, 게시 직전 소스가 교체되면 빈 목적지에 교체 객체를 게시할 수 있다. 캐시 삭제 전 소스 검토에서 중지했다. 빌드와 A–J·E1–E4는 미실행이며 게시 감사는 보류한다.

**SP-4B-07 · PATCH READY — TESTS DEFERRED.** SP-4B-06에서 발견한 연속 진단의 실패 정리에서 JSON 삭제와 staging 디렉터리 삭제를 모두 제거했다. 배타적 게시 실패 시 stderr에 실행 UUID와 FAIL을 기록한다. staging을 만든 경우 생성 당시 이름을 가능한 잔여 위치로 보고하고 그대로 보존한다. Debug·기본 조건 Swift 구문 및 diff 검사를 수행했다. 타입 검사와 실행 검증은 보류했다. 이전 시작 계약 17/17 및 12초 관측의 108.33 ms 모델 공백은 기존 결과다.

**SP-4B-06 · BLOCKED.** 연속 진단의 실패 정리는 생성한 파일의 URL만 기억한다. 게시 전 같은 경로의 항목이 교체되면 다른 항목을 재귀 삭제할 수 있다. 경로 교체 시 소유권이 불확실한 임시 항목을 보존하도록 수정하고 재감사해야 한다. 소스 검토에서 중지하여 캐시 삭제·빌드·A–J 실행은 없었다.

**2026-11-08 · SP-4B-05 — PATCH READY — TESTS DEFERRED.** SP-4B-04의 두 게시 차단 경로를 Debug 소스에서 수정했다. 연속 진단은 지정 폴더의 기존 결과·trace 충돌을 거부하고 같은 실행 UUID의 결과를 새 `continuous-evidence/`에 배타적 rename으로 게시한다. 시작 계약 단독 검사는 앱 종료를 런처에 맡기며 결과 쓰기 실패를 stderr에 JSON으로 남긴다. Swift 구문 검사와 diff 검사를 마쳤다. 빌드 시작 여유가 부족해 타입 검사와 A–J 실행은 보류했다. 기존 12초 관측과 17/17 결과는 수정 전 기록이며 시작 모델 공백 108.33 ms와 실제 화면 판정은 미해결이다.

**SP-4B-04 · 게시 보류.** SP-4A-24 정지 프레임 비교를 게시했고, SP-4B-01은 12초 연속 재생을 관측했으며 SP-4B-03 선택 계약은 17/17 통과했다. 연속 진단의 기존 trace 덮어쓰기와 단독 검사의 세션 소유권 확인 없는 종료 요청을 수정해야 한다. 시작 모델 공백 108.33 ms, 실제 화면·오디오 제시, Preview/내보내기 전체 색상 동등성, Release 앱 전체 검증, native finishWriting 정지 복구, 장시간 스펙트럼 내보내기, 실제 sandbox 접근 철회, 공개 스펙트럼 내보내기 활성화는 미해결이다. 소유자 수동 판정은 DEFERRED — NOT PASS.

**2026-11-07 · SP-4B-03 — FRAME SELECTION CONTRACT PASS.** Debug 단일 회귀 검사 17/17 통과. SP-4B-01에서 관측한 시작 구간의 스펙트럼 모델 공백 108.33 ms는 남아 있다. 오프라인 결정적 내보내기와 별도로, 다음 제품 검토에서 실제 디스플레이의 시작 구간을 확인한다. 소유자 수동 판정은 DEFERRED — NOT PASS.

**2026-11-07 · SP-4A-22 — HARNESS VALIDATION PASS.** SP-4A-21 수정본의 증분 Debug 빌드와 A–J 검증을 마쳤다. 119→120과 원본 15개 정지 프레임을 다시 통과했다. 다음 단계는 여섯 후보 파일의 게시 전 재감사다. [시험 기록과 범위](diagnostics/SP-4A-10-STILL-FRAME-PARITY.md).

**2026-11-07 · SP-4A-21 — PATCH READY — TESTS DEFERRED.** Debug 하네스의 교체 관찰자 설치와 result.json 검증을 수정했다. 빌드 시작 여유 부족으로 새 패치의 실행 검증과 게시 판정은 보류한다. [수정과 검증 계획](diagnostics/SP-4A-10-STILL-FRAME-PARITY.md).

**2026-11-07 · SP-4A-20 — 게시 보류.** SP-4A-19의 소유 출력 정리, 필수 래스터 실패 판정, 15/15 회귀 기록을 재확인했다. 교체 시험에서 새 세션의 관찰자 슬롯을 덮어쓸 수 있는 경로와 기준 JSON 형식 오류 시 강제 캐스팅 종료가 남았다. [상세 근거](diagnostics/SP-4A-10-STILL-FRAME-PARITY.md).

**2026-11-07 · SP-4A-19 — HARNESS SAFETY PASS.** 동일 생성 fixture의 Debug 하네스 소유권·실패 판정 A–H, 119→120 및 전체 15/15 회귀를 확인했다. [범위와 한계](diagnostics/SP-4A-10-STILL-FRAME-PARITY.md).

**2026-11-07 · SP-4A-18 — 게시 보류.** Stage 4 정지 프레임 검증 SP-4A-16·17에서 동일 fixture의 119→120 전환과 15/15 정지 프레임, 독립 DFT 및 짧은 실행의 RSS 표본 기준을 확인했다. 프로젝트 교체 시 공유 저장소를 정리하는 종료 경로가 남았다. [결과와 게시 차단 사유](diagnostics/SP-4A-10-STILL-FRAME-PARITY.md).

**2026-11-06 · SP-4A-10 — PARTIAL.** 동일 SP-4A-01 프로젝트용 Debug 정지 프레임 parity 하네스 초안을 추가했다. 원본4개 SHA는 일치하지만 격리 Debug 빌드가 scratch 여유 중지선에 도달해 exit−15로 중단됐다. 새 하네스 컴파일·앱 실행·15개 프레임 검증은 NOT RUN. 기존 export/Preview 결과를 새 parity PASS로 사용하지 않는다. 공개 gate/schema/finalization 불변, OWNER MANUAL DEFERRED — NOT PASS. [범위·중단 증거·다음 단계](diagnostics/SP-4A-10-STILL-FRAME-PARITY.md).

> **상태: 제안(Proposed).** 아래 단계 구성과 순서는 사용자 승인 전의 제안이다([DECISIONS.md](DECISIONS.md) P-001). 일정은 정하지 않았다. 각 단계의 완료 기준도 제안이며, DR- 항목은 소유자 미승인 파생 요구사항이다([PRODUCT.md](PRODUCT.md) §6).
>
> 소유자 확인 방향(2026-10-09): 개인용으로 시작해 성공 시 상업 배포(D-011, D-012), 최대 3시간·4K 지원 목표(D-015, D-016, 미입증), 초기 구현에 라이선스 인프라 제외(D-017). 이 방향 확인은 이 로드맵(P-001)의 승인이 아니다.

## S. 현재 상태 체크리스트 (정본, 2026-10-11)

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

이 절이 작업·상태 목록의 정본이다. 다른 문서의 요약은 이 절을 가리킨다. 아래 1–7절의 단계 구성·완료 기준은 여전히 제안(P-001)이며, 이 체크리스트에 적은 소유자 결정이 그 단계 구성 전체나 완료 기준을 승인하지 않는다. 짧은 인계 요약은 [HANDOFF.md](HANDOFF.md).

**표시:** ✅ 적은 범위 안에서 완료 · ⏳ 일부 구현·조사했지만 해결되지 않음 · ➡️ 시작하지 않음(결정 대기 포함). ⏳는 지금 에이전트가 작업 중이라는 뜻이 아니다.

**출처 표시:** [R] 원 brief 요구사항([PRODUCT.md](PRODUCT.md) §5) · [D] 확정 결정([DECISIONS.md](DECISIONS.md) §1) · [A] 작업 승인(§2.1) · [구현] 코드·커밋으로 확인한 사실 · [제안] 미승인 제안(P-, 리뷰어 권고 포함) · [선택] 첫 릴리스 요구사항이 아닌 후보 · [조건부] 개인 사용 성공 뒤에만.

**기준:** 자막 작업은 브랜치 `feature/subtitles`(첫 자막 기능 로컬 커밋 `04d4b58`(엔진)·`c36923e`(앱)·`81fda71`(조사 시험)·문서 커밋, 푸시하지 않음). 이전 기준 `backup/2026-10-11-editor-work`(`51cef3c`), `main`은 `44943ea` 그대로. 프로젝트 형식: `main`·이전 브랜치 5(형식 1–4 읽기, D-023), `feature/subtitles` 6(자막, 자막이 없으면 5로 씀, D-035). 검증 경계: 자동 검사는 이 Mac 한 대·짧은 생성 fixture, 소유자 확인은 소유자가 보고한 정성 관찰이며 둘을 섞지 않는다.

**2026-11-06 · SP-3C2-21 — PUBLICATION READY (감사·게시 준비, 미커밋).** SP-3C2-20의 네 Swift 파일과 ROADMAP/HANDOFF 전체 변경을 published HEAD `d2e1e7c2ed61d07913e41d5a69feb8b7dbea0f54`에 대조했다. branch `feature/subtitles`, 로컬 upstream·실제 원격도 같은 값이고 main/원격 HEAD는 `44943eadabdf5a37d5242d614e7279813126dfde`다. 감사 범위의 중대한 정확성·데이터 안전 차단 결함은 발견하지 않았다. **AUTOMATED PASS / OWNER MANUAL DEFERRED — NOT PASS.** Stage 3C-2 전체 또는 전체 Release 앱의 통과가 아니다.

- **코드/소스 안전:** 기존 재생 중 AVPlayerItem의 numeric·epoch 0·범위 내 시각과 선택 활성 계보를 사용한다. 영상이 없는 경우 `firstVideoFrame = Int.max`는 모든 요청에 계보 필터를 적용하는 경계값이며 시계·길이 값이 아니다. 가짜 영상/carrier·독립 시계·duration 정책·schema·export 변경은 없다. 첫 영상부터 기존 확인된 출력 시각 경로를 유지한다. 프로젝트 갱신은 session revision을 올리고 요청/보관 결과를 무효화하며, 취소된 요청도 종료 전달까지 8개 슬롯에 포함한다. 보관 8개/16 MiB, lookahead 2프레임과 원본 identity/읽기 검증을 유지한다. Debug 주입은 `.itemMissing`이고 구성된 playbackTimeline이 없는 합성 검사에만 허용된다. 실제 미디어 오류를 주입값으로 바꾸지 않으며, 지연 뒤 epoch/revision 검사를 다시 한다.
- **증거 재사용과 대응:** 아래 SP-3C2-20 수치는 모두 이전 실행이다. `final-fingerprints.json`의 당시 여섯 파일·서명 앱 구성 파일·프로젝트 fixture 해시가 감사 시작 시 모두 일치했고 strict 서명도 확인했다. 최종 controller 검사와 앞선 동일 제품 소스의 pure-audio/호환 회귀를 구별했다. 이번에는 저장 로그·TSV 판정, 해시·서명·소스·문서 검사를 수행했으며 기능 테스트·앱 실행·엔진 실행·빌드는 하지 않았다. 이후 이 두 문서만 감사 기록으로 갱신했으므로 SP-3C2-20의 문서 지문은 과거 기록이며 게시 지문은 SP-3C2-21 최종 매니페스트를 따른다.
- **증거 경계:** signed-app 검사는 창 표시 상태·검정 NSView 배경 속성·영상 트랙 부재·스펙트럼 CALayer 내용과 계산 결과의 동일성을 확인한 자동 단언이다. 화면 전체 픽셀 readback이나 물리적 scan-out·스피커 청취 수락으로 확대하지 않는다. PCM 768,000바이트 일치, 원본 프레임 매핑, 동일 알고리즘의 FFT 대역 비교, 엔진 회귀와 소유자 관찰은 별개다. 편집 fixture는 리플 보호 규칙을 유지한 채 오버레이를 제거하고 편집 후 복원했으며, 왼쪽 `frame+10`·오른쪽 `frame+30`, 170..<180 조각 공백을 검사했다. 변경 전/중간 실패와 기존 경계 빈 표본·약한 재개 깜빡임·원인 미확인 이미지 레이어 실패는 보존한다.
- **게시/자원:** 후보는 네 Swift 파일과 ROADMAP/HANDOFF 총 6개, 모두 일반 파일·Git mode 100644이며 정확한 전체 SHA-256·목적은 SP-3C2-21 최종 보고에 기록한다. 무관한 추적 변경·바이너리·개인 경로/자격 증명 패턴·schema 변경 없음. index는 계속 비어 있으며 기존 미추적 파일 4개와 복구 참조를 보존한다. `du -skx` 재측정은 app 9,413,852 + experiments 1,683,992 + 전용 개발 출력 7,005,508 = 18,103,352 KiB(약17.26/20 GiB, 여유 약2.74 GiB; 중첩 mount 중복 제외). 캐시·앱·미디어·프로젝트·raw 로그·APFS 이미지는 보존하고 게시에서 제외한다. staging/commit/push·제품 기능/소유자 데이터 변경·공개 이미지 활성화 없음. 남은 통합·이미지 공백/꼬리·export·Release·장기/물리적 지연 제한과 다음 개발 제안은 아래 SP-3C2-20 기록 그대로다.

**2026-11-06 · SP-3C2-20 — PURE AUDIO PREVIEW PASS (자동 검증, 미커밋).** 영상·이미지 클립이 없는 30 fps·12초 선택 WAV 프로젝트의 연속 스펙트럼 프리뷰를 지원했다. **OWNER MANUAL DEFERRED — NOT PASS.** 기준 HEAD/upstream/live remote는 `d2e1e7c2ed61d07913e41d5a69feb8b7dbea0f54`, main은 `44943eadabdf5a37d5242d614e7279813126dfde`다. 아래 과거 체크포인트의 오디오 전용 미지원 표시는 당시 상태다.

- **변경 전 확인:** 보존된 signed 앱에서 오디오 전용 프로젝트 열기·AVPlayer 진행·34개 자막/탐색/재시작 행은 정상이었지만 재생 스펙트럼 프레임은 없었다. 기존 planner는 비어 있는 영상 트랙을 제거하고 앱은 videoComposition을 연결하지 않는다. 원래 검정 NSView 배경을 사용하며 새 영상·carrier·독립 시계나 프로젝트 길이 정책이 필요하지 않았다. 컴포지션 0–4초 PCM 768,000바이트가 WAV 원본 1–5초와 일치했다(스피커 음향 측정은 아님).
- **구현:** 기존 AVPlayerItem 유효 시각 fallback의 영상 존재 제한을 제거했다. 영상이 없으면 전체 구간에서 각 스펙트럼의 활성 선택 계보를 검사한다. 영상 복귀 시 확인된 출력 프레임 경로, 내부 이미지 제외, 원본 identity/읽기 검사, epoch/revision/serial, 취소·stale 보호, 요청 8개·결과 8개·16 MiB 상한을 유지한다. 제품 composition·duration·export·schema 변경 없음.
- **이번 실행 증거:** `app/selftest-work/sp3c220/`의 final-audio-2에서 signed Debug **37/37**: 영상 트랙/합성 없음·검정 배경·10개 표본의 모든 FFT 대역/레이어 내용 일치·2/9초 정지·10→3→11초 탐색·재개·종료/재시작·선택 해제·교체, 분할/트림/이동 후 추가 두 표본과 선택 계보 공백. 원본 읽기와 명시적 매핑을 별도로 계산하지만 FFT 알고리즘은 같은 구현이다. 자막 34/34, missing-lineage fixture의 자막 34행과 무관한 오디오 재생 중 spectrumFrame -1 확인. 실제 화면 scan-out이나 물리적 소리/화면 지연 측정은 아니다.
- **호환 회귀:** 최종 signed 컨트롤러 92/92(오디오 전용 합성 fixture의 캐시·취소·stale 보호 포함). 같은 제품 소스의 signed 앱에서 영상 구간 7/7, 선행 37/37·픽셀 9/9, 공백 46/46·픽셀 9/9, 꼬리 23/23, 영상 전용 19/19, 정지 오버레이 58/58. 집중 엔진은 기존 유효 바이너리로 이번에 재실행: SpectrumModelTests 12 + SpectrumFrameCoordinatorTests 13 + SpectrumSchedulerTests 14 = Debug/Release 각각 39/39, 이미지 프리뷰 Debug 2/2, 종료 코드 모두 0. 엔진 source/test 변경 없음, broad Release/prototype/WMO 컴파일 없음.
- **중간 실패 보존:** 테스트 초기화 컴파일 오류를 수정했다. 동일 박자 FFT가 달라야 한다는 잘못된 단언을 서로 다른 박자 표본으로 고쳤다. 편집 fixture의 최초 리플 트림은 걸쳐 있는 오버레이 보호 규칙으로 거부됐다. fixture에서 오버레이를 제거하고 편집 후 선택 스펙트럼을 복원해 검사했으며 제품 편집 규칙은 변경하지 않았다. 오디오 전용→영상 합성 fixture 전환에서 세션 초기화를 빠뜨린 검사 오류도 수정해 컨트롤러 92/92를 재확인했다. 실패 로그와 앞선 앱/fixture는 보존한다.
- **산출물/안전:** 새 빌드는 단일 job·2 GiB 상한 내부 APFS sparse volume에 격리했다. 최종 관리 할당량 app 9,413,848 KiB + experiments 1,683,992 KiB + 전용 개발 출력 7,005,508 KiB = 18,103,348 KiB(약 17.26 GiB), 20 GiB 중 약 2.74 GiB 여유. 기존 증거/앱·미추적 파일 4개·복구 참조 유지. index 비어 있음, staging/commit/push·소유자 데이터 변경·공개 이미지 활성화 없음. `git diff --check`와 문서 링크 검사 통과. 최종 소스/앱/fixture 지문은 제외된 증거 폴더의 `final-fingerprints.json`에 기록한다.
- **한계/다음:** 내부 이미지 프리뷰 공백·꼬리, Stage 3C-2 통합 수락, spectrum MP4 export, 전체 Release prototype 컴파일, 장시간 timing/drop-rate 및 물리적 A/V 지연은 남는다. 과거 공백/꼬리 경계 빈 표본, 재개 깜빡임과 간헐 이미지 레이어 문제도 미해결이다. 전체 Stage 3C-2 완료가 아니다. 다음 제안은 별도 지시로 내부 이미지 프리뷰의 선택 오디오 공백·꼬리 범위를 검토하는 것이다. 공개 이미지 게이트는 유지한다.

**2026-11-06 · SP-3C2-18 — PUBLICATION READY (게시 준비, 미커밋).** SP-3C2-16의 첫 영상 전 선택 오디오 스펙트럼을 소스·보존 증거로 감사했다. 기준은 `feature/subtitles` HEAD/로컬 upstream/실제 원격 `3990f2804ce0cc59cee254b46c1b5a373badddd8`, main/원격 HEAD `44943eadabdf5a37d5242d614e7279813126dfde`이며 lead-in 범위의 중대한 차단 결함은 발견하지 않았다. 아래 과거 체크포인트는 당시 상태다.

- **AUTOMATED PASS / OWNER MANUAL DEFERRED.** 소유자가 이번 선행 구간의 수동 수락을 명시적으로 유예하고 자동 검증 우선 감사를 승인했다. 0–4초 검정 배경의 선택 WAV 스펙트럼, 4초 첫 영상 복귀, 소스 프레임·FFT 대조, 정지·탐색·재개·종료·재시작과 집중 Debug/Release 회귀는 자동 증거다. 소유자 육안·청취 PASS가 아니다.
- **소스 감사.** `PlaybackSpectrumController.swift`는 실제 재생 중인 항목의 유효한 CMTime(30 fps, epoch 0, 범위 내)을 사용하며 첫 영상부터 요청/표시 영상 프레임 일치 경로로 돌아간다. 선행 구간은 보이는 스펙트럼의 선택 계보가 활성일 때만 허용하고 항목별 요청도 같은 계보로 제한한다. 기존 원본 identity/읽기 검증과 프로젝트 접근 소유권, epoch/revision/serial 취소·오래된 결과 차단, 요청 8개·결과 8개·16 MiB·미리 읽기 2프레임 상한을 유지한다. 독립 재생 시계·다른 오디오 분석·스키마 변경은 없다. `OnTheFrameApp.swift`는 검사 진입점, `PreviewSelfTest.swift`는 선행/공백/꼬리 fixture 분기, `SpectrumPlaybackSelfTest.swift`는 경계·무관한 계보·다중 소스 검사를 추가했다. 영상·자막 경로와 내부 이미지 제외 조건은 유지된다.
- **재사용 증거(새 기능 테스트 아님).** `app/selftest-work/sp3c216-4hzXoY/`의 SP-3C2-16 기록: signed Debug 선행 37/37, 선행 영상 픽셀 9/9, 영상 구간 7/7, 내부 공백 46/46·픽셀 9/9, 꼬리 23/23, 영상 전용 19/19, 자막 경계 34/34, 컨트롤러 89/89, 정지 오버레이 58/58. 엔진 `SpectrumModelTests` 12 + `SpectrumFrameCoordinatorTests` 13 + `SpectrumSchedulerTests` 14 = Debug/집중 Release 각각 39/39, `ProductImagePreviewTests` Debug 2/2, 당시 종료 코드 모두 0. 엔진은 당시 기존 바이너리로 실행했으며 이번에도 새 빌드 증거로 바꾸지 않는다.
- **최종 소스/fixture 대응.** 구현 보고와 signed/final build 로그, 현재 네 파일 및 검사 본문을 대조했다. 최종 빌드는 수정된 두 self-test 파일을 재컴파일했고 최종 lead/gap/tail/controller 결과를 남겼다. 다른 회귀는 앞선 signed 빌드 결과를 재사용한다(최종 변경은 해당 fixture/검사 보정이며 제품 timing 구현은 동일). 엔진 소스/시험은 변경되지 않았다. final-lead fixture는 영상 120..<360, WAV 0..<360·sourceIn 30·선택 sourceKey 일치다. 9개 FFT 표본은 별도 원본 읽기와 명시적 +30 매핑을 사용하지만 동일 FFT 구현을 쓰므로 독립 FFT 알고리즘 검증은 아니다. PCM 768,000바이트는 원본 1–5초와 일치했고 4.001019초에 첫 영상 원본 프레임 0을 확인했다. 이번 감사는 저장 로그 판정 재실행·fixture 대조·strict 서명 확인·정적 검사만 수행했으며 앱/엔진 기능 실행이나 재빌드는 하지 않았다.
- **OWNER ACCEPTED PREVIOUS SLICES.** 영상 재생 구간(SP-3C2-05), 마지막 영상 뒤 오디오 꼬리(SP-3C2-09), 영상 사이 공백(SP-3C2-13)의 기존 소유자 수락을 유지한다. 선행 구간에 확대 적용하지 않는다.
- **STILL INCOMPLETE.** 순수 오디오 프로젝트, 내부 이미지 프리뷰 공백·꼬리, Stage 3C-2 통합 수락, 스펙트럼 MP4 내보내기, 전체 Release prototype 컴파일, 장시간 타이밍·누락률 검증, 물리적 소리·화면 지연 측정은 남아 있다. Stage 3C-2 전체 완료가 아니다. 공백 4.006695초 빈 레이어→4.010255초 프레임 120, 꼬리 8.003941초 빈 표본, 6초 재개 시 소유자가 수용한 약한 깜빡임과 이미지 원본 복귀 직후 과거 간헐 레이어 실패는 원인 미확인 상태로 보존한다.
- **게시 범위/안전.** 후보는 위 네 Swift 파일과 `docs/ROADMAP.md`, `docs/HANDOFF.md` 총 6개, 모두 Git mode `100644`다. 정확한 전체 파일 SHA-256은 SP-3C2-18 최종 보고의 매니페스트에 고정한다. index는 비어 있고 기존 미추적 `.DS_Store` 3개와 `.claude/settings.json`, 복구 참조·생성 프로젝트·미디어·앱·로그를 보존했다. 개인 경로/자격 증명 패턴·바이너리·무관한 변경 검사를 수행하며 생성 증거는 게시하지 않는다. 관리 할당량은 `du -skx` 기준 app 9,139,928 KiB + experiments 1,683,992 KiB + 전용 개발 출력 6,562,112 KiB = 17,386,032 KiB(16.58 GiB), 20 GiB 이하(중첩 APFS mount 중복 계산 제외). 새 컴파일·정리·staging·commit·push·소유자 데이터 수정·export 구현·공개 이미지 활성화 없음.
- **다음 개발 제안(별도 지시 필요).** 순수 오디오 프로젝트의 프리뷰 구성·종료/재시작 계약을 먼저 확인하고 선택 소스 스펙트럼 지원을 별도 한정 slice로 진행한다. 선행 구간 owner 수락은 유예 상태로 남긴다.

**2026-11-04 · SP-3C2-14.** 선택 오디오의 연속 스펙트럼 프리뷰는 영상 재생 구간(SP-3C2-05), 마지막 영상 뒤 오디오 꼬리(SP-3C2-09), 영상 사이 공백과 다음 영상으로의 복귀(SP-3C2-13)에서 각각 소유자 수동 확인을 마쳤다.

- **소유자 관찰(SP-3C2-13).** 0–4초 영상 A, 4–8초 검정, 8–12초 영상 B에서 선택한 WAV의 박자에 맞춰 막대가 움직였다. 4초·8초에 자막이 바뀌었고, 보통 속도로 4초 경계를 지날 때 눈에 띄는 끊김이나 8초에 남은 이전 영상은 보이지 않았다. 6초 정지·재개 때 소리와 막대가 함께 멎고 재개됐다. 재개 순간 약간 깜빡인 느낌은 소유자가 수용했으며 원인은 미확인이다. 9초 → 5초 → 2초 → 10초 탐색에서 각 위치의 영상·자막·막대를 확인했고, 12초 종료 후 처음부터 다시 재생됐다.
- **자동 관찰(SP-3C2-12).** 공백에서는 유효한 재생 항목 시각으로 선택 소스의 프레임을 구하고 다음 영상 시작부터 다시 영상 출력 시각을 확인한다. 4.006695초에는 막대 레이어가 비었고 4.010255초에는 올바른 프레임 120이 보였다. 8.002645초에 영상 B의 첫 픽셀을 확인했다. 3.9초·11.9초는 원본 WAV가 무음이고 모든 FFT 대역이 0이어서 막대가 없었다. 서명 Debug 공백 46/46, 픽셀 9/9, 자막 34/34, 꼬리 23/23, 영상 전용 19/19, 컨트롤러 85/85, 정지 오버레이 58/58, 집중 스펙트럼 Debug·Release 각각 39/39, 이미지 프리뷰 엔진 2/2. 이번 감사에서는 기존 결과를 대조했다.
- **SP-3C2-14 당시 남은 범위.** 순수 오디오 프로젝트, 첫 영상 전의 선택 오디오, 내부 이미지 프리뷰의 공백·꼬리, 스펙트럼 MP4 내보내기는 미지원이다. Stage 3C-2 전체 통합 검증, 장시간 타이밍·누락률, 물리적 오디오·화면 지연 정량 측정이 남아 있고 전체 Release 프로토타입 컴파일은 차단 상태다.

**2026-11-04 · SP-3C2-10.** 영상 프레임이 확인되는 구간(SP-3C2-05)과 마지막 영상 뒤로 선택한 오디오가 이어지는 구간(SP-3C2-09)은 구현과 소유자 시청·청취 확인을 마쳤다. Stage 3C-2는 부분 완료다.

- **소유자 관찰(SP-3C2-09).** 생성한 12초 프로젝트에서 0·4·8초에 느린·빠른·중간 박자 자막과 막대가 바뀌었다. 8초 영상 종료 경계에서 보통 속도로 볼 때 깜빡임을 보지 못했다. 9초 부근에서 정지하자 소리와 막대가 멎었고 재개하자 함께 움직였다. 11초 → 3초 → 11초 탐색 뒤에도 자막이 해당 위치에 맞았고 11초에서 재생하자 선택한 rhythm.wav의 중간 박자와 막대가 함께 이어졌다. 12초 끝에서 재생이 멎고 마지막 자막이 남았으며 재생을 누르자 처음부터 다시 시작했다.
- **자동 증거(SP-3C2-08).** 서명 앱 꼬리 23/23, 자막 경계 30/30, 컨트롤러 82/82, 정지 오버레이 58/58, 영상 프리뷰 19/19, 집중 스펙트럼 엔진 Debug·Release 각각 39/39, 이미지 프리뷰 엔진 2/2. 경계 검사에서 8.003941초에 막대가 없는 표본이 한 번 있었고 별도 WAV 대조 검사에서 8.016871초에 프레임 240을 확인했다. SP-3C2-10은 기존 결과를 감사했다.
- **SP-3C2-10 당시 남은 범위.** 순수 오디오 프로젝트, 영상 클립 사이 공백, 내부 이미지 프리뷰의 오디오 꼬리, 스펙트럼 MP4 내보내기는 미지원이다. 전체 Release prototype 컴파일은 차단돼 있고 물리적 소리·화면 지연 정량 측정과 장시간 타이밍·누락률 검증은 남아 있다.

**2026-11-04 · 스펙트럼 Stage 3C-2 첫 범위 완료 (SP-3C2-06).** 영상 출력 프레임을 확인할 수 있는 구간에서 선택한 오디오 계보의 연속 스펙트럼 프리뷰를 구현했다. SP-3C2-05에서 소유자가 12초 생성 WAV의 느린·빠른·중간 박자와 막대 움직임, 4초·8초 자막 전환, 정확한 6초 정지와 약 2초 뒤로 탐색 후 재개, 끝 표시와 재시작을 확인했다. 약 2초로 처음 탐색했을 때 도착 시각은 미확인이었고, 정확히 2초로 재검사해 느린 박자를 확인했다.

- **구현과 회귀.** AVPlayer 항목의 영상 출력 시각에 맞춰 기존 분석기를 사용한다. SP-3C2-03에서 두 번째·세 번째 자막이 사라졌던 문제는 영상 출력을 연결하거나 제거할 때 같은 항목의 자막 동기 레이어를 다시 바인딩해 수정했다. SP-3C2-04의 서명 앱에서 스펙트럼 켬·끔·영상 전용 각각 30/30, 컨트롤러 77/77, 정지 오버레이 58/58, 영상 프리뷰 19/19를 확인했다. 이전 집중 Release 스펙트럼은 59/59, Debug·집중 Release 자막 엔진은 각각 19/19였다.
- **실패 이력.** 초기 컨트롤러 13건 실패는 합성 검사와 실제 소스 검증을 분리해 복구했다. 이미지 fixture 경로를 바로잡아 이미지 프리뷰 2/2를 확인했다. 데이터 볼륨 컴파일 캐시가 관리 예산을 넘긴 뒤 승인된 37 GiB 캐시만 제거하고 내부 APFS 격리 전략으로 전환했다. 이미지 원본 복귀 직후 플레이어 레이어 검사 1회 실패 원인은 미해결이며 이전 단독 재검사는 71/71이었다.
- **SP-3C2-06 당시 남은 범위.** 오디오 전용 구간, 영상 끝 뒤 오디오 꼬리, 전체 Release prototype 컴파일, 장시간 타이밍·프레임 누락률, 물리적 오디오·화면 지연 정량 측정, Stage 4 스펙트럼 MP4 내보내기는 미완료다. 아래 날짜별 기록은 각 체크포인트 당시의 상태다.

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

**2026-10-27 IMG-1A 격리 실험:** 실행·측정 종료, **REVISE / 제품 채택 불가**. 1초 ProRes 4444 캐시의 alpha 보존·30fps/3분 출력 시간은 확인했지만 공통 sRGB 품질 기준 미달, portrait 오른쪽 경계 1픽셀 assertion 실패, 생산 visibility culler는 투명 상단 아래 레인을 제거함. 기존 export 회귀 3/3 PASS. [실험 증거](diagnostics/IMG1A-STATIC-IMAGE-CACHE.md). 이미지 import·모델·형식 9·생산 렌더링 변경 없음, IMG-1·3C-2 미착수. 소유자 후속 결정 대기.

**2026-10-27 3C-1 퇴출 복구 최종:** **READY WITH DOCUMENTED LIMITATIONS / 구현 완료 후보**. 기존 completed/eviction blocker를 원본에서 실행 재현(57개 중 4 FAIL), 복구 제거 mutation도 검출(77개 중 6 FAIL), 정상 복원 소스 **77/77 PASS**. current 승격 시 한 번 복구·nil/실패 안정성·8 pending/8 retained/16 MiB·명시적 budget failure, 기존 회귀와 Debug/Release 통과. [SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.18.1. 3C-2/연속 표시 미착수·Stage 3C 전체 미완료, commit/push 없음. 아래는 이전 시점 기록이다.

**2026-10-27 Stage 3C-1 기반:** `8d33512` 위에서 playback video-output timing adapter·current/+2 bounded controller 구현(미커밋). pending 8·retained 8/16 MiB, cancelled terminal까지 슬롯 유지, epoch/revision/프레임 결과 거부·seek/pause/view/project 무효화. 자동 display link와 연속 표시 없음. 새 결정적/real-WAV 검사 48/48, paused 58/58·수명 25/25·레인 98/98·자막 56/56·preview 5+14·engine 39 PASS, Debug/Release 성공 — 3C-1 구현 완료 후보(한계 포함). [SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.18. audio-only·video tail은 unknown, 3C-2 UI 통합·실제 표시 timing 검증 남음, Stage 3C 전체 미완료. 아래 3B-1 미착수 표시는 당시 기록이다.

**2026-10-27 최종 owner 검증·체크포인트:** **READY WITH DOCUMENTED LIMITATIONS**(3B-1 한정). 소유자 실제 Mac 보고로 19/20/30/99/100/119/120, Delete/Undo/Redo, 빠른 seek, 고유 Desktop Save As 후 앱 재실행·정확한 파일 재열기, 프로젝트 전환·복귀, 앱 생성 D-S8 fixture의 46/47/62/63 PASS를 기록했다. 자동 증거는 기존 overlay 58/58·수명 25/25·레인 98/98·자막 56/56·preview 5+16·엔진 39·Debug/Release 성공을 재사용했으며 이번 재실행은 없다. CLI D-S8 sandbox 접근 실패·앱 생성 성공을 함께 보존한다. 수동 relink 미확인, Play→Pause/한 프레임 차이·OpenFlow 13/15·Debug crash/CUA 도구 실패 이력·4K 성능 한계 유지. [SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.17. 3C 미착수, Stage 3 통합·소유자 검증 뒤 독립 Codex 리뷰 계획 유지. 아래는 이전 시점 기록이다.

**2026-10-27 소유자 확인·안전 검증 최신:** 소유자 보고로 19/20 출현 경계, 30의 영상/spectrum/자막 층 순서, high 변경 후 low 유지가 부분 확인됨(특정 Delete/Undo로 확대하지 않음). 실제 TA 샘플 120개·video [0,120)/project 180 → frame 120은 정상 검정 tail, 큰 적·녹 무늬는 source 내장 질감으로 확인. 추가 overlay 58/58·수명 25/25 및 Debug/Release 성공. 이전 98/56/preview·OpenFlow 증거는 이번 재실행 아님. 3B-1 정지 프레임 구현 체크포인트 후보, 나머지 owner 전환/relink/rapid seek/Save As·D-S8 수동 확인 대기. [SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.16. 3B 전체/Stage 3 완료 아님, 3C 미착수.

**직전 정지 overlay continuation 기록(2026-10-27):** ⏳ 3B-1 정지 spectrum 층 연결·확정 seek identity·stale/teardown 보호 구현(미커밋). focused 54/54, 수명 25/25·레인 98/98·영상 프리뷰(내부 5+프레임 16)·자막 시간 창 56/56, Debug·Release 빌드 성공. 일반 Play→Pause 뒤에는 확인 frame이 없어 숨기고 다음 명시적 seek에서 표시한다. 기존 one-frame pause 한계는 그대로, 소유자 수동 PASS 대기. 실화면 읽기 CUA timeout으로 에이전트 화면 정성 확인도 미완료(앱 충돌 증거 없음), 고유 수동 프로젝트 준비됨. 현재 구조·검증·한계·수동 절차는 [SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.15. 3B 전체·3단계 전체 완료 아님.

**직전 수명 부분 기록(2026-10-27):** HEAD·로컬 upstream `5a09bc6`, main `44943ea`. ⏳ 3B-1 중 coordinator 수명 관리만 부분 구현(커밋 안 함). 후보 검증 중 기존 접근/분석 유지 → 교체 확정 때 분석 무효화 후 옛 접근 해제 → 후보 접근 인계 → 현재 media update. 수명 검사 25/25·관련 엔진 39/39 PASS. 실제 정지 spectrum 화면·프레임/seek/view identity 연결은 남아 있으며 3B-1 완료가 아니다. Debug·Release 빌드 성공, 기존 스펙트럼 레인 검사 98/98 PASS. 기존 OpenFlow의 두 실패는 변경 전 HEAD에서도 동일 재현(원인 미확정). 기존 앱 회귀 실패와 빌드 결과·증거는 [SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.14. 아래 과거 기록은 당시 상태다.

### S.1 기획·정책 결정

- ✅ 제품 정의·결정 기록·로드맵·환경 문서 작성(0단계 문서). [D] 제품 방향 D-011~D-017.
- ➡️ 로드맵 단계 구성과 각 완료 기준 승인(P-001, 제안 그대로).
- ➡️ 기술 스택(O-02)·최소 macOS·CPU(O-01). 현재 구현은 Swift + AVFoundation, 배포 대상 macOS 15(잠정, M1 선택)이며 P-003·P-004 승인이 아니다.
- ➡️ 입출력 포맷·해상도·프레임레이트·HDR 정책(O-03, O-04), 성능 기준(O-09), 프리뷰·내보내기 일치 판정 기준(O-11), UI 언어(O-07), 접근성(O-10)은 잔여 질문이다. Spectrum의 승인된 모드·소스·계보·정수 편집과 남은 defaults/FX 질문은 [현행 결정 amendment](DECISIONS.md#2026-11-17-doc-align-01-현행-방향과-문서-정렬)로 구분한다. 고급 전환은 유보한다.
- ✅ 프로젝트 파일 포맷(O-06 → D-023과 후속 승인): `.ontheframe` 버전 있는 JSON, 자막·효과·계보·이미지·반응 강도의 후속 형식5–10 기록이 있다. [앱 persistence와 raw codec 표](PRODUCT.md#현행-프로젝트-형식과-기능-경계)를 따르며 새로운 형식을 도입한 문서 변경이 아니다.
- [D] 지원 목표: 최대 3시간 프로젝트(D-015)와 4K 편집·내보내기(D-016)는 받아들인 **지원 목표**이며 입증된 능력이 아니다. 선택 확장 후보가 아니다. 검증(§S.2의 E3) 전에는 지원을 주장하지 않는다.

### S.2 기술 검증 실험 (실험 코드, 제품 코드 아님)

- ✅ E1 FHD 통합(A-001, A-002): 시험한 Mac의 10초 FHD에 한함. 높은 부하의 프리뷰 프레임 누락은 미해결 후속(§S.6).
- ⏳ E2 짧은 4K(A-003): 헤드리스 검사 통과, 소유자 화면 정성 통과. 사용자 정의 합성기의 원본 프레임 불일치가 해결되지 않아 **미완료**([experiments/e2-4k/README.md](../experiments/e2-4k/README.md)).
- ✅ E3-1 10분 FHD(A-004): 시험한 Mac의 첫 실행에 한함. 프리뷰 관찰기에 오지 않은 고유 프레임 9개는 원인 미확인.
- ➡️ E3-2(FHD 60분) · E3-3(4K 10분) · E3-4(4K 60분) · E3-5(FHD 3시간, 저장·다시 열기 포함) · E3-6(4K 3시간 복합): 각각 별도 승인 필요. 단계 계획은 [EXPERIMENT-PLAN.md](EXPERIMENT-PLAN.md) §7 그대로.
- 실험의 자막·스펙트럼 렌더링은 실험 기록일 뿐이며 편집기 기능이 아니다.

### S.3 편집 기반 (단계 2) — 전체 ⏳ (R-01의 이미지 가져오기 미충족)

자세한 동작·검증은 [app/README.md](../app/README.md) 각 절.

- ✅ M1(A-005~A-009, `80e84b6`): 영상 가져오기·배치·선택·분할·트림·이동·삭제·실행 취소·프리뷰·내보내기, 닫기·종료 경고. 자동 검증 + 소유자 최종 정성 확인. M1 당시 한계(프로젝트 저장 없음, 영상 트랙 1개 등)는 그 뒤 작업으로 바뀌었다(app/README §9는 M1 당시 기록).
- ⏳ 입력 호환(A-010, `439248e`): 29.97·25·23.976·59.94 고정·가변 프레임레이트, 출력 FHD 30 fps. 실제 29.97 영상은 소유자 정성 통과. 자동 프리뷰 경로 프레임 0 불일치 미해결.
- ✅ 가져오기·내보내기 진행 카드(A-011, `439248e`): 자동 검증, 모양은 소유자 시각 승인. 취소·Finder·키보드 동작은 소유자 미보고.
- ✅ 영상·원본 소리 레인, 연결·해제, 레인 이름, 창 배치(A-012, D-021, D-022, `ef82928`).
- ✅ 프로젝트 저장·열기·최근 목록·재연결(A-013, D-023, `44943ea`). 저장·다시 열기 소유자 정성 확인.
- ✅ 여러 레인과 소리 파일 가져오기·레인 음소거·음량(A-014, D-024), 영상 클립 크기·위치(A-015, D-025), 소유자 보고 편집 수정·여러 오디오 레인 내보내기 믹스, 변형 끌기·패널 재배치(형식 4), 소리 클립 음량·음소거·페이드(D-026, 형식 5) — `cc2724c`(작업 백업)·`8b01322`(체크포인트). 소리 클립 음량·페이드는 소유자 정성 확인.
  - ⏳ 실제 MP3 파일 검증: 이 Mac에서 MP3를 만들 수 없어 생성 fixture 검증이 없다.
- ✅ 열기·가져오기 멈춤 회귀 수정과 가져오기 전체 진행 막대(`cc2724c`, `8b01322`): 소유자 정성 확인(빨리 열림·빨리 가져옴·진행 막대). 자동 측정 아님.
- ✅ 체크포인트 전 리뷰 결함 수정(`8b01322`).
- ✅ 프로젝트 열기 ↔ 저장하지 않은 변경 확인 흐름(`9d14a9f`): 소유자가 처음 보고한 저장·열기 증상이 해결되었다고 정성 보고. 실제 저장 패널 확인 뒤 열기 경로는 자동 검사하지 않았다(모의 결과만).
- ✅ 타임라인 클립 복사·붙여넣기(`51cef3c`, R-02): 단일 선택 + 연결된 짝, 앱 안 클립보드. 소유자 정성 보고 네 가지(재생 헤드에 연결 쌍 붙여넣기, 실행 취소·다시 실행, 같은 위치 반복 붙여넣기가 겹치지 않는 맞는 레인 사용, 텍스트 칸 복사·붙여넣기). 엔진 전체 테스트는 통과가 아니다(§S.6).
- ⏳ 이미지 가져오기와 배치(R-01): **gated Debug import·명시적 배치·편집·Preview·내부 Export는 한정 구현·검증됐지만 공개 Release workflow 완료는 아니다.** Format9 도입과 후속 Format10·고해상도/P3 경계는 [현행 표](#현행-기능과-검증-경계)를 따른다. CP-08 당시 native-panel/창 문제와 뒤 WINDOW·CP-14F 등의 보정·수락은 날짜별 이력으로 구분하며 전체 workflow 수락으로 일반화하지 않는다.
- 단계 2의 제안 완료 기준을 현재 Release 지원 완료로 선언하지 않는다. 제한된 이미지 구현과 남은 공개·전체 workflow 검증을 별도로 추적한다.

### S.4 소유자 승인 순서 (D-028, D-029)와 그 뒤

아래 번호와 긴 진행 문장은 D-028 이후의 날짜별 도입 이력이다. 당시 미구현·수락 대기를 현재 미구현 목록으로 읽지 않는다. 2026-11-17의 구현·노출·검증·게시 상태와 후속 계획은 [현행 표](#현행-기능과-검증-경계)를 따른다.

1. ✅ 타임라인 클립 복사·붙여넣기(§S.3).
2. ✅ 단축키 목록 정리와 V·C 도구 전환(D-027, D-030, 2026-10-11 커밋, [app/README.md](../app/README.md) §27). 자동: `tool-test` 32개(합성 이벤트)·관련 회귀·엔진 분할 테스트 통과(엔진 전체는 통과로 확인되지 않음). 소유자 수동 확인 다섯 가지 통과(소유자 보고: 툴바·가위 커서, 안내선, 연결 쌍 자르기·실행 취소, V 동작, 실제 한국어 입력 소스·텍스트 칸). 범위는 선택·자르기 도구이며, 더 넓은 도구·단축키는 각 기능과 함께 넣는다(D-027). 흔히 쓰는 기본 단축키를 대응 기능에 쓰고, 사용자에게 보이는 이름·도움말은 ON THE FRAME의 기능과 키로 설명한다(비교 상표 없이, 완전 호환 주장 없음). 각 도구의 정확한 동작은 그 작업에서 정한다.
   - ⏳ 안정화 체크포인트(D-029): V·C 뒤, 자막 전. 우선 네 항목 CP-01·CP-02·CP-03·CP-04는 해결(2026-10-12, §S.6). 자막 전 기준은 D-033: CP-08 해결(✅), 엔진 실패 진단·정정(✅, D-034, 엔진 전체 한 번 통과). D-033 자막 전 최소 기준은 게시한 변경으로 채워졌다(엔진 전체 한 번: 89개, 86개 통과, 선택 실행 진단 3개 건너뜀, 실패 0, exit 0). 반복 통과는 확인하지 않았고, 안정화 전체 완료는 아니다. 그 밖의 CP·DOC·검증 빈틈은 열려 있다.
3. ⏳ 자막(R-20, R-21)과 T 도구. 자막의 프리뷰·내보내기 일치(R-30) 포함. 설계 검토 제안(2026-10-12, P-013, 소유자 미승인): [SUBTITLE-DESIGN.md](SUBTITLE-DESIGN.md) — 단계 S1(사용자 정의 합성기 동등성)~S6, CP-07·CP-10~CP-13 배정. S1 조사(2026-10-12, 브랜치 `feature/subtitles`, 커밋하지 않음, 설계 §14): 실험 합성기가 섞인 fps·여러 레인·빈틈에서 기본과 비트 단위로 같고 회전·격자·경계도 맞았지만, 소수 픽셀 위치의 레이어 경계 그리기가 달라 동등은 성립하지 않았다(다음 한정 조사 S1b 제안). 앱은 기본 합성기 그대로. S1b(같은 날, 설계 §15): 경계는 경험 규칙(화소 가운데가 원본 [0, 크기 − 0.25) 안) 보정으로 측정한 60개 가장자리가 모두 맞음. 새 프로세스 첫 재생 12회의 표시 프레임이 모두 맞음. 실제 취소 경로 검사 완료. 크기 조절 보간 필터(세부 PSNR 약 28–29 dB)와 SD·HD 섞인 원본의 출력 색 공간 선택은 여전히 달라 동등 미성립 → 겉모습 차이를 받아들일지 소유자 결정. 엔진 전체 exit 0(101개, 94개 통과, 건너뜀 7, 실패 0). S1b 재검토(2026-10-21, 설계 §16): 경계 규칙이 배율·회전 20경우에서 맞음. 밝기 보간은 같고(최대 2), 남은 차이는 색 세부의 색차(미해결)와 사용자 정의 합성기 경로의 프리뷰 재생 시작 프레임 하나 빠짐(E2 조건 9/9, 원본 오류 0). 동등 미성립 → 겉모습 차이 수용 여부 소유자 결정. 엔진 전체 exit 0(104개, 95개 통과, 건너뜀 9, 실패 0). 첫 자막 기능(2026-10-22, 소유자 지시, 커밋하지 않음, 설계 §42·§43, [app/README.md](../app/README.md) §35): 모델·형식 6·T 도구·글 입력·모양·타임라인 편집·동기 층 프리뷰·자막 있는 내보내기만 구조 R. 자동 검사 통과(`subtitle-test` 24개, 엔진 자막 테스트). 프리뷰 화면 보임·재생 중 시각·IME 실제 입력은 소유자 관찰 남음 → 완료 아님. 소유자 정정(D-036, 설계 §44): 글 작업을 프리뷰 위로 옮김(T 누름 = 그 자리 만들기·쓰기, V 고르기·끌기·두 번 눌러 고치기, 타임라인 누름으로 만들지 않음), [app/README.md](../app/README.md) §36. 즉시 만들기·빈 자막·끌기 부드러움·색 고르개(D-037·D-038, 설계 §45, [app/README.md](../app/README.md) §37). 색 팔레트 20색·색 조정 세션(D-039, 설계 §46, §38). 소유자 일반 확인(2026-10-23, 최근 자막 동작 의도대로 — 항목별 통과 아님). 체크포인트(설계 §47, [app/README.md](../app/README.md) §39): 소유자 수동 확인(저장 다시 열기·내보낸 MP4 겉모습·소리 포함), 최종 리뷰 결함 넷 고침, 로컬 커밋·게시(`e0d83dd`). 자막 효과 외곽선·그림자·배경(D-040, 설계 §48, §40): 소유자 수동 확인(겉모습·저장 다시 열기·내보낸 MP4), 체크포인트 검토 고침(§48.5). 다음: 오디오 스펙트럼(D-028 순서, 아래 4).
4. ⏳ 오디오 스펙트럼(R-10~R-12). 모양·소스 세부는 O-05·O-12 결정 필요. 설계·시제품·SP-0 Debug 실험은 [SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §9·§10(관문 G-P 부분 확인, 멈춤·표시 단계 닫음 §10.19). 프리뷰 통합은 2026-10-25 소유자 결정으로 진행한다(멈춘 뒤 간헐 한 프레임 어긋남은 받아들인 한계로 추적, G-P 부분 확인 그대로, 멈춤 뒤 정밀 탐색·미루는 멈춤 미채택). SP-0 (3) 엔진 분석·일정 부품과 기본 시험(2026-10-24~25, §11·§11.1) — 앱·프리뷰·내보내기·저장 형식 연결 없음, 사용자 기능 아님. 엔진 수준 내보내기 점검(2026-10-25, §12 — 시험 대상 안의 따로 둔 구조 R 경로, 생성 fixture, 인코딩 2조합·기하 6조합)과 한 색 그리기 부품(엔진 package API, §13). 제품 내보내기·프리뷰 연결 없음. 기본 모양 값은 잠정(D-S5), 두 색·부드러움은 SP-2(D-S6). D-S8 승인(2026-10-25: 겹침 경고·내보내기 거부). SP-1A 1단계(2026-10-25, §15): 엔진 스펙트럼 모델·소리 계보·형식 8·판정·편집과 안전 장치 — 앱 UI·프리뷰·내보내기 그리기는 2–4단계, 사용자 기능 아님. P-S1 (나) 승인·구현(2026-10-25, §15.1 — 자동 검증 통과, 소유자 손 조작 확인 남음): 소리 자르기는 늘 계보, 계보가 있으면 형식 8(이전 앱이 열지 못함 — 알림 UX는 따로 결정), 이전 조각 추측 묶기 없음. 1단계 체크포인트 커밋 `024703f`(처음 로컬 커밋 — 게시본 `bc174dd`, 같은 트리·작성자 메타데이터만 다름). 2A 타임라인 스펙트럼 레인 표시(2026-10-25, §15.2 — 자동 검증 통과, 소유자 보고 수동 확인 9/9 PASS §15.4, 로컬 체크포인트 커밋): 레인 종류 정리·읽기 전용 항목 표시, 자체 검사 `spectrum-lane-test` — 사용자가 만들 길은 아직 없음(안전 장치 그대로); 소유자 화면 확인용 Debug 수동 창 `spectrum-lane-manual.sh`(2026-10-26, §15.3). 소유자 보고 수동 확인 9/9 PASS(§15.4, Debug 전용 fixture — 보통 사용자 경로 아님). 2B 정책 일곱 가지 승인(DECISIONS 2026-10-26). 2B-1 스펙트럼 프로젝트 열기·읽기 전용 복원(2026-10-26, §15.5 — 자동 검증 통과, 소유자 확인 남음, 커밋 안 함): 1단계 임시 열기 거부를 뺌, 내보내기 거부·읽기 전용 그대로. 2B-2 소리 클립 문맥 메뉴로 만들기(Debug 전용)·누르면 고르기·Delete 삭제(Debug·Release)(2026-10-26, §15.6 — 자동 검증 통과, 커밋 안 함). 소유자 손 확인은 2B 통합 확인으로 미룸(2B-1 포함, 통과 아님). 2B-3 클립 조정 패널 오디오 소스 드롭다운(값 = 계보 키)·늘 보이는 소스 경고(고르지 않음·지워진 소스·원본 파일 없음·조각 겹침, 타임라인 표시 포함)(2026-10-26, §15.7 — 자동 검증 통과, 커밋 안 함). 2B 통합 소유자 확인(2B-1~2B-3, 2026-10-26, 소유자 보고, §15.8): 만들기·고르기·소스 드롭다운·소스 바꾸기 실행 취소/다시 실행·저장 다시 열기·스펙트럼을 모두 지운 뒤 내보내기·내보내기 막음 알림·소스 경고 넷 PASS로 검토됨 — 저장된 sourceKey 바이트·실패 내보내기 대상 파일 보존·Release 손 조작·삭제 실행 취소 각 단계·재연결·형식 8 호환 경우 전체는 손으로 확인 안 함. 2B 로컬 체크포인트 커밋 `6d50a9b`(처음 로컬 커밋 — 게시본 `a5cd7d1`, 같은 트리; 2A는 `e16bd5e` → `81da6bd`). 2C 정책 여섯 가지 승인(DECISIONS 2026-10-26): 차례 2C-1 옮기기 → 2C-2 트림 → 3 프리뷰 → 2C-3 모양 UI → 4 내보내기, 옮기기·트림은 Debug·Release, 만들기는 Debug 전용 그대로, 스펙트럼 전용 붙음. 2C-1 스펙트럼 끌어 옮기기(2026-10-26, §15.9 — 자동 검증 통과, 소유자 수동 확인 §15.9.3, 기준 커밋 `6d50a9b` 위의 작업, 게시 체크포인트 `9dc4239`): 기존 누름 대기·끌기 수명 그대로, 스펙트럼 레인 사이 이동, 같은 레인 겹침 거부(빨간 제안), 엔진 `snappedSpectrumDelta`, `spectrum-lane` 77/77. 소유자 실제 ⌘Tab(§15.9.1): 처음 FAIL(끄는 중 ⌘Tab이 놓기처럼 끈 자리에 확정), 기록을 받은 재확인 PASS(스펙트럼·영상 클립 — 버튼을 누른 채 비활성 → 취소, 늦은 실제 놓기 무시, 확정 없음). 처음 FAIL의 순서는 기록이 없어 모름 — 간헐 끌기 확정 이상으로 미해결 추적, 재현 가능한 제품 결함 미확인, 제품 고침 없음. 소유자 PASS(§15.9.3): 같은 레인·다른 스펙트럼 레인 옮기기, 겹침 막기, 실행 취소·다시 실행, Esc 취소(명시 확인), 옮긴 뒤 소스 경고, 통제된 다른 이름으로 저장·다시 열기, 옮긴 뒤 내보내기 막음. 앞선 다시 실행·다시 열기 불일치(원래 자리로 보임)는 원인 미확정 — 소유자 확인 스크립트가 고정 fixture를 지우고 다시 만든다는 것은 스크립트로 확인, 그 시험이 다시 만든 파일을 열었는지는 증명 안 됨. Release GUI·모든 저장 경로·출력 바이트 보존은 손으로 확인 안 함. Debug 끌기 진단 다듬음(대상 종류·확정/취소·기록 깊이·⌘ 추적 되돌림, §15.9.2). 2C-2 스펙트럼 가장자리 트림·무음 구간 안내(2026-10-26, §15.10 — 자동 검증 통과, 소유자 수동 확인 §15.10.1: 12항목 PASS, 최소 길이 제한은 관찰됨 — 정확한 1프레임 경계는 소유자가 따로 재지 않음(자동 검사만), 구현 선택 넷 소유자 승인(DECISIONS 2026-10-26 "2C-2 구현 선택"), `9dc4239` 바로 다음 체크포인트 커밋(2026-10-26 소유자 지시로 커밋·게시 — SHA는 `git log`)): 엔진 `trimmingSpectrum` 그대로, 스펙트럼 전용 가장자리 판정(clipHit 밖), 기존 트림 끌기 수명, 같은 레인 겹침 거부(빨간 제안·스펙트럼 트림 문구), 소스 밖으로 늘이기 허용·조각이 없는 프레임은 무음 — 패널 정보 안내와 트림 뒤 상태 줄 안내(경고·내보내기 막음 판정 그대로), Debug·Release. 2C-1 ⌘Tab 처음 FAIL은 그대로 미해결. 3 프리뷰, 2C-3 모양 UI, 4 내보내기 그리기, 형식 8 알림·열기 때 모아 알리는 경고(결정 대기)는 시작 안 함. 3단계 뒤 독립 Codex 리뷰 계획. 3A-1 공개 그리기 입구(2026-10-26, [SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.12 — 엔진만, 자동 검증, 커밋 안 함): `SpectrumFrameRenderer`·`SpectrumRenderedFrame`(내부 그리기와 바이트 같음, 결과 화소는 캔버스에서 새 `Data`로 복사해 소유 — 검토 지적(비트맵 할당 실패 대체 경로, 재현 안 됨)에 따라 공급자 대신 캔버스에서 복사하도록 고침 §15.12.1), 앱 연결·프리뷰 UI 없음. 3A-2 분석·프레임 조율(2026-10-26~27, §15.13 — 엔진만, 자동 검증, 커밋 안 함): `SpectrumFrameCoordinator` — 기존 계보·조각·판정 함수로 분석 요청을 만들고 일정 밴드를 3A-1 입구로 그림, 입력 비교로 오래된 결과 거부(미리 끝내기 + 완료 때 비교), 프로젝트 교체·재연결 처리, 조율 시험 11개·엔진 전체 260개(건너뜀 58) 실패 0, 기준 측정 한 번(1080p·4K, 30/60 Hz 부하 — CA·디스플레이 링크는 미측정). 프레임레이트 조사(§15.13.1): 타임라인 격자는 30 fps뿐, 조율이 다른 fps를 잘못 읽던 잠재 결함을 거부로 고침(제품 경로 영향 없음). 앱 연결·보이는 프리뷰(3B) 남음. SP-1A 완료 아님.
5. ➡️ 프로젝트 보호·안정화(§S.6의 열린 문제, 누락 미디어·오류 처리 등).
6. ➡️ 개인 사용 검증(D-011, 소유자의 실제 사용).
- 더 넓은 도구와 그 단축키는 각 기능과 함께 넣는다. 단축키만 먼저 만드는 자리 표시는 하지 않는다(D-027).
- [제안] 이미지 가져오기를 2와 3 사이에 두기: 리뷰어(ChatGPT) 권고이며 소유자가 받아들인 순서가 아니다(P-010). 이미지 가져오기는 순서와 관계없이 남은 원 요구사항이다.

### S.5 통합 내보내기 (단계 5)

- ✅ 지금 내용(영상 레인·소리 레인·변형·클립 소리)의 FHD 30 fps SDR H.264/AAC MP4 내보내기: 진행률·취소·실패 안내·출력 보호·섞인 소리 트랙 하나.
- ✅ 자막·효과를 포함한 일반 내보내기 경로 구현. ⏳ Spectrum은 내부 Debug slice의 한정 검증만 있고 **공개 Export는 비활성**이다. 전체 일치 판정(O-11)·출력 정책(O-03, O-04)·full Preview/Export parity는 열린 상태다.
- 한계(소스 확인): 일반 temporal 경로는 소리 파일만 있는 경우 내보내기를 막는다. gated 내부 이미지 경로의 영상 carrier·원본 검증은 별도이며 공개 이미지/Spectrum 지원으로 확대하지 않는다.

### S.6 프로젝트 보호·안정화 (단계 6) — 열린 문제 목록

- ⏳ **task 252 Export 안전·색·성능 검증(2026-12-09, 미커밋, 제품 소스 변경 없음):** 취소·실패·임시 파일·대상 보호와 합성기 해제 자동 검증(Engine E4 6/6), E2 두 실패 재현 안 됨(과거 FAIL 보존), `ColorPrimaries#2` 비결정적 진단 표기로 분류(RECORD), 독립 색·성능·해상도 RECORD, G4 hard 한도 미강제 확인. **남은 것:** D2 결정, P1 성능 기준 승인, A7 내부 진단, A-010, 실시간 재생 늦은 프레임 측정, 비FHD/4K 경로, 소유자 수동 M1–M3(NOT_RUN). [설계 §0.81](PREVIEW-INTEGRATION-DESIGN.md#081-task-252--export-안전색성능-검증-2026-12-09)
- ⏳ **task 252 확장(2026-12-09, 미커밋):** D2 정책 승인(D-066), P1 기준 검증용 승인(D-067, 성능 수락 PENDING). DEBUG 전용 계측으로 A7 장부 드문 분기 3개 내부 관측(선택 계층 폐기는 NOT_EXERCISED), P1 (1)–(4) 측정값 충족·(5) 화면 표시 NOT_VERIFIED, 자동 M1·M3 통과, 자동 M2 창 전환만(화면 표시 소유자 확인 대기), G4 강화 원형 합성 검증(운영 미적용). 관문 불변. [설계 §0.82](PREVIEW-INTEGRATION-DESIGN.md#082-task-252-확장--결정-반영a7-내부-분기p1-기준-측정자동-m1m3g4-강제-설계-2026-12-09)
- ✅ **task 254 편집기 닫기 Preview 정리(D-071)와 검증 준비(2026-12-09, 소유자 수락, 검증 범위 안):** D-071 구현·자동 검증, 프로젝트 전환 뒤 이전 항목 유지 RECORD, R-51 Q1–Q6 통제 범위 통과, Q7·P3 제안, 정리 후보 제안. 관문 불변. [설계 §0.85](PREVIEW-INTEGRATION-DESIGN.md#085-task-254--편집기-닫기-preview-정리d-071r-51-q1q6-적용저장공간-정리-제안g4-앱-세션-검토-2026-12-09)
- ✅ **task 255 최종 준비와 Spectrum 통합 준비(2026-12-09, 소유자 수락, 검증 범위 안; 마무리 결정 D-073–D-076):** 프로젝트 전환 유지 원인 = 하네스 참조(제품 결함 미확인), A14 writer 격자 현재 소스 자동 검증, Q7 단계 측정 NOT_RUN(제품의 `cICP` P3 PNG 거부 RECORD), G4 직접 실행 sandbox로 차단, P2/P3/Spectrum 의존 분류와 P3 실행 제안. 관문 불변. [설계 §0.86](PREVIEW-INTEGRATION-DESIGN.md#086-task-255--프로젝트-전환-preview-유지-원인a14-writer-현재-소스-실행q7-정지-이미지g4-직접-실행p3spectrum-의존-분류-2026-12-09)
- ✅ **task 257 Spectrum Export 처리 속도(2026-12-09–10, 소유자 수락, 하네스 측정 범위; 결정 D-079·D-080):** 최적화 하네스 측정에서 모든 작업이 D-078 목표(≥ 3.0×)를 넘었다(최소 5.5×). 제품 코드 변경 없음. Export pump 정지 1회 INCONCLUSIVE. P3 SD709 차이는 합성기 경계 차이로 확인했고 P3 공식 수락은 미선언. 관문 불변. [설계 §0.88](PREVIEW-INTEGRATION-DESIGN.md#088-task-257--spectrum-export-최적화-빌드-처리-속도계측-부담p3-sd709-차이-진단-2026-12-0910)
- ✅ **task 260 자막 Export 단계 시한·Export 활동 assertion·저장공간 조사(2026-12-10, 소유자 승인으로 게시; D-086–D-088 구현):**
  - 구현: 자막 Export 원본 영상 프레임 읽기당 30초 단계 시한(기존 Spectrum 호출자 값, Spectrum 제품 기본값 없음; 전체 시간·모든 단계 제한 아님; r3 경로), 실제 Export 동안만 `ProcessInfo` 활동.
  - 자동 검증: Engine 12/12(E1 실패 보존), G1–G4 실패 0, 앱 T260-B1 r3 7/7, 활동 수명 검증. 60초 실행 조건별 관찰 8.11–8.92×(통제된 전경·배경 비교 아님). App Nap 미발생 → 성능 효과 INCONCLUSIVE, 재현 측정 유예.
  - D-088 읽기 전용 후보 165개 3.59 GiB(삭제 없음, 정리 미승인). 관문 불변(E4-d NO-GO, 공개 Spectrum Export BLOCKED). [설계 §0.91](PREVIEW-INTEGRATION-DESIGN.md#091-task-260--자막-export-단계-시한export-활동-assertion저장공간-조사-2026-12-10)
- ✅ **task 259 Export 신뢰성 마무리(2026-12-10, 소유자 수락·게시, 검증 범위 안; 결정 D-084–D-088):**
  - r3 Export 정지 완화: Engine 7/7(사례 1–12, 경쟁 24회 중복 0), 앱 r3 7/7. 렌더 중 정지·디코더 정지·`AVAssetExportSession` 경로는 범위 밖. 과거 H8은 INCONCLUSIVE.
  - G1 정정 단정 첫 실행 통과, G2 18/18, G3 30/30, G4 18/18.
  - 최적화 앱 T259-B1: 7.91–8.91×(60초 1차 w3는 App Nap으로 INCONCLUSIVE), D-080 −133.0 MiB 충족. 앱 P3 영향 회귀는 잠금 해제 뒤 12세션 230/230 통과(switch는 기존처럼 240초 상한 종료).
  - 수락 범위는 D-085. 렌더 중·디코더 수준 정지는 미해결, parity ON은 `legacyIneligible` 경로.
  - 승인된 향후 정책(미구현): D-086 자막 Export 단계 시한, D-087 Export 범위 활동 assertion, D-088 읽기 전용 저장공간 조사 → task 260.
  - 관문 불변. [설계 §0.90](PREVIEW-INTEGRATION-DESIGN.md#090-task-259--r3-export-정지-완화g1-정정-실행최적화-앱-재확인-2026-12-10)
- ✅ **task 258 Export 신뢰성·Preview/Export parity(2026-12-10, 소유자 수락, 검증 범위 안; 결정 D-081–D-083):**
  - P1 경계를 제품 합성기와 맞췄다(0바이트).
  - P3 한정 기술 수락(D-082).
  - 최적화 DEBUG 앱 실측: 7.37–8.75×, D-080 메모리 충족.
  - Export 정지 교정은 시험 중 프로세스 붕괴로 **철회**했다(미전달). 대체 설계 r3는 제안이다.
  - 실제 화면 소유자 확인 7/7 PASS(소유자 보고, 정량 scan-out 아님; D-083).
  - Export 정지 교정은 task 259에서 r3로 진행한다.
  - 관문 불변. [설계 §0.89](PREVIEW-INTEGRATION-DESIGN.md#089-task-258--export-정지-진단p1-경계-정렬p3-한정-수락최적화-debug-앱-실측-2026-12-10)
- ⏳ **task 256 P3 회귀와 Spectrum Export 후보 통합(2026-12-09, 미커밋, 소유자 검토 전):** D-075 정리 실행(9.97 GiB 회수), EditFix 30/30, P2 판정 행렬. P3와 Spectrum 단계는 처음에 P2 수락 결정 대기로 NOT_RUN이었고, 같은 날 D-077(P2 한정 기술 수락) 뒤 실행: P3 OFF/ON 제품 결함 0, DEBUG Spectrum Export 후보(기존 경로, 제품 코드 변경 없음) 자동 검증, D-067 Spectrum 측정(Export 비율 NOT_VERIFIED, Spectrum Export 성능은 RECORD). 공개 Spectrum Export BLOCKED·E4-d NO-GO. 마무리: P3 ON 검사 8개 검사별 검토, SD709 ON 표본 1개 차이로 P3 정식 수락 보류, D-078 기록. [설계 §0.87](PREVIEW-INTEGRATION-DESIGN.md#087-task-256--저장공간-정리-실행p2-판정-행렬editfix-재실행p3-선행-조건-판단-2026-12-09)
- ✅ **task 253 Export 통합 준비(2026-12-09, 소유자 수락, 검증 범위 한정; 결정 D-069–D-072):** A7 연속 대체·수명 주기 자동 검증, A-010·F1 재현 0(열림), FHD 밖·4K 기술 탐침(공개 gate 불변), 혼합 레이어 충실도 RECORD와 R-51 기준 제안, 향후 R-59·R-60 기록. 관문 불변. [설계 §0.84](PREVIEW-INTEGRATION-DESIGN.md#084-task-253--export-통합-준비-a7-연속-대체a-010f1수명-주기fhd-밖-해상도혼합-레이어-충실도-2026-12-09)
- ✅ **task 252 종료(2026-12-09, 소유자 수락, 검증 범위 한정):** M2 화면 표시는 소유자 시각 확인 3/3 PASS(수치·물리 휘도 주장 없음). G4 v3는 저장소 스크립트로 선택 적용한다. 남은 의무는 HANDOFF에 있다. 관문 불변. [설계 §0.83](PREVIEW-INTEGRATION-DESIGN.md#083-task-252-마무리--m2-교정-시도a7-선택-계층화면-시각-계측g4-v3-운영-통합-2026-12-09)
- ⏳ **task 252 마무리(2026-12-09, D-068):** 교정 빌드 T252-F(DEBUG 전용)를 G4 v3 운영 통합으로 실행했다. A7 선택 계층 단일 대체 폐기는 자동 검증, 연속 대체는 NOT_EXERCISED다. M2는 버퍼 수준까지 자동 검증, 화면 표시는 소유자 확인 대기다. PF는 vsync 정렬 출력 RECORD(scan-out NOT_VERIFIED)다. 측정 FHD 성능은 작업량 범위에서 수락했고 전체 수락은 PENDING이다. 엄격한 hard 상한은 미충족이다. 관문 불변. [설계 §0.83](PREVIEW-INTEGRATION-DESIGN.md#083-task-252-마무리--m2-교정-시도a7-선택-계층화면-시각-계측g4-v3-운영-통합-2026-12-09)
- ✅ **task 251 Export 색 충실도·기하 교정(2026-12-09, 검증 범위 안 종료):** D-063~D-065, 후보 C3 자동 341/341, 소유자 C3 밝기 교정·M1·M2(제한)·M3(정정 7 PASS·2 NOT_TESTED) 수락. **남은 의무:** D2 전달 함수 정책, `ColorPrimaries#2` RECORD, Engine 취소·생명주기 재시험(C3 소스), P1 성능 수락(제품 합성기 전체 읽기 1.3–3.1배 느림, RECORD), P2 안전·진단, 표기 없는 SD 소유자 Export, 색 패치 충실도, 모니터 왕복 시험 NOT_RUN, 원래 blackout 원인 UNCONFIRMED, E2 기록상 간헐 실패 2개, 여러 영상 + 자막 수동 검증, 1080p가 아닌 크기·4K 합성기 범위. [설계 §0.80](PREVIEW-INTEGRATION-DESIGN.md#080-task-251--제품-합성기-연결-preview-표시-밝기-진단s1과-렌더-색-공간-첨부-교정s2-2026-12-09)
- ⏳ **task 250 Export 통합 기반(2026-12-09):** 경로 감사·공유 composition 계약 검사(C1–C5 PASS)·원본 충실도 단계 진단(RECORD, SD601 Export 태그·코드 불일치 확인)·R-57 LaneZoom 28/28. 다음: Export 색 정책 결정 → 두 Export 경로 구현·진단 확장 → 확대 가장자리 결함. [설계 §0.79](PREVIEW-INTEGRATION-DESIGN.md#079-task-250--export-통합-기반-처리-경로-감사-공유-composition-계약-원본-충실도-단계-진단-2026-12-09)
- ✅ **task 249 종료(2026-12-08, 소유자 최종 검토):** UI-03 접근성 교정 소유자 확인(M4), D-062 압축 파형 정책 승인. **남은 의무:** 바뀐 LaneZoom 시험 계약 재실행(다음 승인 빌드), R-58 높이 급변, R-56 영역 선택. 이전 기록: **UI-03 교정 B4(빌드 예산 소진): 자동 회귀 실패 0, 단 LaneZoom `waveform.readableAtMinimum` FAIL(0.55에서 파형 15 pt < 기존 기준 24 pt, 소유자 결정 필요). UI-03 재시험(M4) 대기.** **소유자 M3 6/6 PASS: UI-06 검증 범위 안 수락, UI-07 정상 동작 관찰·과거 점 흔적 NOT_REPRODUCED(고쳤다고 주장하지 않음).** **소유자 M2 6/6 PASS: UI-04·UI-05 검증 범위 안 수락.** UI-03 최소 배율 0.55 승인(교정 빌드 대기). **소유자 M1: UI-03 FAIL**(창 높이를 줄이면 아래 오디오 레인 접근 불가, 재시험 통과 전까지 FAIL, 교정은 M2·M3 뒤 같은 task). UI-01~UI-06은 구현했고 자동 검증을 통과했다(UIPolish 560, Layout 19, LaneZoom 26, StickyRuler 19, TimelineDraw 69, LaneHeaderClip 23, Shortcut 44, Transform 11, EditFix 30, 실패 0). 소유자 수동 확인은 대기 중이다. UI-03 원인은 가설이고 "모두 들어감" 분기는 자동 실행되지 않았다. UI-07은 재현 안 됨(NOT_RUN, 미해결). UI-05 소수 프레임 속도는 현행 모델(정수 30 fps)에 없어 해당 없음이다. R-56은 향후 요구사항이다. [설계 §0.78](PREVIEW-INTEGRATION-DESIGN.md#078-task-249--ui편집-워크플로-다듬기-자동-검증-통과-소유자-수동-대기-2026-12-08)
- ✅ **task 248(2026-12-08, 유지보수):** 체크포인트 커밋·push 완료. 승인된 정리(613항목, 관리 13.56 GiB, 실측 회수 25.12 GiB), 병합된 브랜치 5개 삭제, WIP 브랜치 원격 백업, `feature/export-integration` 생성(`198e821`) 완료. 남은 정리 후보(REVIEW_REQUIRED)는 `app/.build/test-work`의 이전 진단 폴더, `app/Engine/.build/out`, `app/.build/DerivedData`이고, 보관 tar와 FX02C 보관본은 유지한다. 정리 원장 D-059. [설계 §0.77](PREVIEW-INTEGRATION-DESIGN.md#077-task-248--저장소-체크포인트와-저장공간-정리-제안-2026-12-08)
- ✅ **task 247(2026-12-08):** 소리 포함 끊김 없는 Split(D-057)과 ⌘K 대상 규칙(D-058, Spectrum 선택 보완 포함) 구현·자동 검증(Engine E4 134 실패 0·E6 10/10, Split 자체 검사 58/58 ×2, G1 PASS, G4 FAIL 0). 소유자 수동 20/20 PASS. **R-52 검증 범위 안 수락, R-55 수락.** 남은 것: PCM 판정 불가 2, `SpectrumLaneSelfTest` 10i NOT_RUN, 동등하지 않은 편집의 대체 경로, 내용 변경 편집의 덮개 위험. 아래 task 246 항목의 R-52·R-55 OPEN은 당시 기록이다. [설계 §0.76](PREVIEW-INTEGRATION-DESIGN.md#076-task-247--소리-포함-끊김-없는-split과-cmd-k-대상-선택-소유자-수동-20-pass-2026-12-08)
- ✅/⏳ **task 246 계속(2026-12-08):** 끝 위치 표시 D-056 구현(플래너, 내보내기 프레임 불변)·자동 검증(endframe P1·legacy 7/7, Split 30/30 ×2, G1 PASS, G4 FAIL 0). 소유자 수동(빌드 5) 6 PASS/2 FAIL. **R-53·R-54 검증 범위 안 수락. R-52 부분 충족**: 소리 있는 영상의 재생 중 Split은 여전히 멈춤(OPEN). ⌘K 대상 선택 사용성 후보 R-55(OPEN). 다음 묶음(소리 포함 render-equivalent Split, Cut 중 연속 재생, ⌘K 대상 선택)은 제안만. 아래 task 246 항목의 '열린 것'은 당시 기록이다. [설계 §0.75](PREVIEW-INTEGRATION-DESIGN.md#075-task-246-계속--끝-위치-표시-교정-r-52-부분-수락-r-53r-54-범위-내-수락-소유자-수동-6-pass--2-fail-2026-12-08)
- ⏳ **통합 편집 경험 개선(task 246, 2026-12-08):** R-52 소리 없는 영상 Split 항목 유지(D-054, 소리 Split은 기존 경로), R-53 끝 길이 자동 정리(D-053), R-54 Analog Both·형식 12(D-055) 구현·자동 검증 완료. 열린 것: G4 S2b 끝 위치 Preview가 타임라인 밖 원본 프레임 1개를 보임(FAIL 2, 결정 필요), P1 정지 첫 Split 시험 결함 1건 INCOMPLETE, 소유자 수동 재시험 대기, 소리 있는 영상의 Split 덮개 증상 미해소. [설계 §0.74](PREVIEW-INTEGRATION-DESIGN.md#074-통합-편집-경험-개선--r-52-영상-split-유지소리-split-기존-경로-r-53-끝-길이-자동-정리-r-54-analog-both형식-12-task-246-2026-12-08-구현--자동-검증--g4-끝-위치-fail-2--소유자-수동-대기)
- ✅/⏳ **재생 중 Split 정지·항목 재생성(R-52, 2026-12-08; task 246 소리 없는 영상, task 247 소리 포함 render-equivalent Split 해소 — 동등하지 않은 편집은 여전히 정지·재구성):** 모든 편집은 재생을 멈추고, 영상 Split은 PlayerItem을 다시 만든다. render-equivalent 유지 제안만 있다([설계 §0.73](PREVIEW-INTEGRATION-DESIGN.md#073-통합-회귀와-실제-영상-preview-확인--g5-77-pass-수동-m1-91-m2-811-split-덮개-증상-원인-미확정-task-245-2026-12-08-g5-pass--수동-fail-1씩--교정-acceptance_pending)).
- ⏳ **Analog Spectrum 기준 형태 차이 OPEN(R-54, 2026-12-08):** 현재 Analog는 기준선 위·아래를 번갈아 오가는 한 줄 선이 없다. "교차" 옵션 제안(형식 결정 필요). R-53(재생 끝)은 D-020의 결과이며 정책 결정 대기다.
- ⏳ **Split 덮개 구간 위치 이동·P1 밝기 OPEN(2026-12-08, task 245):** 소유자 수동 M1·M2 그룹 2 FAIL이다. 위치 이동은 약 0.2초(legacy), P1에서는 밝기 증가와 함께 약 0.6–0.7초 보였다. 층 배치·렌더 내용·프레임 동일성은 측정상 같다. 원인 미확정(화면 표현 단계 재표본, P1 출력 표시 색 처리 가설)이며 색 처리 변경은 소유자 승인 사항이다([설계 §0.73](PREVIEW-INTEGRATION-DESIGN.md#073-통합-회귀와-실제-영상-preview-확인--g5-77-pass-수동-m1-91-m2-811-split-덮개-증상-원인-미확정-task-245-2026-12-08-g5-pass--수동-fail-1씩--교정-acceptance_pending)).
- ✅ **SPECTRUM-UX-01B 시험한 여섯 조건의 소유자 수락 6/6 PASS(2026-11-16):** 일곱 필드 scrubbing·직접 정수 입력·live Preview/Undo·취소·기존 slider/ColorPicker·Preview 회귀를 소유자가 PASS로 보고했다. native 7 FAIL/4 SKIP·내부 Seek 지연·장시간 성능·전체 parity 미검증을 닫지 않는다([수락 경계](DECISIONS.md#2026-11-16-spectrum-ux-01c-소유자-수락과-체크포인트-감사)).
- ✅ **SPECTRUM-ZERO-01 게시:** 구현·기존 실제 내장 overlay61/61·관련 자동 검증 보고·소유자 수락6/6 PASS를 f2b80444로 게시했다. 이전01C의 .DS_Store 보존 PARTIAL은 원본 증거와 함께 역사로 남기며 당시 승인 대기는 위 게시 상태로 갱신됐다. native7 FAIL/4 SKIP·내부 Seek 지연·장시간/다른 하드웨어/full parity 미검증·공개 Export 비활성은 그대로다. UX-02는 별도 미구현 계획이다([현행 표](#현행-기능과-검증-경계)).
- ✅ **PREVIEW-IMAGE-01B 시험한 동작의 소유자 수락 6/6 PASS(2026-11-16):** 구현·범위별 자동 검증과 별도로 소유자가 macOS에서 여섯 조건을 수동 PASS로 보고했다. 초기 재연결은 준비 상황이며 신규 결함으로 분류하지 않았다. 장시간·다른 하드웨어·전체 Preview/Export parity는 미검증이고 아래 내부 Undo/Redo Seek 성능 조사는 OPEN으로 유지한다([수락과 한계](DECISIONS.md#2026-11-16-preview-image-01c)).
- ⏳ **PREVIEW-SEEK-01B 내부 설치 지연 조사 OPEN(2026-11-16):** 재구성 완료 후 Undo/Redo seek 중앙값 **53.6→116.2 ms**로 증가했고 ruler seek는 **122.0→63.5 ms**로 개선됐다(각 조건 n=3, 내부 레이어 설치 시각·화면 FPS 아님). 소유자의 시험한 seek 동작 5/5 PASS는 별도 수락이며 이 성능 우려를 해결한 근거가 아니다. 지연 분산·다른 조건·장시간 성능·전체 Preview/Export parity는 미검증, 공개 Spectrum Export는 비활성 유지. native 입력 105 PASS / 7 FAIL / 4 SKIP의 동일 기준선 실패도 유지한다([수락과 한계](DECISIONS.md#2026-11-16-preview-seek-01b-구현과-소유자-수락)).
- ✅ **FX-02C 재생 안정화(2026-11-21, `7c4c7bb`):** 이미지 없는 영상 기반 실제 MP4에서 재생 시작·반복 프레임·자연 종료·Pause/Seek 소유자 PASS, Claude Code 자동 79/79·16/16 PASS와 빈 tick 0/5023을 구분한다. 다른 편집 목록·VFR·24/25 fps와 장시간·다른 하드웨어는 미검증([수락 기록](DECISIONS.md#2026-11-21-fx-02c-재생-안정화-실제-mp4-수락)).
- ⏳ **이미지 기반 Spectrum 재생 깜박임 OPEN(2026-11-21 기준):** 위 안정화는 이미지 composition을 기존 접근 기반 동작으로 남겼다. 해결로 표시하지 않는다. → **2026-11-22 후속:** 시험한 PNG + WAV에서 시작·자연 종료·수동 Pause 소유자 PASS(`15f2b69`). 이미지가 일부만 덮는 프로젝트 등 다른 조건은 미검증이다.
- ⏳ **빠른 Pause → Play 공백 OPEN(2026-11-22):** 자동 시험 약 78 ms 빈 표시, 소유자 수동은 보이는 문제 없음.
- ⏳ **간헐적 MP4 프레임 지연 OPEN(2026-11-22):** 과거 1회 프레임 795 처리 80.4 ms로 빈 tick 2개(약 14 ms), 재실행에서 재현 안 됨, 원인 미상. [기록](DECISIONS.md#2026-11-22-fx-02c-이미지-기반-재생과-수동-pause-안정화-체크포인트)
- ⏳ **Digital Hue 저진폭 점 OPEN(2026-11-21, 유보한 시각 품질):** Hue/색 보간에서 아주 작은 진폭의 막대가 중심 기준선 근처에 외딴 점으로 보일 수 있다. 재생 깜박임·Softness와 별개([기록](DECISIONS.md#2026-11-21-digital-spectrum-hue-보간의-저진폭-점open)).
- ⏳ SP-6 native Preview 성능 부채(2026-11-13, SP-6D-03): 두께·반응 slider stutter는 소유자 FAIL·원인 미확정. SP-6C-02 요청 병합 잠정 유지, 효과 미입증 Timeline 생략/임시 profiling은 SP-6C-09에서 제거. 위 SP-6D-03 최신 절의 별도 bounded 성능 계획과 한계를 따른다. Format10의 Spectrum-only·혼합 native save/reopen PASS로 이 문제를 닫지 않는다.
- ⏳ A-010 프리뷰 경로 프레임 0 불일치(가끔, 원인 미확정, E2와 별개): [diagnostics/A-010-preview-frame0.md](diagnostics/A-010-preview-frame0.md).
- ⏳ E2 사용자 정의 합성기 원본 프레임 불일치(편집기는 기본 합성기를 써서 그 경로를 지나지 않음).
- ✅ `ClipAudioTests.testPreviewAndExportFollowHandEnvelope`(2026-10-12 정정, D-034, [app/README.md](../app/README.md) §34: 다시 열기 비교를 모델·계획 정확 비교 + 두 채널 표본 차이 ≤ 1×10⁻⁶로 바꿈, 변이 검사 추가, 엔진 전체 한 번 exit 0 — 89개 중 86개 통과·건너뜀 3·실패 0). 이전 기록: 복사·붙여넣기 변경 빌드와 바꾸지 않은 HEAD 모두에서 실패 관찰. 2026-10-12 기준선([app/README.md](../app/README.md) §31.1): 실패하는 단언은 `ClipAudioTests.swift:258`(다시 연 믹스가 표본 단위로 정확히 같음)이고, 차이는 페이드 아웃 구간의 1–2×10⁻⁸뿐이다. 같은 코드로 6번 중 3번 실패. 엔진 전체는 exit 1(85개 중 이 1개 실패)이라 통과가 아니다. 진단(2026-10-12, [app/README.md](../app/README.md) §33): 저장·다시 열기는 원인이 아니다(모델·경사·composition·믹스 값이 같고, 같은 원래 계획을 두 번 읽어도 다르게 나옴). 오디오 믹스 없이 읽으면 늘 같다. 차이는 AVFoundation 오디오 믹스가 페이드 아웃 경사(0.4 → 0)를 적용하는 단계에서만, 몇 가지 정해진 결과로 생긴다(2⁻²⁷·2⁻²⁶). 무엇이 그 결과를 정하는지는 미확인. 테스트 수정 제안 P-012(소유자 미승인, 적용 안 함).
- ⏳ 간헐 자체 검사 실패: `transform-test`의 끌기 시작(`drag.escRestores`·`drag.cornerResize`, "began false"), `close-test`의 `hidden.quitPromptVisible`. 원인 미확인.
- ✅ 끌기 중 창이 초점을 잃는 경우(마우스 놓기 없음): CP-01·D-031에서 다뤘다([app/README.md](../app/README.md) §28). 근거: 앱 안 실제 키 창 바뀜·직접 보낸 비활성 알림(`gestureguard-test`), Finder로 활성화를 넘기는 실제 앱 비활성(`gestureswitch-test`, 합성 마우스), 소유자 손 조작 ⌘Tab 확인(트림·옮기기·프리뷰 끌기·창 밖 놓기). 한계: 손 마우스는 소유자 확인뿐이고 페이드 손잡이 끌기는 손으로 보지 않았다.
- ⏳ 손으로 만든 파일의 항등 변형 값은 빈 실행 취소 단계·저장하지 않은 상태를 만들 수 있다(낮음).
- ⏳ 확인 시트 직후 대기 중이던 다른 알림이 2 s 안에 닫히지 않으면 저장·열기 이어짐이 안전하게 중단된다(데이터 그대로, 다시 시도 필요, 낮음).
- ⏳ 실제 MP3 파일 검증.
- ⏳ `openflow-test` 13/15: `untitled.simulatedSaveThenOpenPanel`·`repeat.requestsStillWork` 실패(처음 기록 [app/README.md](../app/README.md) §35.2, 2026-10-26 변경 없는 `e16bd5e`(게시본 `81da6bd`와 같은 트리) 빌드에서도 같음 — [SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.6). 원인 미조사. `openimport-test`는 진단 fixture `long-180s.mp4`가 없어 최근 실행하지 않았다.
- ⏳ Debug 자체 검사 충돌 이력(2026-10-26 조사, [SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.11): 진단 보고서 5개 — 제품 AppKit 충돌 1(2026-10-23, 고침), 자체 검사 배열 첨자 함정 4(`TimelineDrawSelfTest` 2026-10-23 둘, `SpectrumLaneSelfTest` 2026-10-26 둘). T-H1(커밋 안 함)이 그 두 검사의 확인 없는 접근을 실패 항목으로 바꿨다(잘못된 fixture 3가지로 충돌 없이 실패 확인). 다른 검사 파일은 검토하지 않았고, Debug 검사 전반이 충돌하지 않는다고 보지 않는다. 2026-10-26 00:17 SIGTERM 1번은 원인 모름.
- ⏳ 엔진 내보내기 시험이 매우 느림(2026-10-25 관찰): `MultiLaneExportTests.testAudioLanesMixMuteVolumeExportAndPreview` 4.4 s(2026-10-24 실행) → 1016 s(전체 실행)·972 s(단독 다시 실행), `SubtitleExportTests.testMultilayerThroughR` 6.1 → 907 s(전체) → 5.8 s(단독). 둘 다 통과. 그때 주 화면이 잠들어 있었다(가설 원인, 확인 안 함). 그 시험·내보내기 코드는 스펙트럼 코드를 쓰지 않는다([SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §11.1).
  - 조사(2026-10-25 01:21 KST, 한 번만):
    - 같은 현재 코드로 단독 실행(150 s 상한·60 s에 표본 계획) → 4.40 s 통과. 이전 정상 4.35 s와 같고, 표본은 뜨지 않았다.
    - 단계 시간(시험에 넣은 출력 `MLX`):
      - 원본 검사·계획 0.03 s
      - 내보내기 0.73 s(진행 0→0.76 0.32 s, 마무리까지 0.76 s)
      - 디코딩 0.38 s
      - composition 읽기 2번 0.14·0.16 s
      - 독립 판정 2.14 s(마지막 단계)
    - 그때 상태: 주 화면 깨어 있음(사용자 4분 전 활동), 전원 어댑터, 열 경고 없음, 기본 출력 내장 스피커.
    - 느렸을 때(00:00–00:31): 주 화면 잠듦. 전원 기록에 coreaudiod·AirPlayXPCHelper 소리 문맥 약 36분(00:31:56에 놓음)이 있으나 이 시험은 소리를 재생하지 않는다(코드 확인). 통합 로그에 그 시간 xctest 기록은 남아 있지 않았다.
  - 다시 관찰(2026-10-25, P-S1 구현 검증 중 엔진 전체 1회째): `SpectrumExportCheckpointTests.testAnalogAboveExport`의 펌프가 약 536 s 멈춰 감시 취소로 실패(정상 약 11 s). 주 화면이 꺼진 시간(10:45:50–10:54:50)과 겹쳤다. 단독 다시 실행 통과, `caffeinate -di`로 화면을 깨워 둔 엔진 전체 2회째는 실패 0(332 s). 화면 잠듦 가설과 맞지만 원인 확인은 아니다([SPECTRUM-DESIGN.md](SPECTRUM-DESIGN.md) §15.1).
  - 판단: 같은 코드가 지금은 정상이므로 코드 변경 때문이라는 근거는 없다. 실행 환경(그때의 화면·유휴 상태 등)에 따른 것으로 보이지만 원인은 확인하지 못했다 — 화면 잠듦이 원인이라고 하지 않는다.
  - HEAD `2d843a0` 비교는 하지 않았다. 지금 환경에서는 현재 코드도 정상이라, 같은 환경의 비교로는 느림을 가를 수 없다.
  - 다음 진단(제안): 느림이 다시 나면 단계 출력이 남는다. 같은 단독 명령을 화면이 잠든 상태에서(소유자가 그렇게 둘 때) 150 s 상한 + `sample`로 돌려 멈춘 스택을 잡는다. 화면·전원 설정은 바꾸지 않는다.
- ⏳ 높은 부하의 프리뷰 프레임 누락(E1), 표시 레이어 갱신 지연(E2·E3-1의 기록 범위), E3-1 미전달 프레임 9개.
- ⏳ 한국어 입력 소스 단축키: 소유자 보고로 동작, 원래 원인 미확정.
- ⏳ 검사 안전 사고(2026-10-11): 초기 검사 판이 실제 저장 패널을 자동 확인해 일회용 폴더 밖(마지막으로 쓴 사용자 폴더)에 검사 프로젝트를 저장했다. 그 파일은 그대로 두었고, 같은 이름의 이전 소유자 파일이 대체되었는지는 알 수 없다. 이후 검사는 실제 저장 패널을 확인하지 않는다.
- ⏳ 2026-10-11 체크포인트 리뷰 지적([reviews/2026-10-11-checkpoint.md](reviews/2026-10-11-checkpoint.md), 코드 읽기 기준·재현하지 않음). 해결하면 여기서 ID별로 고친 커밋과 검증을 적는다(리뷰 문서는 고치지 않음).
  - ✅ CP-01(2026-10-11~12, CP-01 커밋, [app/README.md](../app/README.md) §28):
    - 멈춤 경로: 합성 이벤트로 재현(끌기 중 문맥 메뉴 "연결 해제" → `Timeline.swift:892` precondition 실패, 메뉴가 놓기를 먹어 끌기가 끝나지 않음, 끝나지 않은 끌기에서 `unlinkSelection` → 같은 멈춤). `commit()`·`renameLane` 끌기 중 무시, 끌기 중 문맥 메뉴 안 띄움(고치기 전 코드에서는 검사가 실패).
    - 끊긴 끌기: D-031(창 키 상태 잃음·앱 비활성·남은 끌기 위의 새 누름 → 취소).
    - 옮기기 누름 대기(§28.6): 4 pt 전 누름 대기가 초점 잃음 뒤에도 남아, 같은 누름의 늦은 끌기가 옮기기를 시작·확정하던 결함. 창·앱 상태 바뀜에서 저장소 끌기가 없어도 보기 끌기 상태를 지운다(재현·회귀 검사 있음).
    - 자동: `gestureguard-test` 21개(합성 이벤트, 앱 안 실제 키 창 바뀜, 직접 보낸 비활성 알림), `gestureswitch-test` 5종(Finder로 활성화를 넘기는 실제 앱 비활성, 합성 마우스), 관련 회귀 통과.
    - 소유자 보고(손 조작 ⌘Tab, 정성): 처음에는 트림 통과·옮기기 실패·프리뷰 실패·창 밖 놓기 통과. 수정 뒤 옮기기·프리뷰 중단 통과. 소유자 제공 Debug 기록으로 뒷받침되며, 그 기록에는 비활성 전에 보통 놓기로 확정된 프리뷰 끌기도 하나 있다.
    - 처음 실패의 원인을 누름 대기 결함으로 결론 내리지 않는다. 진단은 Debug 전용이다.
  - ✅ CP-03·CP-02(2026-10-12, CP-02·CP-03 커밋, [app/README.md](../app/README.md) §29): 고침. 자동 검사 통과. 소유자 확인(손 조작)도 통과: 저장 → 새로, 저장 안 함 → 열기, 저장 패널 중 메뉴 꺼짐, 레인 삭제·실행 취소·취소. 확인 중 메뉴 꺼짐은 화면 사진으로 봤다. 확인 중 단축키 막힘은 자동 검사로만 봤다.
    - CP-03: 알림·시트·앱 모달·패널 중 파일 명령(새로·열기·최근·가져오기·내보내기·저장·다른 이름으로 저장·재연결)의 메뉴·단추를 끄고 저장소 진입점도 막는다(경고음·상태 문구). 창 초점만 잃은 것은 막지 않는다. 이어지는 저장 → 새로·열기 흐름은 그대로.
    - CP-02: 레인 삭제 확인을 프로젝트 회차·레인·클립 집합에 묶어, 그사이 프로젝트가 바뀌었거나(같은 파일 다시 열기 포함) 대상이 달라졌으면 지우지 않는다.
    - 증거 경계: 생성 fixture, 실제 NSAlert 시트, 검사용 창 runModal(실제 저장·열기 패널 아님), 주 메뉴 항목 실행, 합성 ⌘ 키. 실제 저장·열기 패널이 떠 있을 때의 메뉴 모양과 손 조작은 보지 않았다.
  - ✅ CP-04(2026-10-12, CP-04 커밋, [app/README.md](../app/README.md) §30): 고침. 자동 검사 `relinkguard-test` 통과. 소유자 수동 확인 통과(소유자 보고, §30.6): 생성 fixture와 명시한 Debug 지연 20초로 확인 중 ⌘O 거절, 재연결 정상 완료, 실행 취소 한 번에 원래 상태, 끝난 뒤 열기 정상.
    - 재연결 확인 중 프로젝트 교체 요청(새로·열기·최근·Finder)을 거절한다(D-032, 미루지 않음·재연결 취소 없음).
    - 늦은 재연결 결과는 회차·열기 상태·대상으로 따로 거른다. 겹친 재연결은 시작하지 않는다.
    - 증거 경계: 지연 훅으로 늦춘 합성 검사, 열기 패널은 검사 대체. 손으로 본 교체 경로는 ⌘O뿐이고(새로·최근·Finder·겹친 재연결·늦은 결과는 자동 검사로만), 실제 큰 파일의 확인 성능은 보지 않았다. 수동 확인 인자는 Debug 전용·명시할 때만.
  - D-029 우선 네 항목(CP-01~CP-04)은 해결했지만 안정화가 끝난 것은 아니다. CP-05~CP-14, DOC-01~DOC-11, 앞의 검증 빈틈(A-010, `ClipAudioTests`, 간헐 자체 검사 실패, TC-05 등)은 그대로 열려 있다.
  - ⏳ 그 밖: CP-05~CP-14(낮음). 2026-10-12 `d891f89`에서 코드 읽기로 다시 확인(재현 없음, [app/README.md](../app/README.md) §31.2): CP-05는 가져오기 쪽만 남음(내보내기 쪽은 CP-03 보호로 막힘), CP-06~CP-14는 남음. CP-08은 CP-01로 닫히지 않았다. 문서 불일치 DOC-01~DOC-11은 나중 문서 정리에서 다룬다.
  - ⏳ 앞선 기본 리뷰의 `swift test` exit 1(TC-05): 실패한 테스트 이름이 남지 않았다. 엔진 코드가 그 뒤 바뀌지 않았고 2026-10-12 전체 실행의 유일한 실패가 `ClipAudioTests.swift:258`이라 같은 실패일 가능성이 높지만 증명되지 않았다.
  - ✅ **자막 전 기준(D-033, P-011 채택 2026-10-12)** — 2026-10-12 두 항목 채움(CP-08 §32, 엔진 실패 §33·§34·D-034). 처음 적은 내용: CP-08 수정(회귀 검사 + 소유자 손 확인)과 엔진 기준선 정리(`ClipAudioTests.swift:258`을 먼저 진단하고 테스트 기대·제품 중 무엇을 고칠지 정함, 오디오 단언 약화는 허락되지 않음). 나머지는 막지 않고 추적하며 CP-07·CP-10·CP-11·CP-12·CP-13은 관련 자막 작업에서 함께 다룬다. 안정화 완료 선언이 아니다.
  - ✅ CP-08(2026-10-12, CP-08 커밋, [app/README.md](../app/README.md) §32): 고침. 자동 검사 `pendingpress-test` 통과(고치기 전 코드에서는 5개 실패로 재현). 소유자 손 확인 네 항목 통과(소유자 보고, §32.5: Delete·⌘Z·⌘V 뒤 이어 끌기, 새 끌기와 실행 취소). 편집 명령 직전에 누름 대기를 지워, 같은 누름의 늦은 끌기가 지운·사라진 클립을 고르거나 원래 클립을 옮기지 않는다. 증거 경계: 자동은 합성 마우스·키(앱 이벤트 큐), ⌘K 등 다른 명령은 자동 검사로만.
- 앱 전체 검토(Codex, 2026-10-23, [app/README.md](../app/README.md) §41, 성능·안정화 체크포인트):
  - ✅ 고침(자동 검사): 손댄 파일의 넘치는 정수로 열기 멈춤, 숫자 칸 큰 값·숫자 아님 멈춤, 자막 레인이 있을 때 새 영상 레인 실패, 조정 세션 중 붙여넣기, 캐시 바이트 예산의 다시 그리기 회귀(되돌림), 자르기 도구 화면 밖 커서 사각형 멈춤(검증 중 발견), 재생·스크롤 중 타임라인 전체 그리기(보이는 영역만, 화소 비교 57/57, 500쌍 재생 중 가장 긴 멈춤 648 → 23 ms).
  - ⏳ 남음(측정됨): 구성 계획 재구성이 클립 수에 거의 제곱(2000개 117 ms, 주 스레드 밖), 재생 중 고정 부하(그리기 한 번 약 12 ms, 주 실행 루프 약 37%).
  - ✅ 프리뷰 자막 그림 메모리(설계 §49, [app/README.md](../app/README.md) §42, 자막 메모리 체크포인트 2026-10-24, 소유자 수동 관찰 포함): 그림 자르기 + 시간 창 + 캐시 LRU로 500개 +975 → +45 MB, 2000개 +3.8 GB → +62 MB(측정). 재생·탐색 중 가장 긴 멈춤 약 10~20 ms 늘어남, 실제 화면 소유자 확인 남음.
  - ⏳ 남음(측정 안 한 가설): 실행 취소 기록 상한 없음·가져오기 때 지난 기록 전체 고침, 저장·열기 일부 주 스레드, 쓰기가 막힌 채 내보내기 취소가 끝나지 않을 수 있음, 지난 프리뷰 재구성 작업을 취소하지 않음, 탐색 요청을 묶지 않음.
- ➡️ 성능 기준(O-09)과 3시간·4K 검증(E3-2~E3-6).
- ➡️ 소유자 요청(2026-10-12, 미구현, CP-01과 따로): 타임라인을 가장 작은 확대로 줄이면 시각 0부터 모든 레인의 가장 늦은 클립 끝까지가 보이는 영역 안에 끝에 작은 여백을 두고 들어오게 한다. 가로 스크롤을 그 범위가 보이게 되돌리고, 보이는 영역 크기가 바뀌어도 맞춘다. 작업 지시가 있을 때 한다.
- 현재 없는 것(2026-10-11 소스로 확인): 타임라인 썸네일, 파형 표시(목록의 파형 아이콘·소리 클립의 음량·페이드 선은 있음), 소리 레벨 미터, 재생 중 재생 헤드 따라 스크롤(끌기 중 자동 스크롤만 있음), 소리 파일만 있는 내보내기. 첫 릴리스에 필요한지는 정하지 않았다.

### S.7 첫 릴리스 필수로 정하지 않은 것

- [선택] 원 brief의 선택 후보: 자동 자막, 고급 애니메이션, 원형 스펙트럼.
- 자동으로 첫 릴리스 요구사항이 되지 않는 것(소유자, 2026-10-11): 회전, 불투명도, 전환, 키프레임, 고급 효과, 여러 개 선택, 잘라내기(Cut), 다른 프로젝트로 붙여넣기, 여러 창, 정규화·리미터, 단축키 사용자 지정.

### S.8 상업 배포 준비 [조건부]

- ➡️ 개인 사용이 성공했다고 소유자가 판단한 뒤에만(D-012): 배포 채널(O-14), 소스 코드 라이선스(O-15), 활성화(O-16), 업데이트 권한(O-17), 결제(O-18), 최종 가격(O-19), 지원 macOS·CPU 범위(O-01). 활성화·결제·라이선스 인프라는 개인 사용 단계에 넣지 않는다(D-017).

## 단계 개요

| 단계 | 이름 | 목적 |
| --- | --- | --- |
| 0 | 기획 | 요구사항·열린 질문 정리 |
| 1 | 기술 검증 | 작은 end-to-end 실험으로 핵심 통합 위험 확인, 스택 결정 |
| 2 | 편집 기반 | 프로젝트 모델, 미디어 가져오기, 타임라인 편집, undo/redo, 저장 |
| 3 | 자막 | 수동 자막 입력과 스타일·타이밍 |
| 4 | 스펙트럼 | 선택 오디오 기반 스펙트럼과 동기화 |
| 5 | 통합 내보내기 | 프리뷰와 일치하는 최종 내보내기 |
| 6 | 안정화 (개인 사용) | 오류 처리, 성능, 재연결, 3시간·4K 목표 검증 완료, 소유자 개인 사용 |
| 7 | 상업 배포 준비 (조건부) | 개인 사용 성공 후에만. 배포 채널, 라이선스, 활성화, 결제 등 |

## 0. 기획

- 내용: 제품 정의, 결정 기록, 로드맵, 개발 환경 문서 작성.
- 완료 기준:
  - [PRODUCT.md](PRODUCT.md), [DECISIONS.md](DECISIONS.md), [ROADMAP.md](ROADMAP.md), [ENVIRONMENT.md](ENVIRONMENT.md)가 작성되고 사용자가 검토했다.
  - 기술 검증에 필요한 최소 결정(O-01 최소 macOS 버전·아키텍처의 잠정안, 검증할 스택 후보)이 정리되었다.

## 1. 기술 검증 (초기 end-to-end 실험)

작고 버릴 수 있는 실험으로 가장 위험한 통합 지점을 먼저 확인한다([DECISIONS.md](DECISIONS.md) P-002). 실험 코드는 제품 코드로 간주하지 않는다. 단계별 실험 계획(E1 FHD 통합 → E2 짧은 4K → E3 길이 확대)은 [EXPERIMENT-PLAN.md](EXPERIMENT-PLAN.md)(P-006), E1의 상세 검사 방법은 [TECHNOLOGY-EVALUATION.md](TECHNOLOGY-EVALUATION.md) §6에 있다. 이 단계에서는 E1과 E2까지를 대상으로 하고, 긴 내보내기(E3)는 편집 기반이 갖춰진 뒤 진행하는 것을 제안한다.

- 실험 범위(제안):
  - 오디오 1개 + 배경 이미지 또는 영상 1개 + 자막 1개 + 단순 막대형 스펙트럼 1개
  - 프리뷰 재생과 짧은 영상 파일 내보내기
  - 오디오 클립을 트림·이동한 뒤 스펙트럼 동기화 확인
  - 내보내기 진행률과 취소 동작 확인
- 확인할 위험:
  - 프리뷰와 내보내기에서 같은 합성 경로를 쓸 수 있는지, 결과가 일치하는지
  - 오디오 분석(FFT 등) 결과를 타임라인 시간과 프레임 단위로 정확히 맞출 수 있는지
  - 자막 텍스트 렌더링(한글 포함)이 프리뷰와 내보내기에서 같은지
  - 목표 길이 영상에서의 메모리·처리 시간 (O-09 결정에 참고)
- 진행 상황(2026-10-10): E1-a(헤드리스 FHD 합성·내보내기, A-001)와 E1-b(실제 `AVPlayer` 프리뷰 통합, A-002)를 실행했다. E1-b는 첫 소유자 관찰에서 화면 표시가 실패해 수정했고, 수정된 창은 소유자 재확인에서 정성적으로 통과했다. 끝 프레임 유지(D-018)를 구현했고 소유자 재확인도 통과해 E1을 완료했다(2026-10-10). 범위는 시험한 Mac의 짧은 FHD 통합이며, 높은 부하의 프레임 누락은 안정화 단계 후속 과제다. 결과는 [experiments/e1-fhd/README.md](../experiments/e1-fhd/README.md). E2(짧은 4K 컷 편집, A-003)는 2026-10-10 실행했다: 헤드리스 검사 통과, 프리뷰 재생 시작 현상 완화(관찰), 변경 뒤 1회 관찰된 소스 프레임 불일치는 해결되지 않음, 소유자 화면 관찰은 정성적 통과, E2 미완료([experiments/e2-4k/README.md](../experiments/e2-4k/README.md)). E3-1(10분 FHD, A-004)은 2026-10-10 실행해 완료했다: 실행 완료, 정확도 통과(수정된 검사 기준), 소유자 정성 관찰 정상, 범위는 시험한 Mac의 10분 FHD 첫 실행([experiments/e3-fhd-10min/README.md](../experiments/e3-fhd-10min/README.md)). E3-2 이후는 미착수다(§S.2).
- 완료 기준:
  - 실험 결과(성공/실패, 측정값, 발견한 제약)가 문서로 정리되었다.
  - 기술 스택과 아키텍처(O-02)에 대한 제안이 근거와 함께 작성되고, 사용자가 결정했다. (비교 자료: [TECHNOLOGY-EVALUATION.md](TECHNOLOGY-EVALUATION.md))

## 2. 편집 기반

- 편집기 UI 첫 계획(제안, 미승인): [EDITOR-PLAN.md](EDITOR-PLAN.md). 소유자 방향(2026-10-10)에 따라 이 단계의 UI 작업은 장시간 실험(E3-2 이후)과 나란히 진행할 수 있다. M1(A-005~A-009)은 2026-10-10 완료했고(30 fps·1080p 이하 입력과 FHD 출력에 한함, [app/README.md](../app/README.md) §11), 그 뒤 작업 승인별로 입력 호환·진행 표시·레인·저장·열기·여러 레인·변형·클립 소리·복사·붙여넣기를 구현했다. 현재 상태와 남은 항목은 §S.3·§S.4.
- 내용: 프로젝트 데이터 모델, 미디어 가져오기(영상·이미지·오디오), 타임라인(트림·분할·이동·복사·붙여넣기·삭제), undo/redo, 프로젝트 저장/열기, 프리뷰 재생. 음악 영상과 일반 컷 편집(D-014) 모두에 쓰이며, 일반 컷 편집의 추가 범위는 O-13 결정에 따름.
- 완료 기준:
  - R-01~R-03, R-40, R-41이 동작한다.
  - 편집 후 원본 미디어 파일이 변경되지 않음을 확인했다.
  - 저장 → 다시 열기 후 타임라인이 동일하다.
  - 핵심 편집 동작에 대한 자동 테스트가 있다.

## 3. 자막

- 내용: 자막 입력, 표시 구간, 폰트·크기·색상·정렬·위치 조정, 프리뷰 표시.
- 완료 기준:
  - R-20, R-21이 동작한다. (DR-02, DR-07 채택 시 undo/redo 포함과 한글 표시도 확인)
  - 자막 타이밍이 프리뷰에서 지정한 구간과 일치한다.

## 4. 스펙트럼

- 내용: 오디오 선택, 스펙트럼 렌더링. 초기 모양과 컨트롤 항목은 O-05 결정에 따름.
- 완료 기준:
  - R-10~R-12가 동작한다. (DR-05, DR-06, DR-09 채택 시 함께 확인. 소스 세부 동작은 O-12 결정에 따름)
  - 오디오 클립 트림·이동 후에도 스펙트럼이 해당 오디오와 동기화됨을 테스트로 확인했다.

## 5. 통합 내보내기

- 내용: 영상·이미지·오디오·자막·스펙트럼을 합성한 최종 내보내기. 진행률, 취소, 실패 처리.
- 완료 기준:
  - R-30, R-31이 동작한다.
  - 같은 프로젝트의 프리뷰와 내보낸 결과가 구성·타이밍 면에서 일치함을 비교 절차(예: 특정 프레임 비교, 오디오 오프셋 측정)로 확인했다.
  - 취소·실패 시 원본 미디어가 변경되지 않는다(R-40). 불완전한 출력 파일 처리, 원인 안내, 기존 출력 파일 보호는 DR-03, DR-04, DR-10 채택 시 확인.
  - 일치 판정 기준(O-11)이 결정되어 적용되었다.
  - 출력 포맷·해상도·프레임레이트 정책(O-03, O-04)이 결정되어 반영되었다.

## 6. 안정화

- 현재 열린 문제 목록은 §S.6.
- 내용: 누락 미디어 재연결, 오류 메시지, 성능 개선, 지역화(O-07). 접근성 지원 범위는 미정(O-10). 대상은 소유자의 개인 사용(D-011)이다.
- E1에서 넘어온 후속 과제(소유자 결정 2026-10-10, E1 차단 요소 아님): 높은 부하에서의 프리뷰 프레임 누락. 합성기 요청·전달 버퍼·실제 화면 표시를 구분해 조사한다([experiments/e1-fhd/README.md](../experiments/e1-fhd/README.md) §6.7). 해결되었다고 보지 않는다.
- 완료 기준:
  - R-42가 동작한다.
  - [EXPERIMENT-PLAN.md](EXPERIMENT-PLAN.md) E3의 3시간 4K 복합 케이스를 포함한 길이 확대 검사를 통과했다. 통과 전에는 3시간·4K 지원을 주장하지 않는다.
  - 성능 기준(O-09)이 결정되었고 이를 만족한다.

## 7. 상업 배포 준비 (조건부)

- 전제: 소유자가 개인 사용이 성공했다고 판단한 경우에만 진행한다(D-012).
- 내용: 배포 채널(O-14), 소스 코드 라이선스(O-15), 활성화(O-16), 업데이트 권한(O-17), 결제(O-18), 최종 가격(O-19), 지원 macOS·CPU 범위(O-01)의 검증된 호환성 확보.
- 라이선스 인프라는 이 단계 전에는 구현하지 않는다(D-017).
- 완료 기준: 위 항목이 결정되어 반영되었다.

## 선택 후보 (일정 미배정)

자동 자막, 고급 애니메이션, 원형 스펙트럼은 첫 릴리스 확정 범위가 아니다. 포함 여부는 별도로 결정한다.
