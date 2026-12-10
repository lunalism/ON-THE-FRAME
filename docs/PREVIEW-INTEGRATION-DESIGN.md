# 제품 Preview 통합 설계 — encodedDomain 공유 프레임 경로

- **작업:** SP-EXPORT-E4D-V32-CHECKPOINT-AND-PRODUCTION-PREVIEW-DESIGN-157 (2026-11-30), 승인 반영 SP-EXPORT-E4D-P1-PRODUCTION-PREVIEW-MINIMAL-INTEGRATION-158
- **상태:** task 157 설계 초안에 task 158 소유자 결정(O-1~O-13, D-051)을 반영했다. **승인된 범위는 P1 구현(소스 작성)뿐이다.** 컴파일·빌드·시험 실행·앱 실행, 기본 경로 활성화, overlay·Export 통합은 승인되지 않았다. 아래 §0이 이 문서의 현행 승인 상태다. §1–§22는 task 157 설계 기록이며, §0과 충돌하면 §0이 우선한다. task 159–162 Engine 검증 결과는 §0.5, task 163 취소 안전 검토는 §0.6(당시 제안), task 164 취소 장부 구현과 Engine 검증은 §0.7, task 165–166 DEBUG 앱 빌드·실행은 §0.8, task 167 P2 진단 계측은 §0.9, task 168–169 계측 Engine 검증은 §0.10, task 170 앱 빌드는 §0.11, task 171 앱 실행 확인과 진행 방침은 §0.12, task 172 활성 P1 종료는 §0.13, task 173 Preview/Reader parity 설계는 §0.14(task 174 승인), task 174 하네스 구현은 §0.15, task 175 정리·빌드는 §0.16, task 176 SD709 parity 실행은 §0.17, task 176 수락·Reader 경로 취소 증거는 §0.18, task 177 실제 미디어 프로필 설계는 §0.19(task 178 승인), task 178 프로필 구현은 §0.20, task 179 빌드는 §0.21, task 180 SD709 회귀는 §0.22, task 181 mono09 실행(NOT_RUN)은 §0.23, task 182 오디오 레인 수정은 §0.24, task 183–185 조건부 검증은 §0.25, task 186 반복 표본 계약 검토는 §0.26, task 187–190 구현·검증 순서는 §0.27, task 191–194 Reader 타이밍 진단과 원본 충실도 관문은 §0.28, task 195 P1 수락 준비·Release 검증 설계·P3 회귀·충실도 로드맵은 §0.29, task 196 Release 빌드 R1 결과는 §0.30, task 197 임시 RSS 한도 Release R1·R2는 §0.31, task 198 Release 정적 격리 검증은 §0.32, task 199 R3 Release 실행 확인은 §0.33, task 200–201 R3 완료와 Engine 전체 회귀는 §0.34, task 202 Engine 회귀 계약과 실패 조사는 §0.35다.
- **근거 시점:** `feature/spectrum-effects` @ `ab70a10`(task 157 커밋 B). 아래 코드 위치는 이 커밋의 소스를 읽어 확인했다. 빌드·실행·시험은 하지 않았다.
- **표기:**
  - **[확인]** 소스에서 직접 확인한 현재 동작
  - **[소스 근거]** 소스로 뒷받침되지만 실행으로 확인하지 않은 동작
  - **[제안]** 이 문서가 제안하는 구조
  - **[가정]** 확인하지 않은 전제
  - **[열린 질문]** 아직 답이 없는 질문
  - **[소유자 결정]** 소유자 승인이 필요한 항목
- **경로:** 코드 위치는 `app/` 기준이다. `E/`는 `app/Engine/Sources/OnTheFrameEngine/`이다.

## 0. 소유자 승인과 P1 확정 사항 (2026-11-30 KST, task 158, D-051)

### 0.1 소유자 결정

| ID | 결정 | 상태 |
| --- | --- | --- |
| O-1 | 통합 경계 B2와 P1 범위 채택 | **승인** |
| O-2 | overlay 색 변환식(구조 R 대 SharedFrameCore) | **미룸.** P4 전에 실제 비교 뒤 결정한다 |
| O-3 | 필요한 공유 렌더링 기능을 Release에서 쓸 수 있는 Engine 코드로 옮김 | **조건부 승인.** 렌더링 동등성을 보존하고 DEBUG 진단을 분리해야 한다 |
| O-4 | 적격성과 기존 경로 fallback | **승인.** 제한된 내부 P1 범위에서만 |
| O-5 | overlay 이중 구조 | **미룸.** P4에서 결정한다 |
| O-6 | DEBUG 실행 인수 활성화 플래그 | **승인.** 기본 동작은 기존 Preview다 |
| O-7 | Export 어댑터 통합 | **미룸.** P5에서 결정한다 |
| O-8 | 통제된 P1 fixture를 먼저 쓰고, 실제 미디어는 이후 단계에서 확인 | **승인** |
| O-9 | 생명주기와 generation 안전성은 P1 구현의 필수 조건 | **승인** |
| O-10 | 이 문서 갱신과 별도 로컬 문서 커밋 | **승인** |
| O-11 | P1 구현과 관련 시험 소스 작성만 | **승인** |
| O-12 | 컴파일, 빌드, 컴파일이 필요한 시험, 앱 실행 | **별도 승인 필요** |
| O-13 | push 하지 않음 | **유지** |

이 승인은 다음을 허용하지 않는다: 제품 기본 경로 활성화, 공개 Spectrum Export, 새 미디어 지원, overlay 통합, 기존 gate 제거. P1 구현은 커밋하지 않는다.

### 0.2 확정된 P1 범위

1. **B2가 승인된 경계다.** 엔진 어댑터가 기존 `PlannedComposition`을 받아 대체 video composition을 만든다.
2. **P1은 base 영상만 다룬다.**
3. **기존 `CompositionPlanner`가 계속 정본이다.** 어댑터는 계획 규칙을 다시 구현하지 않는다.
4. **기존 Preview가 기본 경로다.**
5. **DEBUG 실행 인수**로만, 명시적으로 적격한 미디어에 대해 P1을 켤 수 있다.
6. **기존 경로 fallback은 계획 단계나 item 생성 때의 선택으로만 허용한다.** 재생 중인 item 안에서 경로를 바꾸지 않는다.
7. 실제 자막·Spectrum 합성은 바뀌지 않는다(CALayer 유지).
8. Export는 바뀌지 않는다.
9. D2는 조건부로 남는다.
10. D6는 최종 제품 정책으로서 OPEN으로 남는다.
11. **생명주기와 generation 안전성은 필수 구현 요건이다.** 나중에 고칠 정확성 요건이 아니다. P2는 그 안전 장치의 런타임 검증이다.
12. P1의 런타임·컴파일 검증은 별도로 승인되는 작업으로 미룬다.

### 0.3 필수 보완 사항

- **렌더링 수식을 따로 복제하지 않는다.** P1의 색 수식은 기존 Release 컴파일 대상인 `SourceColorNormalizer.render`(`E/SourceColorNormalizer.swift`) 하나만 쓴다. P1은 overlay가 없으므로 `FrameCore.render`에 snapshot 없이 들어간 경우와 같은 호출이다(`E/SharedFrameCore.swift:54-64`).
- **과거 DEBUG 증명 구현과 그 검증 결과를 기준선으로 보존한다.** `SourceNormalizedComposition.swift`, `SharedFrameCore.swift`, `SharedPlaybackProofSelfTest.swift`는 바꾸지 않는다. task 155가 실제로 시험한 소스가 그대로 남는다.
- **렌더링 기능과 진단을 분리한다.** Release 합성기에는 `SourceNormalizationLog`, inspector hook, 증거 기록기를 두지 않는다.
- **AVFoundation이 모든 늦은 callback을 자동으로 무해하게 만든다고 가정하지 않는다.** 우리 코드가 보장하는 부분과 framework에 의존하는 부분을 구분하고, framework 의존 부분은 P2에서 검증한다.
- **item 안에서 렌더링 경로를 조용히 바꾸지 않는다.** 프레임 단위 fallback은 없다.
- **지원 미디어 범위를 넓히지 않는다.** P1 적격 범위는 기존 가져오기 범위의 부분집합이다.
- **P1의 Preview/Reader 일치를 제품 Preview/Export parity의 증거로 쓰지 않는다.**

### 0.4 task 158 구현 전 소스 확인으로 바뀐 판단 [확인]

- **(L-3 갱신) 큐 비우기는 framework 계약이다.** SDK 헤더(`AVVideoCompositing.h`, macOS SDK 26.5)는 `cancelAllPendingVideoCompositionRequests`를 받은 합성기가 "모든 대기 요청을 취소(`finishCancelledRequest`)하거나 처리 완료할 때까지 반드시 block"하라고 명시한다. 그래서 동기 비우기를 없애지 않는다.
  - 대신 대기 시간을 줄인다. 아직 시작하지 않은 요청은 렌더 전 generation 검사로 바로 취소 완료된다. (task 159 정정: 그래도 기다림이 렌더 1회로 제한되지는 않는다. 대기 요청마다 완료 처리와 스케줄링 비용이 더해진다. §0.6)
  - 합성기 큐에서 호출되면 자기 자신을 기다리는 교착이 생기므로, 그 경우는 비우기를 건너뛴다.
  - 잠금은 `finish`·큐 비우기를 호출하는 동안 잡지 않는다.
  - 실제 정지 시간과 호출 스레드는 P2에서 측정한다.
- **어댑터가 만든 composition은 Export에 도달하지 않는다.**
  - `ProjectStore.currentPlan`은 계속 planner 출력을 담는다. P1 video composition은 설치한 `AVPlayerItem`에만 붙인다.
  - Export는 시작할 때 `CompositionPlanner.plan`을 새로 호출한다(`OnTheFrame/ProjectStore.swift:2896`).
- **자막·Spectrum이 있는 계획도 P1 적격 대상이다.** P1 video composition은 overlay를 그리지 않고, Preview overlay는 기존 CALayer가 그린다. DEBUG 어댑터가 이 둘을 거부한 이유는 Export 진단용이었기 때문이다.
- **P1 적격 범위(보수적, task 155 fixture 증거에 맞춤):**
  - H.264(`avc1`)만
  - 트랙 형식 설명에 원색·전달·행렬·range 4가지가 모두 명시
  - BT.709/BT.709/BT.709, video range만
  - bit depth 표기가 있으면 8
  - 계획 전체가 하나의 선언
  - instruction마다 영상 layer 1개 이하
  - transform·opacity·crop ramp 없음
  - 축 정렬 양수 배율과 정수 이동
  - 1920×1080, 1/30
  - SMPTE-C/601은 단위 시험 수준 증거뿐이므로 P1에서 제외한다(D6 OPEN 유지).
- **실제 미디어:** 통제된 fixture(task 117 독립 fixture, 생성 parity fixture)를 먼저 쓴다. 실제 미디어는 이후 단계에서 있는지와 승인 여부를 확인한다(O-8).

### 0.5 Engine 검증 결과 (task 159–162, 2026-11-30) [확인]

각 작업은 소유자 승인 아래 guarded SwiftPM 실행을 1회씩 했다(`--build-system native`, 단일 작업, 0.5초 자원 감시). 증거는 `/Volumes/Data/ON-THE-FRAME-Builds/Results/SpExportE4d-P1Engine-T159-01`~`T162-01`에 있다.

| 작업 | 결과 |
| --- | --- |
| 159 | Engine 모듈은 컴파일됐다. 시험 대상은 시험 파일의 `XCTUnwrap(try await …)` 오류 4개로 컴파일 실패. 실행 0/37. |
| 160 | 위 오류 4개를 고쳤다. 적격성 보정: transform은 instruction 구간 전체를 ramp 순회로 확인하고, opacity·crop은 레이어에 값이 하나라도 있으면 거부, non-finite 기하와 시간 범위도 거부. 회귀 시험 5개 추가. 42개 실행, 2개 실패(동등성 1, 오래된 버전 시험 1). |
| 161 | 진단: P1 = DEBUG S1. 직접 경로와의 차이는 출력 버퍼 할당이 아니라 **원본 버퍼 CbCr 차이**에서 왔다. 합성기가 받은 원본은 독립 기준값과 같았다. 버전 시험 정정: `currentVersion+1` → `newerVersion`, 형식 9 → `unsupportedVersion(9)`. |
| 162 | **42/42 통과, 건너뜀 0.** 직접 경로의 원본을 `alwaysCopiesSampleData = false`로 디코딩하면 frame 5·15에서 `ref-SD709.yuv`와 정확히 같다(Y·CbCr). 기본값(`true`)으로 디코딩하면 Y는 같고 CbCr 1,242/153,600 바이트가 다르다(최대 27). P1 = 직접 Normalizer = DEBUG S1(가시 바이트 동일). |

- **범위:** 통제된 SD709 fixture의 Engine 수준 증거다. 앱 통합 컴파일, 앱 실행, Release, 실제 미디어, overlay, Preview/Export parity는 증명하지 않는다.
- **Reader 디코딩 발견:** 바꾼 설정은 `alwaysCopiesSampleData` 하나뿐이었고, 차이가 재현됐다(가설 지지). 왜 AVFoundation 내부에서 그렇게 되는지는 **확인하지 않았다**. 이것을 제품 디코딩 정책으로 일반화하지 않는다.
- **앞으로의 규칙 [제안]:** Preview/Export parity 시험이나 동등성 시험에서 Reader 디코딩을 기준으로 쓸 때는, 먼저 그 디코딩이 독립 기준값과 정확히 같은지 단언한다.
- **남은 항목:** bit depth 표기가 없는 경우, ramp 순회의 남은 한계(원점 앞의 ramp, 마지막 `set…(at:)` 구간이 +∞로 표현된다는 가정), 취소 안전(§0.6).

### 0.6 P1 취소 안전 검토 (task 163, 2026-11-30) [소스 근거 + 제안]

읽기 전용 검토다. 구현·컴파일·실행은 하지 않았다. 대상은 `E/SharedFramePreview.swift`(task 160 후보, SHA-256 `360447cd…`)다. **현행 상태: 아래 "현재 구현"과 "최소 수정안"은 task 163 시점의 기록이다. 수정안은 task 164에서 구현됐다(§0.7). 아래 행 번호는 task 160 후보 기준이다.**

**framework 계약 (SDK 26.5 `AVVideoCompositing.h`) [확인]:**
- `cancelAllPending…`(:159-164): 대기 요청을 모두 취소 완료하거나 처리 완료할 때까지 **block해야 한다**.
- `startVideoCompositionRequest`(:141-155): 앞 요청이 끝나기 전에 다시 호출될 수 있다.
- **문서화되지 않은 것:** 어느 스레드에서 호출되는지, `start`와 `cancel`이 동시에 올 수 있는지, `finish…`를 어느 스레드에서 불러야 하는지. 이 세 가지는 [가정] 또는 runtime 확인 대상이다.

**현재 구현 [확인]:**
- `startRequest`(:442-450): generation 캡처 → `queue.async`. 큐에서 `resolve`(렌더 전후 검사) → `deliver`.
- `cancelAllPending…`(:452-456): `generation.invalidate()` → 합성기 큐 위면 바로 return, 아니면 `queue.sync {}`.

**A. 같은 큐에서의 취소**
- P1 코드는 큐 안에서 취소를 부르지 않는다 [확인]. 이 분기에 들어가는 경우는 framework가 `finish…` 안에서 동기로 취소를 부를 때뿐이다 [가정, 문서 없음].
- 그때 return하면, 큐에 이미 쌓인 다른 요청은 **취소 반환 뒤에** "취소"로 완료된다. 헤더의 "block until" 문구와 맞지 않는다. 그렇다고 기다리면 자기 큐를 `sync`로 기다리는 교착이 된다.
- 판정: **framework 의존 불확실성.** 지금의 구현으로는 두 요구(반환 전 완료, 교착 없음)를 동시에 만족할 방법이 없다.

**B. 요청 수락 경합**
- 캡처(:443)와 `queue.async`(:445) 사이에 원자성이 없다 [확인, 구현상의 빈틈].
- 순서 예: `start`가 캡처 → `cancel`이 invalidate와 `queue.sync {}` 완료 후 반환 → `start`가 그제야 enqueue. 이 요청은 취소 반환 **뒤에** 완료된다.
- 이 순서가 실제로 일어나는지는 framework가 두 호출을 동시에 보내는지에 달려 있다 [문서 없음].
- 완료는 그래도 정확히 1회다.

**C. 취소 지연**
- 대기 비용 = 진행 중인 렌더 1회 + (대기 요청 수 × (lock 2회 + `finishCancelledRequest`)) + GCD 스케줄링 + framework가 `finish…` 안에서 하는 일. **렌더 1회로 한정되지 않는다.**
- 렌더는 전용 큐에서 하고 메인 actor를 쓰지 않는다 [확인]. 하지만 `cancel`이 메인 스레드에서 불리면 그만큼 UI가 멈춘다. 호출 스레드는 미관측이다.

**최소 수정안 [제안] — 권고 B (좁은 보정 구현 필요):**
- 직렬 렌더 큐, 인스턴스별 상태, 렌더 수식, `resolve`는 유지한다. 바꾸는 것은 "수락·취소 장부"뿐이다.
- **장부 (`SharedFrameCompositorGeneration` 확장 또는 새 `SharedFrameRequestAdmission`):** 하나의 `NSLock` 아래 다음을 둔다.
  - `generation`
  - `nextID`
  - `pending: [UInt64: 요청]`(수락했지만 아직 큐가 가져가지 않은 요청)
  - 시험할 수 있도록 요청 타입은 `SharedFrameCompletion`에 대해 제네릭으로 둔다.
- **`startRequest`:**
  - lock 안에서 id를 발급하고, `pending`에 넣고, generation을 캡처한다.
  - lock 밖에서 `queue.async`.
  - 큐 closure는 lock 안에서 `pending.removeValue(id)`로 **소유권을 가져간다**. 없으면(이미 취소됨) 아무것도 하지 않는다.
  - 가져갔으면 지금처럼 `resolve` → `deliver`.
- **`cancelAllPending…`:**
  - lock 안에서 generation을 올리고 `pending`을 통째로 꺼낸다.
  - lock 밖에서, 호출한 스레드에서 각 요청에 `finishCancelledRequest()`를 부른다.
  - 그다음, 큐 위가 아니면 `queue.sync {}`로 진행 중인 1건(소유권을 이미 가져간 요청)만 기다린다. 큐 위라면 진행 중인 요청은 호출자 자신의 완료 처리 중이므로 기다릴 것이 없다.
- **보장 [소스 근거]:**
  - 요청 하나의 소유권은 lock 아래에서 큐 아니면 취소 중 정확히 한 곳으로만 간다. 그래서 완료는 정확히 1회다.
  - 취소 전에 수락된 요청은 모두 취소 반환 전에 완료되거나 처리 완료를 기다린다(A·B 해결). 취소 뒤에 수락된 요청은 새 generation으로 정상 처리된다.
  - lock은 하나이고, `finish…`·`queue.sync`·렌더 중에는 잡지 않는다. 그래서 lock 순환이 없다.
  - 대기 요청은 큐를 거치지 않고 즉시 완료되므로 지연은 렌더 1건 + 완료 호출 N회로 줄어든다(C 완화).
  - 앱 상태는 건드리지 않는다.
- **남는 가정:** `finishCancelledRequest`를 렌더 큐가 아닌 취소 호출 스레드에서 불러도 된다는 것. 헤더에 제약은 없지만 명시적인 허용도 없으므로 runtime으로 확인한다. 진행 중인 렌더는 끊을 수 없다.
- **고칠 위치:** `SharedFrameCompositorGeneration`(:372-377), `SharedFramePreviewCompositor.startRequest`(:442-450), `cancelAllPendingVideoCompositionRequests`(:452-456), `SharedFramePreviewRequestBox`(:486). `resolve`·`deliver`·`compose`·`ProjectStore`는 바꾸지 않는다.

**앞으로의 검증 [제안, 실행 안 함]:**

| 항목 | 결정적 단위 시험(장부를 직접, 가짜 completion 사용) | 실제 AVFoundation runtime(P2) |
| --- | --- | --- |
| 렌더 전·중 취소 | 큐가 소유권을 가져가기 전 취소 → 취소 1회. 렌더 뒤 generation 다름 → 취소 1회 | seek 폭주 중 완료 집계 |
| 수락과 취소 동시 | 많은 스레드에서 `admit`/`cancelAll`을 섞어 호출 → 요청마다 완료 정확히 1회, 취소 반환 시 `pending` 비어 있음 | 실제 호출 스레드 기록 |
| 렌더와 완료 사이 취소 | `resolve`가 렌더 후 generation 검사로 취소 | 늦은 완료 관측 |
| 재진입·같은 큐 취소 | 큐 closure 안에서 `cancelAll` 호출 → 교착 없음, 나머지 즉시 취소 | framework가 재진입하는지 관측 |
| 대기 요청 여러 개, 반복 취소 | N개 수락 후 연속 취소 → 모두 1회씩 | 편집·Undo 반복 |
| item 교체와 늦은 완료 | 해당 없음(framework) | item 분리 뒤 화면·상태 변화 없음 |
| 지연과 UI 응답 | 해당 없음 | 취소 호출 스레드, block 시간, 메인 스레드 정지 측정 |

결정적 시험은 장부 논리만 증명한다. AVFoundation 취소 안전은 runtime 증거로만 확인한다.

### 0.7 취소 장부 구현과 Engine 검증 (task 164, 2026-11-30) [확인 + 소스 근거]

소유자 승인 아래 §0.6 수정안을 구현했다. 후보: `E/SharedFramePreview.swift` SHA-256 `a355acc6…`(task 162 대비 +136/−20), `SharedFramePreviewTests.swift` `0d2897ec…`(+228/−0). `ProjectStore.swift`, 적격성, `resolve`·`deliver`·`compose`, 렌더 수식은 바꾸지 않았다.

**구현 (`SharedFrameRequestLedger<Request>`) [확인]:**
- 하나의 `NSCondition` 아래 generation, 요청 목록(수락했고 종료 호출이 아직 **반환되지 않은** 요청), `provablyEntered`를 둔다.
- 상태: `pending` → `rendering(스레드)` → `finishing(스레드)`, 또는 `pending` → `cancelQueued` → `finishing(스레드)`. 종료 호출이 반환된 뒤에만 목록에서 지운다.
- `finishing`으로의 전이는 lock 아래에서 한 상태로부터만 일어나므로 종료 호출은 요청마다 1회다.
- **취소 기준 시점:** `cancelAll`이 lock을 잡고 generation을 올리는 순간. 그때 목록에 있던 요청이 그 호출의 책임이다. 각 요청이 종료 호출을 반환했거나, 그 요청을 끝내는 스레드가 다시 `cancelAll`에 들어와 종료 호출 안에 있음이 증명될 때만 반환한다.
- 호출 전인 `cancelQueued` 요청은 먼저 도달한 취소(바깥·중첩·다른 스레드)가 직접 끝낸다. 자기 스레드의 렌더 중에 재진입한 취소는 그 요청을 넘겨받아 취소 완료하고, 렌더 경로는 전달하지 않는다.
- 렌더·종료 호출·대기 중에는 lock을 잡지 않는다. `queue.sync`, 같은 큐 조기 반환, timeout은 없다.
- 합성기: `startRequest`는 `ledger.admit` 뒤 `queue.async { ledger.process(…) }`. `cancelAllPending…`은 `ledger.cancelAll { $0.finishCancelledRequest() }`. 제품 코드는 `SharedFrameCompositorGeneration`을 더 쓰지 않는다(기존 시험과 음성 대조용으로 남김).

**Engine 검증 [확인]:** guarded `swift test` 1회(native, 단일 작업). **52/52 통과, 건너뜀 0**(P1 31, Normalizer 6, Export 회귀 15). 기존 렌더링 바이트 일치(P1 = 직접 Normalizer = DEBUG S1)도 그대로 통과했다. 새 시험 10개:
- 음성 대조 1개: 원래 설계의 두 조기 반환(수락 경합, 같은 큐)을 원래 타입으로 재현한다.
- 장부 시험 9개: 늦은 제출, 대기 여러 개와 반복 취소, 렌더 중 취소, 다른 스레드 종료 호출 대기, 동시 취소의 넘겨받기와 대기, 렌더 중 같은 큐 재진입, 종료 호출 안 재진입(성공·취소), 두 스레드 교차 재진입, 취소 중 수락.
- 모든 시험이 마지막에 `outstandingCount == 0`을 단언한다.
- 증거: `/Volumes/Data/ON-THE-FRAME-Builds/Results/SpExportE4d-P1Engine-T164-01/`(manifest `b8a0ff51…`).

**범위:** 가짜 요청을 쓴 장부 수준의 결정적 증거다. 실제 AVFoundation 계약 준수의 증거가 **아니다**.

**P2 필수 runtime 검증 [열린 질문]:**
- 실제 취소 호출 스레드
- 수락과 취소가 동시에 오는지
- 같은 큐·다른 스레드 재진입이 실제로 일어나는지
- `provablyEntered`(종료 호출 안에 있음) 판단과 실제 반환 시점의 관계
- 재진입 취소가 요청을 끝낸 뒤 렌더 경로가 그 요청의 접근자(`sourceFrame`, `newPixelBuffer`)를 써도 안전한지
- 취소 호출 스레드에서 `finishCancelledRequest`를 부르는 것을 framework가 받아들이는지
- 취소 block 시간과 UI 응답
- item 교체와 늦은 완료의 격리
- CIContext와 자원 수명

bit depth 표기가 없는 경우와 ramp 순회의 남은 한계도 계속 열린 항목이다.

### 0.8 DEBUG 앱 빌드와 실행 확인 (task 165–166, 2026-11-30) [확인]

- **task 165:** guarded DEBUG 앱 빌드 1회. **BUILD SUCCEEDED**, 새 경고 없음. `ProjectStore` P1 통합이 앱 구성에서 처음 컴파일됐다. 컴파일러 RSS 표본 최대 1225.4 MiB(getrusage 1234.1 MiB, 한도 1280 MiB, 여유 작음). 실행 파일 `64336759…`.
- **task 166:** 소유자가 직접 조작한 실행 2회(P1 꺼짐 A, `-OTFProductionPreviewP1` 켜짐 B). 분리 저장소(`-OTFLayoutSuite … -OTFLayoutReset`) 사용. fixture: SD709(적격), SD601(부적격), 소유자 실제 영상 `09 モノクロ.mp4` 사본.
  - 실제 영상: H.264 Main 8-bit, 1920×1080, 29.97 fps, 324.59초, SPS VUI 709 video range, colr box 없음.
  - 소유자 수동 확인: 두 세션 모두 정상(재생·일시정지·재개·seek·분할/트림·Undo/Redo·끝까지 재생·잔상 없음). B에서 A와 눈에 띄는 차이 없음.
  - 경로 증거(간접, 소유자 승인 `sample <pid> 3`): B의 실제 영상(편집 전·후)과 SD709에서 `SharedFramePreviewCompositor.compose` → `SourceColorNormalizer.render` 활동. A 전체와 B의 SD601에서는 없음. colr box가 없는 실제 영상도 실행에서 P1 경로로 관측됐다.
  - **관측하지 못한 것:** 설치 경로 기록과 fallback 사유(NOT_OBSERVABLE — 이 빌드는 기록·로그를 내보내지 않음), 앱 안의 Preview/Reader 바이트 일치(NOT_VERIFIED).
  - **증거 수집 한계:** 세션 A의 로그 수집이 실패했다. zsh 내장 `log` 명령이 `/usr/bin/log`를 가렸다. 세션 B는 `/usr/bin/log`로 수집했다(327줄, error·fault 0).
  - **소유자 관찰:** 두 세션 모두 stack 표본 수집을 시작한 직후 짧은 오디오 끊김(crackle)이 들렸다. B에서는 여러 번 관찰했다. 표본 수집의 간섭이 **의심되지만 확인되지 않았다**. 나중에 표본 수집 없는 일반 재생과 비교한다.
- 증거: `Results/SpExportE4d-P1AppBuild-T165-01/`(manifest `ca54780a…`), `Results/SpExportE4d-P1Runtime-T166-01/`(manifest `df02e3b7…`).

### 0.9 P2 생명주기 진단 계측 (task 167, 2026-11-30) [구현, 미컴파일·미실행]

**켜는 방법:** DEBUG 빌드에서 실행 인수 `-OTFPreviewDiagnostics`를 줄 때만 동작한다. 없으면 기록·로그를 하지 않는다(조건 분기만 남음). Release에는 진단 코드가 없다. 로그는 `dev.ontheframe.app` / category `p1`이다. 시각은 `DispatchTime` uptime 나노초(단조 증가)다.

**경로 기록 (`ProjectStore`):**
- `installed item=<id> generation=<g> p1Flag=<bool> hasVideo=<bool> path=<경로와 사유> t=<uptime>`: `replaceCurrentItem` 직후, `installedPreviewRenderPath`(지금 항목과 식별이 같을 때만)를 기록한다. 경로는 `legacyFlagDisabled`, `legacyIneligible(사유·설명)`, `legacyAdaptationFailed(설명)`, `sharedFrameP1(요약)`이다.
- `stale P1 selection dropped generation=… current=… path=…`
- `item detach reason=<replace | nil:unsupportedContent | nil:missingMedia | nil:emptyTimeline | appWillTerminate> item=<id> t=…`: 항목이 빠지기 직전(4곳)과 앱 종료 때.
- 적응 실패는 기존 error 로그(`P1 adaptation failed`)를 그대로 쓴다.

**합성기·장부 기록 (`SharedFramePreview.swift`):**
- `compositor created id=… t=…`, `compositor detached(<reason>) …`, `compositor released …`(deinit): 각 요약은 normalizer/CIContext 생성 시각과 장부 카운터를 담는다.
- 카운터: admitted, admittedDuringCancellation, admittedAfterDetach, claimed, claimRefused, enteredByRender, enteredByCancellation, returned, returnedAfterDetach, outstanding, renderOutcomes[composed,cancelled,failed], unknownTerminalReturns, stolenFromOwnRender, discardedRenders, accessorCallsAfterTerminal, cancelCalls, onMain, maxConcurrentCancels, waits, reentrantInsideTerminal, reentrantInsideRender, provablyEnteredMarks, returnsRelyingOnProvable[same,other], cancelNs[max,mainMax,total].
- 이벤트(인스턴스마다 최대 256개, 넘으면 `eventsDropped`로 센다): `cancel …`(스레드, 책임 수, 직접 취소 수, provable 의존, ns, 동시 수), `steal …`, `provablyEntered … reason=…`, `admit … duringCancellation`, `discardedRender …`.
- 즉시 error 로그(이상 징후): `ANOMALY terminal return … not in the ledger`(중복·미지 완료), `ANOMALY render … discarded …`(재진입 취소 뒤 렌더 결과 폐기, 완료 뒤 접근자 호출 수).
- 카운터는 장부의 기존 lock을 이미 잡고 있는 지점에서만 갱신한다. 새 lock, callback, lock을 잡은 채 로그 쓰기는 없다. 접근자 시각은 합성기 큐 안에서만 쓴다.

**P2 요구사항과 관측 수단:**

| P2 요구사항 | 관측 수단 | 한계 |
| --- | --- | --- |
| 실제 취소 호출 스레드 | `cancel … main=`, onMain | 메인 여부만, 스레드 정체는 아님 |
| 수락과 취소 동시 | admittedDuringCancellation, maxConcurrentCancels | — |
| 같은 큐·다른 스레드 재진입 | reentrantInsideTerminal·InsideRender, returnsRelyingOnProvable[same,other] | 발생할 때만 관측 |
| `provablyEntered`와 실제 반환 | provablyEntered 이벤트와 그 뒤 returned 카운트 | framework 내부 반환 시점은 모름 |
| 재진입 취소 뒤 접근자 사용 | discardedRenders, accessorCallsAfterTerminal | 접근자 **시작** 시각 기준. 안전성 자체는 관측 불가 |
| 취소 스레드의 `finishCancelledRequest` | enteredByCancellation, 이상 징후 없음 | framework가 받아들였는지는 결과(충돌·멈춤)로만 앎 |
| 취소 지연·UI 응답 | cancelNs[max,mainMax,total] | UI 응답 자체는 소유자 관찰 |
| item 교체와 늦은 완료 | item detach 로그, returnedAfterDetach, admittedAfterDetach | 늦은 완료가 화면에 미친 영향은 관측 불가 |
| CIContext·자원 수명 | created/detached/released 로그, normalizer 생성 시각 | 메모리 양은 런타임 RSS 표본 |

**검증하지 않은 것:** 이 계측은 컴파일·실행하지 않았다. Preview/Reader 바이트 비교는 별도 작업이다.

> **이후(task 168–169):** 이 계측은 Engine 시험 구성에서 컴파일·검증됐다(§0.10). 앱 구성 컴파일과 실제 실행 로그는 아직이다.

### 0.10 진단 계측 Engine 검증 (task 168–169, 2026-11-30) [확인 — 장부 수준]

**task 168 (guarded Engine 실행 1회):** 계측이 처음 컴파일됐다(오류 0). 실행 55개, **통과 54, 실패 1**, 건너뜀 0. 원래 52개는 모두 통과했다(P1 렌더링 바이트 동일 포함). 새 시험 3개 중 `testDiagnosticsReportStaysConsistentDuringConcurrentLedgerOperations`가 실패했다. 원인은 시험 설계다: 요약 문자열 전체를 새 장부와 비교했는데, 요약에 동시 작업 중 정상적으로 변하는 `outstanding`이 들어 있었다(소스 분석, 재실행 없음). 계측 결함의 증거가 아니다. 진단 ON 계수는 `isEnabled`가 실행 인수 상수라서 시험할 수 없었다. 증거 `Results/SpExportE4d-P2Engine-T168-01/`(manifest `273a2df1…`).

**task 169 (보정과 guarded Engine 실행 1회):**
- **스냅숏 시험 보정(이름 유지):** 동시 작업 중에는 구조화 진단 값(`diagnosticsSnapshot().diag`)이 새 값과 같은지와 `outstanding ≥ 0`을 따로 본다. 모든 작업이 끝난 뒤 `outstanding == 0`을 단언한다.
- **DEBUG 초기화 seam:** `SharedFrameRequestLedger.init(diagnosticsEnabled: Bool = SharedFramePreviewDiagnostics.isEnabled)`. 인스턴스마다 정해지고 DEBUG 전용이다. 앱 합성기는 기본값을 써서 계속 `-OTFPreviewDiagnostics`를 따른다. 시험은 `true`/`false`를 직접 넘기며 전역 실행 인수를 바꾸지 않는다. 장부는 internal이라 새 공개 API가 없다. `markDetached()`도 스위치를 따른다(진단 OFF면 기록 없음).
- **취소 반환 분류:** 취소 호출이 반환하는 시점(lock 안)에 대상마다 *반환됨*, *완료 호출 안에 있음(provably entered, 같은/다른 스레드)*, *미해결* 중 하나로 센다. 카운터 `cancelTargets`, `targetsReturnedAtCancelReturn`, `targetsStillInsideTerminalAtCancelReturn`, `unexpectedUnresolvedAtCancelReturn`. 미해결이 있으면 lock을 놓은 뒤 즉시 error 로그 `ANOMALY cancellation returned with N unresolved target(s)`. **완료 호출 진입(provably entered)과 완료 호출 반환은 따로 센다.** 진입을 안전한 반환으로 취급하지 않는다.
- **합성기 없는 항목 분리:** `customVideoCompositor`가 nil이면 `detach compositor=none item=… reason=…`, P1 합성기가 아니면 `detach compositor=<type> …`을 명시적으로 남긴다(전에는 요약이 빠졌다). `ProjectStore`가 항목 ID를 넘긴다.
- **결과:** 실행 **62/62 통과**, 실패 0, 건너뜀 0, exit 0, guard 중지 없음, 157.0초. 원래 52 + task 168의 3 + task 169의 7. 렌더링: P1 = 직접 Normalizer = DEBUG S1(바이트 동일). Normalizer 6/6, Export 회귀 15/15. 새 경고는 시험 소스의 사용하지 않는 변수 `b`(`SharedFramePreviewTests.swift:951`) 1개이며 정리는 승인되지 않았다. Release로 컴파일되는 코드의 변경은 task 168 대비 0줄이다. 컴파일러 RSS 최대 752.3 MiB. 증거 `Results/SpExportE4d-P2Engine-T169-01/`(manifest `b2fd94c5…`).

**진단 시험 함수와 시나리오(실제 실행 로그 기준, task 170 대조):** 진단 관련 시험 함수는 10개다(task 168의 3개, task 169의 7개). task 169 보고의 표는 8행이었는데, 재진입 시험 함수 하나를 같은 스레드와 두 스레드 두 행으로 나눠 쓴 것이다. 새 함수는 7개가 맞다.

| 시험 함수 | 작업 | 시나리오 |
| --- | --- | --- |
| `testDiagnosticsOffRecordsNothingAcrossTheWholeLedgerLifecycle` | 168 | 진단 OFF: 수명 전체에서 기록 없음 |
| `testLedgerDiagnosticsEventCapacityCountsEveryDroppedEvent` | 168 | 256개 용량과 버린 이벤트 정확한 계수 |
| `testDiagnosticsReportStaysConsistentDuringConcurrentLedgerOperations` | 168 실패 → 169 보정 | 진단 OFF 동시 작업 중 구조화 값 일관성, 종료 후 outstanding 0 |
| `testDiagnosticsOnCountsAdmissionOwnershipAndTerminalEntryVersusReturn` | 169 | 수락·소유·완료 진입 대 반환, 늦은 제출의 claim 거부 |
| `testDiagnosticsOnReentrantCancellationRecordsProvablyEnteredButNotAsReturned` | 169 | 완료 호출 안 재진입: 같은 스레드 **와** 두 스레드(한 함수에 두 경우) |
| `testDiagnosticsOnDistinguishesDiscardedRenderFromAccessorCallsAfterCompletion` | 169 | 렌더 폐기와 완료 뒤 접근자 호출 구분 |
| `testDiagnosticsOnConcurrentRepeatedCancellationAndAdmissionDuringCancellation` | 169 | 동시·반복 취소, 취소 중 수락 |
| `testDiagnosticsOnDetachAccounting` | 169 | 분리 시각, 분리 뒤 수락·반환 |
| `testDiagnosticsOnCriticalAnomaliesSurviveEventOverflow` | 169 | 이벤트 넘침(300 취소 → 256 보존·44 버림) 뒤에도 이상 징후 카운터 유지(미지 완료 1, 렌더 폐기 1) |
| `testDiagnosticsOnSnapshotsStayConsistentDuringConcurrentOperations` | 169 | 진단 ON 동시 스냅숏 불변식, 종료 시 800/800/800, 미해결 0 |

**증명하지 않은 것:** 위 시험은 가짜 요청을 쓰는 결정적 장부 수준 증거다. 앱 쪽 경로·분리 로그, 실제 렌더의 합성기 생성·해제 로그와 접근자 시각, 실제 AVFoundation 호출 스레드·재진입·지연·늦은 완료는 검증하지 않았다. 다른 스레드의 provably-entered 수는 시간에 따라 달라 불변식(≥)으로만 단언했다. 취소 이벤트 문자열을 lock 안에서 만들어 측정 지연에 관찰자 효과가 있을 수 있다. **합성기 deinit은 CIContext 해제의 증거가 아니다.** §0.9 표의 P2 요구사항은 모두 runtime 검증이 남아 있다.

### 0.11 P2 계측 포함 DEBUG 앱 빌드 (task 170, 2026-11-30) [확인 — 컴파일만]

- task 165 절차를 복사한 guarded DEBUG 앱 빌드 1회(같은 xcodebuild 명령, `DEBUG OTF_IMAGE_IMPORT`, 단일 job). **BUILD SUCCEEDED**, exit 0, 오류 0, guard 중지 없음, 177초. 경고 집합은 task 165와 같다(새 코드에서 나온 경고 없음).
- `SharedFramePreview.swift`, `ProjectStore.swift`, `OnTheFrameApp.swift`가 앱 구성에서 컴파일됐다. task 167–169 계측이 앱 구성에서 컴파일된 첫 빌드다.
- 빌드 출처 diff가 task 169 후보와 같고(`aa8334d9…`), 후보 5개 파일은 빌드 뒤에도 그대로다. 실행 파일 `269376b1…`, `OnTheFrame.debug.dylib` `935bf1c6…`.
- 컴파일러 RSS 표본 최대 1238.0 MiB(한도 1280 MiB, 여유 약 42 MiB — task 165와 같은 수준으로 작다), 트리 최대 1.84 GiB.
- 읽기 전용 바이너리 검사: debug.dylib에 `OTFProductionPreviewP1`·`OTFPreviewDiagnostics` 문자열과 계측 심볼·로그 문자열이 있다. **실행 검증이 아니다.** 실제 로그 출력, AVFoundation 생명주기 안전, 제품 수락은 이 빌드로 증명하지 않는다.
- 증거 `Results/SpExportE4d-P2AppBuild-T170-01/`(manifest `eecdaabf…`). 과거 manifest 35개 중 `ColorS2BRoot-20261127-01` 하나는 자기 자신을 등재해 원래 검증될 수 없다(2026-11-27부터, 나머지 항목 정상, 수정하지 않음).

### 0.12 P2 계측 앱 실행 확인 (task 171, 2026-11-30) [확인 — 부분]

task 170 앱(실행 파일 `269376b1…`, debug.dylib `935bf1c6…`)으로 소유자가 조작한 실행 2회. 두 세션 모두 `-OTFPreviewDiagnostics`, stack 표본 수집·spindump·디버거 없음. fixture는 task 166에서 검증한 사본의 격리 사본(09-monochrome, SD709, SD601)이며 실행 뒤에도 바뀌지 않았다. 두 세션 모두 소유자 정상 종료, guard 중지·충돌 보고서 없음.

**소유자 수동 확인(관찰):** A(P1 꺼짐)와 B(P1 켜짐) 모두 가져오기·표시, 재생·오디오, 일시정지·재개, 반복 seek, 분할·트림, Undo/Redo, 자연 종료와 마지막 프레임 유지, 프로젝트 교체, 정상 종료가 정상이었다. B에서는 재생 중 빠른 연속 seek, 빠른 일시정지·재개, 편집 직후 재생, Undo/Redo 연속 반복, 적격·부적격 미디어 전환, 혼합 타임라인, 재생 중 종료도 정상이었다. 소유자 답과 로그가 어긋난 두 단계(분할·트림, 혼합 타임라인)는 다시 요청해 로그로 수행을 확인했다.

**설치 경로 직접 기록:**

| 세션·미디어 | 기록된 경로 |
| --- | --- |
| A 전체(14건) | `legacyFlagDisabled`(`p1Flag=false`) |
| B 09-monochrome, SD709 | `sharedFrameP1`(선언 `BT.709/BT.709/BT.709 video range`), 38건 |
| B SD601 단독 | `legacyIneligible(unsupportedPrimaries, "primaries SMPTE_C")` |
| B 혼합, 겹친 배치 | `legacyIneligible(multipleLayers, "2 layers at …")`, 3건 |
| B 혼합, 순차 배치 | `legacyIneligible(unsupportedPrimaries)` — 계획 전체가 fallback |

오래된 P1 선택 폐기 0건, 적응 실패 0건. 09-monochrome은 colr 상자가 없지만 BT.709로 선언돼 P1에 적격이었다(기록된 값).

**생명주기 기록(B):** 합성기 인스턴스 38개(로그의 ID는 객체 주소라 해제 뒤 재사용되므로 ID와 생성 시각으로 구분). 모두 생성 → 분리 → 해제 순서이고 normalizer/CIContext는 38개 모두 생성됐다. 요청 수락 = 소유 확정 = 렌더 진입 = 반환 = 11,673건. 해제 시점 미완료 0, 중복·미지 완료 0, 렌더 실패 0(합성 11,652, 취소 21). 취소 호출 373회, 모두 메인이 아닌 스레드, 동시 취소 최대 1. 진행 중 렌더를 기다린 취소 21회, 취소 대상 합계 21(호출별 합이며 고유 요청 수가 아님)은 모두 취소 반환 시점에 반환됨, 미해결 0. 분리 뒤 수락·반환 0(분리와 해제 사이 취소 호출 5회). 이상 징후·error 수준 로그 0건. 한 인스턴스가 이벤트 256개 상한에 걸려 66개를 버렸고 카운터는 온전했다. A는 합성기 없이 분리 14건 모두 `compositor=none`으로 기록됐다.

**측정값:** 취소 지연 최대 2.97 ms(1회), 합계 27.86 ms(373회). lock 안 문자열 생성의 관찰자 효과를 포함한다. 프로세스 트리 RSS 최대 A 217 MiB, B 211 MiB. 실행 시간 A 559초, B 1089초.

**시나리오 분류:**
- 이상 없이 관찰(OBSERVED_NO_FAULT): 설치 경로·fallback, 수락·소유·진입·반환, 진행 중 렌더를 기다린 취소, 항목 교체, 합성기 없는 분리 기록, 합성기 생성·해제, 이벤트 넘침 뒤 카운터 유지, 취소 지연, UI 응답(소유자).
- 발생하지 않음(NOT_EXERCISED, 통과 아님): 취소 중 수락·동시 취소, 같은·다른 스레드 재진입, provablyEntered와 실제 반환, 재진입 취소 뒤 접근자 사용·렌더 폐기, 취소 스레드의 `finishCancelledRequest`, 오래된 선택 폐기, 분리 뒤 늦은 수락·완료, P1 합성기가 살아 있는 상태의 종료(종료 때 활성 항목이 legacy였다).
- 증거 불충분(INCOMPLETE_EVIDENCE): CIContext 해제. 합성기 해제는 CIContext 해제의 증거가 아니다.
- 취소 스레드는 메인 여부만 기록되며 스레드 정체는 모른다.

**오디오 끊김:** 표본 수집 없이 두 세션의 모든 재생 단계에서 소유자가 듣지 못했다. task 166의 끊김이 표본 수집 때문이었다는 인과는 **확인되지 않았다**.

증거 `Results/SpExportE4d-P2Runtime-T171-01/`(manifest `552f35bc…`, `scenarios.md`).

**진행 방침(소유자 승인, task 172, 2026-11-30):** 기존 수락 요구사항은 그대로 둔다.
- 실제 사용에서 일어나지 않는 드문 취소 시나리오(재진입, 동시 취소·수락, provablyEntered, 취소 쪽 완료)는 결정적 장부 시험(§0.7, §0.10)을 **보조 증거**로 유지한다. 장부 시험은 실제 AVFoundation 동작의 증거가 아니며, 이 시나리오의 runtime 상태는 NOT_EXERCISED로 남긴다(검증됨으로 표시하지 않는다).
- CIContext 해제의 독립 확인은 앞으로의 자원·메모리 감사로 미룬다(INCOMPLETE_EVIDENCE 유지).
- Preview/Reader 바이트 비교는 별도 작업으로 미룬다.
- 활성 P1 합성기 상태의 종료 확인은 task 172 실행 1회로 다룬다.

### 0.13 활성 P1 종료 확인 (task 172, 2026-11-30) [확인 — 부분]

- task 170 앱(`269376b1…`/`935bf1c6…`, 실행 직전 해시 확인)으로 실행 1회: `-OTFPreviewDiagnostics -OTFProductionPreviewP1`, 격리 09-monochrome, stack 표본 수집 없음. 116초, 트리 RSS 최대 190.6 MiB, guard 중지·충돌 보고서 없음.
- **소유자 관찰:** 그림·소리 정상. 재생 중 Command-Q, 저장 대화상자에서 Don't Save, 앱 완전 종료.
- **기록:** `installed item=e82a30da… generation=1 path=sharedFrameP1`(세션 내내 이 항목 하나). 종료 때 이 활성 P1 항목이 `item detach reason=appWillTerminate`로 분리됐고, 그 시점의 합성기 요약은 요청 2,512건 수락 = 반환, 미완료 0, 중복·미지 완료 0, 렌더 실패 0, 분리 뒤 수락·반환 0, 취소 19회(대상 0, 미해결 0, 최대 0.031 ms), 이벤트 버림 0, 이상 징후·error 로그 0이다.
- **정상 프로세스 종료 ≠ 수명 주기 전체 관측:** 분리 요약 뒤부터 프로세스 종료까지의 요청 활동과 합성기 해제(deinit)는 기록이 없다 → **INCOMPLETE_EVIDENCE**. 이 구간을 0으로 보고하지 않는다.
- CIContext 해제는 자원·메모리 감사로 미룬다(§0.12 방침). 드문 취소 시나리오는 여전히 NOT_EXERCISED다(이 실행에서 일부러 일으키지 않았다).
- 재생 상태: 소유자 관찰(재생 중)과 렌더 2,512건이 근거다. 요청별 시각이 없어 저장 대화상자 동안 렌더가 계속됐는지는 관측할 수 없다.
- 증거 `Results/SpExportE4d-P2Shutdown-T172-01/`(manifest `548e920d…`, `scenarios.md`).

### 0.14 앱 Preview/Reader 바이트 parity 설계 (task 173, 2026-11-30) [제안]

> **이후(task 174):** 소유자가 이 설계를 아래 보정과 함께 승인했고, 하네스를 구현했다(컴파일·실행 전). 구현 기록과 설계와의 차이는 §0.15다.

**목표:** 실제 앱에 설치된 P1 Preview 항목이 내보내는 프레임이, 같은 설치 합성을 독립 `AVAssetReader`로 읽은 출력과 바이트 단위로 같은지 확인한다. 구현·컴파일·실행은 별도 승인이다.

**소스 근거(읽기 전용 확인):**
- 설치 경계: `ProjectStore` rebuild가 `AVPlayerItem(asset: plan.composition)`을 만들고 DEBUG에서 `item.videoComposition = selection.videoComposition`(P1 적응 합성)을 넣는다. `replaceCurrentItem` **직전에** 기존 DEBUG 훅 `itemCreatedHookForTest?(item, g)`를 부른다(주석: 진단용 비디오 출력 부착). 설치 기록은 `previewRenderPath`/`installedPreviewRenderPath`(세대, 항목 ID, 경로), 계획은 `currentPlan`.
- 기존 출력: `SpectrumPlaybackTiming`의 `AVPlayerItemVideoOutput(pixelBufferAttributes: nil)`. Spectrum이 있는 타임라인에서 재생 중일 때만 붙고 표본을 뜬다(`PausedSpectrumOverlay` 재생 링크는 `spectra`가 비면 시작하지 않고, `sampleSpectrumPlayback`은 `isPlaying`을 요구). `copyPixelBuffer`로 버퍼를 **소비**하고 곧 버린다. → SD709 단독·멈춘 탐색에는 없고, 거기서 버퍼를 잡으면 Spectrum 시각 승인을 바꾸게 되므로 **재사용하지 않는다.**
- 기존 하네스: `PreviewOutputParityL1`(DEBUG, `-OTFPreviewL1`)이 훅으로 별도 420v 출력을 붙이고, `loadTimelineForTest`로 실제 `ProjectStore` 경로에 타임라인을 넣고, `FullPreviewParitySelfTest.settle`(제품 `seek(to:)`, 허용 오차 0)로 멈춘 탐색을 확정하고, 반환 표시 시각이 정확히 k/30인 버퍼만 받는다. 다만 내장 합성기만 받고(사용자 합성기면 중단) 기준이 Export 디코드다.
- 기존 Reader: Engine 시험·`SharedFrameProof`·`SharedPlaybackProof`가 `AVAssetReaderVideoCompositionOutput`(420v, `alwaysCopiesSampleData = true`)을 쓴다. P1 합성기는 원본·렌더 버퍼를 420v로 선언한다(`SharedFramePreview.swift` 742–744행).

**재사용하는 증거(반복하지 않음):**
- task 162/169 Engine: SD709 한 클립(0초, 1초, 1920×1080, 1/30, fit 변환 2.25배 + x 240)에서 위 Reader 설정의 P1 합성 출력이, 독립 `ref-SD709.yuv`와 일치하게 검증된 디코드(`alwaysCopiesSampleData = false`)로 만든 normalizer 렌더와 같다. 보이는 평면 SHA-256(두 작업에서 동일): 프레임 5 Y `ddcee73443e3fab3…`, CbCr `0a215a67232084074…`; 프레임 15 Y `eae2658fc05755f6…`, CbCr `0a215a67232084074…`. 이 값을 **앱 Reader의 기준 고정점(anchor)**으로 쓴다. Task 162의 발견은 원본 트랙 디코드에 관한 것이며, 합성 출력의 `true` 설정은 위 동일성으로 이미 검증됐다. `false`가 언제나 옳다고 일반화하지 않는다.
- task 171–172: 앱 수준 P1 경로 설치·생명주기.
- V3.2 개념만: 정확한 유리수 시각, 반환 표시 시각의 격자 일치, host 시각은 순서용, 증거 누락(INCONCLUSIVE)과 결함(FAULT/MISMATCH) 구분, 판정 우선순위, 화면 표시는 관측하지 않음. 동결 검증기·시나리오 표는 바꾸거나 반복하지 않는다.
- **새로운 앱 수준 증거:** 실제 설치된 P1 항목의 멈춘 탐색·PLAY 버퍼가 같은 설치 합성의 Reader 출력과, 그리고 Engine anchor와 같다는 것.

**권장 구현(최소, DEBUG 전용):**
- 새 파일 `app/OnTheFrame/P1PreviewReaderParity.swift`(약 250행) 하나와 `OnTheFrameApp.swift`의 실행 인수 분기 3행(기존 `-OTFPreviewL1` 분기 옆). `ProjectStore`·`SharedFramePreview`·Engine·Export는 바꾸지 않는다.
- 활성화: `-OTFP1ReaderParity` + 실행 폴더(`<run>/sources`에 격리 SD709). `-OTFProductionPreviewP1`이 없으면 NOT RUN. 결과는 `<run>/p1-reader-parity.json`만 쓰고 앱을 끝낸다(`FullPreviewParitySelfTest.finish`, 저장 없음).
- 재사용: `itemCreatedHookForTest`, `loadTimelineForTest`, `MediaProbe.inspect`, `LaneSelfTest.waitUntil`, `FullPreviewParitySelfTest.settle/write/finish/appBinaryHash`, `FullPreviewParityIO.sha256`, Engine 시험의 보이는 바이트 추출 규칙(Y 1080행 × 1920, CbCr 540행 × 1920, 행 padding 제외).
- 순서:
  1. 훅이 새 항목마다 별도 `AVPlayerItemVideoOutput`(420v)을 `replaceCurrentItem` 전에 붙이고 (항목, 출력, 세대)를 기록한다.
  2. 장면: SD709 한 클립, 0프레임, 30프레임, 오디오·Spectrum·자막 없음. `loadTimelineForTest`로 넣는다(실제 planner → P1 선택 → 설치).
  3. 전제(하나라도 아니면 NOT RUN 또는 NOT_APPLICABLE): `appliedGeneration == generation`, 항목 ready, `installedPreviewRenderPath.path == sharedFrameP1`(요약 1/1/BT.709 video range), 훅 항목 = 현재 항목, 합성기 클래스 = `SharedFramePreviewCompositor`, 1920×1080, 1/30, 명령 1개 [0, 1 s), 변환 = fit. 계획 모양이 다르면 anchor는 NOT_APPLICABLE이다.
  4. 멈춘 탐색: k = 5, 15마다 `settle(k)`. 반환 표시 시각이 정확히 k/30인 버퍼만 받고, 받자마자 보이는 바이트를 복사한 뒤 버퍼를 놓는다(동시에 하나 이하). 획득 중 항목·세대가 바뀌면 STALE.
  5. PLAY: `settle(0)` 뒤 제품 `play()`. 최대 3초 동안 main에서 약 4 ms마다 `itemTime(forHostTime:)`의 요청 시각으로 `hasNewPixelBuffer → copyPixelBuffer`. 표시 시각이 정확히 5/30, 15/30인 **첫** 버퍼만 받는다. 반환 시각 수·간격은 요약만 남긴다. 끝나면 `pause()`. 멈춘 탐색 버퍼로 PLAY를 대신하지 않는다.
  6. Reader(Preview 획득 뒤, 재생 간섭을 줄이려고): `AVAssetReader(asset: item.asset)` + `AVAssetReaderVideoCompositionOutput`(item.asset의 비디오 트랙, 420v), `videoComposition = item.videoComposition`(설치된 같은 인스턴스, 읽기만), `alwaysCopiesSampleData = true`. PTS가 정확히 5/30, 15/30인 프레임. 별도 합성기 인스턴스가 생긴다(진단 로그에서 Reader 것으로 구분). 진단용으로 `false` 변형의 해시만 함께 기록한다(판정에 쓰지 않음).
  7. 비교: (seek, play) × (5, 15)마다 420v 형식, 1920×1080, 색 첨부(행렬·원색·전달) 동일, 보이는 Y/CbCr 바이트 직접 동일. bytesPerRow는 기록만. 새 허용 오차 없음.
- 증거 크기: JSON(해시·시각·형식·ID·판정)만. 원본 버퍼 덤프는 MISMATCH 프레임만(최대 4 × 약 3.1 MB). 프레임별 대량 로그 없음.

**판정 계약:**
- Reader 기준: Reader 프레임 5·15의 보이는 평면 SHA-256이 위 anchor와 같아야 한다. 다르면 Reader 기준 무효 → 전체 INCONCLUSIVE(Preview 결함으로 보지 않음).
- 프레임별: MATCH(모든 조건 충족·바이트 동일), MISMATCH(정확한 시각·형식·전제 충족인데 바이트 다름), MISSING(정확한 시각의 버퍼 없음), STALE(항목·세대 변경), NOT_APPLICABLE(계획 모양 다름). 누락은 불일치가 아니다.
- 종합(V3 우선순위 차용): 전제 실패 NOT RUN → MISMATCH 하나라도 → MISMATCH → 누락·STALE·Reader 기준 무효 → INCONCLUSIVE → 멈춘 탐색 2개·PLAY 2개·Reader 기준·음성 대조 모두 충족 → MATCH.
- 음성 대조(추가 실행 없이 같은 실행 안): (a) 교차 프레임: Preview 5 대 Reader 15는 달라야 한다. (b) 비교기 민감도: Preview 바이트 사본의 1바이트를 바꾸면 불일치로 나와야 한다. (c) 오래된 세대: 획득 뒤 같은 장면을 다시 넣어 세대를 올리고, 이전 항목·세대에 묶인 획득 시도가 STALE로 거부돼야 한다(새 항목의 경로는 기록). (d) 경로 전제: sharedFrameP1이 아니면 NOT RUN(일부러 일으키지 않음).

**간섭·위험(미검증 framework 동작 포함):**
- 출력 추가: 요청 형식(420v)이 합성기 출력과 같아 변환이 없을 것으로 **예상**하지만, 출력이 받는 버퍼가 화면 층의 것과 같은지는 관측하지 않는다(화면 표시·물리 표시는 범위 밖). 출력은 항목 설치 전에 붙여 자막 동기 재결합(`spectrumOutputChanged`)이 필요 없다. 각 출력은 자기 큐에서 꺼내므로 다른 출력의 버퍼를 소비하지 않을 것으로 예상(미검증). 버퍼를 오래 잡으면 풀이 마를 수 있어 즉시 복사·해제한다.
- 이 실행은 출력이 하나 더 붙은 항목의 증거다. "출력이 없는 일반 재생"과 같다고 주장하지 않는다.
- PLAY 중 4 ms polling은 main 부하를 더한다. 깨어난 간격을 요약 기록한다. Reader는 Preview 획득 뒤에 돌려 경합을 피하고, 별도 CIContext 하나만큼 메모리가 는다.
- 컴파일: 앱 대상에 작은 파일 하나. task 170의 컴파일러 RSS 여유가 약 42 MiB라 guard 중지 위험이 있다(재시도 없음). `ProjectStore.swift`는 바꾸지 않는다.

**실제 미디어(후속):** 09-monochrome(29.97 fps 원본, 30 fps 타임라인)에 같은 하네스를 쓴다. 독립 기준이 없으므로 같은 경로 parity(Preview = Reader)만 판정하고 원본 색 정확성은 주장하지 않는다. 표본 표상 반복 프레임을 포함한 프레임을 고른다.

**이 설계가 증명하지 않는 것:** 물리 화면 표시, overlay parity, 최종 인코딩 Export parity, 출력이 없는 일반 재생과의 동일성, 드문 취소 시나리오, CIContext 해제.

### 0.15 Preview/Reader parity 하네스 구현 (task 174, 2026-11-30) [구현, 미컴파일·미실행]

**승인(소유자, 2026-11-30):** §0.14 설계를 보정과 함께 승인. SD709만(09-monochrome은 미룸). 전체 SHA-256 anchor와 정확한 유리수 프레임 시각, 음성 대조 3종(교차 프레임, 1바이트 변조, STALE). 구현만 하고 컴파일·실행·커밋·push는 별도 승인.

**바뀐 파일:**
- 새 파일 `app/OnTheFrame/P1PreviewReaderParity.swift`(`#if DEBUG`, 630행). 파일 시스템 동기화 그룹이라 앱 대상과 `OnTheFrameSpectrumDiagnostics` 대상 모두에 자동 포함된다.
- `app/OnTheFrame/OnTheFrameApp.swift`: 기존 DEBUG 자체 검사 분기 영역 안에 4행(`-OTFP1ReaderParity`).
- `ProjectStore`·`SharedFramePreview`·Engine·Export·Spectrum 출력·기존 시험 소스는 바꾸지 않았다.

**활성화:** DEBUG + `-OTFP1ReaderParity` + 실행 폴더(열린 디렉터리 URL 또는 인수 뒤 경로). `-OTFProductionPreviewP1`이 없으면 NOT_RUN. 실행 폴더의 `sources/SD709.mp4` 해시가 `5f82fe0246a628dc71f83b765233a33317b736b8c0d7efed2d6191832d7346c8`(anchor를 만든 task-117 fixture)가 아니면 NOT_RUN.

**anchor(전체 값, 증거 출처):** task 162 `test.log`(manifest `615dcf96…`)와 task 169 `test.log`(manifest `b2fd94c5…`)의 `OTF-T161-DIAG` 기록 `outputPlaneSHA256.p1Out`. 두 작업에서 같고, 각각 `directFalseOut`(ref-SD709.yuv와 일치한 디코드의 normalizer 렌더)과도 같다. 소스의 값은 두 로그와 프로그램으로 대조해 일치를 확인했다.
- 프레임 5: Y `ddcee73443e3fab3bb9a7cc0380df63bb057a9e6087793ec6754a38341a5deee`, CbCr `0a215a67232084074a88883163a374229a53611dce5285518750e99a12994004`
- 프레임 15: Y `eae2658fc05755f64655f1631b4b3cf7a003628ca1faf8a54605638d25d601a7`, CbCr `0a215a67232084074a88883163a374229a53611dce5285518750e99a12994004`
- 두 프레임의 CbCr 평면이 같으므로 교차 프레임 대조는 Y로 구별한다.

**구현 요점:**
- Preview: 기존 `itemCreatedHookForTest`로 새 항목마다 별도 420v 출력을 `replaceCurrentItem` 전에 붙이고, `loadTimelineForTest`로 SD709 한 클립(0, 30프레임, 오디오 없음)을 실제 경로에 넣는다. 전제: 현재 항목·세대·설치 기록 일치, 경로 `sharedFrameP1`(1/1/BT.709 video range). Spectrum 시각 출력은 읽지도 떼지도 않는다(있는지만 기록).
- 계획 적용 가능성(anchor 장면과 같은 모양): 합성기 클래스, 1920×1080, 1/30, 명령 1개 [0, 1 s), 필요 원본 트랙 1개, 원본 30프레임·640×480, planner fit = anchor fit, 원래 계획의 변환이 anchor fit. 다르면 비교는 NOT_APPLICABLE이며 불일치가 아니다.
- 멈춘 탐색: `FullPreviewParitySelfTest.settle(k)` 뒤 표시 시각이 정확히 k/30인 버퍼(최대 5초). PLAY: 0에서 확정 뒤 제품 `play()`, 최대 3초 동안 4 ms 간격 polling. `hasNewPixelBuffer`로 새로 알려진 버퍼만, 재생 중, 시작 시각 뒤, 표시 시각 정확히 k/30, 요청 item 시각이 [k/30, (k+1)/30) 안일 때만 받는다. 멈춘 버퍼는 PLAY 증거가 될 수 없다.
- 모든 획득 앞뒤에 같은 STALE 판정(현재 항목, 세대, 적용 세대, 설치 기록)을 쓴다. 버퍼는 보이는 바이트를 복사한 즉시 놓는다.
- Reader: Preview 획득과 재생 정지 뒤, 설치된 asset·video composition의 **사본**으로 `AVAssetReaderVideoCompositionOutput`(420v, `alwaysCopiesSampleData = true`). `false` 변형은 진단 해시만 남긴다. Reader 전후로 항목·asset 동일성과 video composition 내용 서명(클래스, 크기, 프레임 길이, 명령 구간·원본 트랙)이 같은지 기록한다.
- 비교: 형식 420v·1920×1080·평면 모양·행 바이트, 색 첨부 3종(원색·전달·행렬)이 양쪽에 있고 같아야 한다. 보이는 Y(1080×1920)와 CbCr(540×1920)을 직접 비교(행 padding 제외, 허용 오차 없음). 전제가 깨지면 그 이유를 `preconditionFailures`에 남기고 NOT_APPLICABLE로 둔다(조용히 버리지 않음).
- 프레임 판정: MATCH, MISMATCH, MISSING, STALE, NOT_APPLICABLE. 종합: NOT_RUN(활성화·경로 전제) → MISMATCH(anchor가 유효하고 전제가 모두 맞는 비교에서 바이트가 다름; 다른 곳의 누락이 가리지 않음) → MATCH(비교 4개, 대조 3개, anchor, 설치 객체 불변 모두 충족) → 그 밖 INCONCLUSIVE. anchor가 무효면 Preview 불일치를 확립할 수 없다.
- 음성 대조: (1) Preview 탐색 5 대 Reader 15가 달라야 함. (2) Preview 프레임 5의 Y **사본** 1바이트를 바꾸면 원본·Reader와 다르게 나와야 하고, 원본 해시는 그대로여야 함. (3) 같은 타임라인을 다시 넣으면 overlay 전용 갱신 경로가 항목을 유지하므로(소스 확인), 클립을 29프레임으로 잘라 항목과 세대를 모두 바꾼 뒤, 이전 항목에 묶인 획득이 STALE로 거부돼야 함.
- 증거: `p1-reader-parity.json`(바이너리·fixture·항목·세대·계획, 획득 방식·시각, 형식·첨부, anchor 결과, 평면 해시, 비교, 대조, polling 요약, 판정). 원본 덤프는 MISMATCH일 때만 최대 4쌍, 덮어쓰기 없음. 최대 덤프 크기 24,883,200바이트(약 23.7 MiB) + JSON.
- 정리: 성공·실패 모든 경로에서 일시정지, 이 하네스가 붙인 출력만 항목에서 떼고, 훅을 비운 뒤, 저장 없이 종료(`FullPreviewParitySelfTest.finish`).

**설계와의 차이(보정):** 실행 폴더를 인수 뒤 경로로도 받는다. STALE 대조는 위 이유로 29프레임 잘라내기를 쓴다. 설치 객체 불변 확인은 객체 동일성 대신 내용 서명으로 한다(`videoComposition` getter가 같은 인스턴스를 돌려준다는 보장이 없음). 색 첨부 3종을 필수로 했다.

**검증 상태:** 소스 검토만 했다. **컴파일·typecheck·실행하지 않았다.** 미검증 위험: Swift 5 + 엄격 동시성 검사에서 새 경고 가능성, `getTransformRamp`가 정적 변환에 대해 돌려주는 값(다르면 NOT_APPLICABLE), 같은 시각의 PLAY 버퍼가 4 ms polling에서 요청 구간 밖으로 늦게 잡힐 가능성(그러면 MISSING), 추가 출력과 화면 층 버퍼의 동일성(관측 안 함), task 170 수준의 컴파일러 RSS 여유(약 42 MiB).

### 0.16 저장공간 정리와 parity 하네스 DEBUG 빌드 (task 175, 2026-11-30) [확인 — 컴파일만]

**소유자 승인(2026-11-30):** task 174 구현을 소스 수준에서 수락. 보수적 저장공간 정리 뒤 guarded DEBUG 앱 빌드 1회. 하네스는 고치지 않는다. SD709 실행은 별도 승인.

**정리(빌드 전):** task 154 선례(DECISIONS 2026-11-30 저장공간 회수)의 경로 종류와 안전 검사를 따랐다. 삭제 112개, 건너뜀 0, 실패 0, 3,466,212 KiB.
- C1: 앱 빌드 DerivedData 3개(EventProv-20261130-01, G3-20261126-06, P1AppBuild-T165-01)의 중간 산출물 5종(`Build/Intermediates.noindex`, `SDKExplicitPrecompiledModules`, `SDKStatCaches.noindex`, `ModuleCache.noindex`, `CompilationCache.noindex`). 서명된 앱 제품(`Build/Products`)과 Logs는 보존.
- C2: Engine `swift test` scratch 7개(T159, T160, T161, T162, T164, T168, T169)의 내용. 결과·anchor 증거는 Results에 있다. 폴더는 비워 두고 `CLEANED-T175.txt`를 남겨 재사용 금지 검사가 계속 적용되게 했다.
- 보존·건너뜀: G3-20261126-05(보호 목록), RuntimeV32-T155-01(동결 V3.2 런타임 빌드), P2AppBuild-T170-01(되돌림 기준), Products만 남은 이전 앱 폴더, Results 전체(Results 안 cache 포함), Archives(CLAUDE.md: 예산을 맞추려고 지우지 않음).
- 검증: 보호 앱 제품 48개 파일 해시 불변, Results manifest 38개(알려진 자기 등재 1건 외 정상), 보호 목록 G2·G3-05 불일치 0(G4·Runner·repo 목록은 상대 경로·이후 개발로 기존 불일치, 삭제 경로와 겹침 0), anchor fixture 해시 불변.
- 관리 예산 17,263,056 → 13,796,920 KiB, 외부 볼륨 여유 722,707,580 → 726,175,068 KiB. 기록 `Results/SpExportE4d-P1ParityBuild-T175-01/cleanup-journal.jsonl`.

**빌드:** task 170 절차 사본(같은 xcodebuild 명령, `DEBUG OTF_IMAGE_IMPORT`, 단일 job, guard 값 그대로). **BUILD SUCCEEDED**, exit 0, 오류 0, guard 중지 없음, 187초. 경고 41줄(고유 30)로 task 170과 같은 집합이며 하네스에서 나온 경고는 없다. `P1PreviewReaderParity.swift`가 앱 대상에서 컴파일됐다. 컴파일러 RSS 표본 최대 1244.1 MiB, getrusage 최대 1245.7 MiB(한도 1280 MiB, 여유 약 34–36 MiB), 트리 최대 1.85 GiB, 동시 컴파일러 최대 1.
- 앱 `DerivedData/SpExportE4d-P1ParityBuild-T175-01/Build/Products/Debug/OnTheFrame.app`, 실행 파일 `f4bfa4c0bbfc4743895adefbb4e906d7d814a262826e89c05e9cb4e8678a6dac`, debug.dylib `aaebd43499fc06a48d08aa8bc3a22c96127b5b81ca3cb8f3a06d1166190d29de`, adhoc 서명 검증 OK. 빌드 gate OK, 후보 6개 파일 빌드 전후 불변.
- 읽기 전용 바이너리 검사: debug.dylib에 `OTFP1ReaderParity` 문자열, anchor 4개 값·fixture 해시, 하네스 심볼(run, acquirePaused, acquirePlay, read, compare, 대조 3종, decide)이 있다. **실행 검증이 아니다.**

**검증 한계(소유자 승인으로 기록):** 현재 음성 대조는 프레임을 Y로 구별하고(프레임 5·15의 CbCr이 같음) Y만 변조한다. CbCr만 바꾼 변조 대조는 없다. 직접 비교 자체는 Y와 CbCr 두 평면을 모두 바이트 단위로 비교한다.

**이 빌드가 증명하지 않는 것:** Preview/Reader parity, 실제 획득·Reader 동작, Release 안전성, 제품 수락.

### 0.17 SD709 앱 Preview/Reader 바이트 parity (task 176, 2026-11-30) [확인 — MATCH]

- task 175 앱(실행 파일 `f4bfa4c0…`, debug.dylib `aaebd434…`, 실행 직전 해시·runtime gate 확인)으로 자동 자체 검사 **1회**. stack 표본 수집·소유자 조작 없음. fixture는 task-117 SD709.mp4의 clone 사본(`5f82fe02…`, 실행 뒤 불변).
- 실행 계약: 하네스 분기는 `application(_:open:)` 안에 있어, 실행 폴더를 `open`의 문서 URL로 넘겼다(`-OTFP1ReaderParity <폴더>`도 `--args` 뒤에 함께). 명령: `open -n -W -a <T175 app> <run> --args -OTFLayoutReset -OTFLayoutSuite dev.ontheframe.test.p1parity -OTFProductionPreviewP1 -OTFPreviewDiagnostics -OTFP1ReaderParity <run>`.
- **판정: MATCH** (`p1-reader-parity.json`, 판정 사유 없음). JSON 필드에서 다시 계산한 결과도 같다.
  - 설치: `installed item=ca9f0df0… generation=1 path=sharedFrameP1`(1/1/BT.709 video range). 항목 출력은 하네스 출력 1개뿐(Spectrum 시각 출력 없음). 계획 검사 11개 모두 참(원래 계획 변환 = fit 2.25/240, `getTransformRamp`가 true와 정적 변환을 돌려줌).
  - Reader(`alwaysCopiesSampleData = true`): 프레임 5·15 anchor **VALID**, 표본 16개 모두 1/30 격자 위. `false` 진단 변형도 같은 해시(VALID).
  - 비교 4개 모두 MATCH: 멈춘 탐색 5(표시 5/30), 멈춘 탐색 15(15/30), PLAY 5(요청 0.170981667 s → 프레임 5, 재생 시작 0.181 s 뒤), PLAY 15(요청 0.508677792 s → 프레임 15, 0.519 s 뒤). 네 버퍼 모두 420v, 1920×1080, 평면 1920/960 × 1080/540, 행 바이트 1920(padding 없음), 색 첨부 ITU_R_709_2 3종. Y·CbCr 바이트가 Reader와 같고, 해시가 anchor와 같다.
  - PLAY polling: 94회, 새 버퍼 17개(표시 시각 16종, 0/30–15/30), 깨어남 간격 평균 5.6 ms·최대 13.7 ms, 15번째 프레임까지 0.523초.
  - 음성 대조 3개 통과: 교차 프레임(Y 다름, CbCr 같음), 1바이트 Y 변조 감지(원본 불변), 실제 항목·세대 교체(generation 1 → 2, 새 항목도 sharedFrameP1) 뒤 이전 항목 획득 STALE.
  - 덤프 0바이트(불일치 없음).
- **생명주기 로그(관측):** 이상 징후·error 로그 0. Preview 합성기(세대 1)는 29건 수락 = 반환, 미완료 0, 취소 8회(대상 0). Reader 합성기 2개(참·거짓 변형)는 각각 23건 수락, 20건 렌더, 늦은 제출 3건 claim 거부, `cancelReading` 뒤 취소 대상 4개 중 3개를 **취소 스레드에서 완료**하고 1개는 진행 중 렌더를 기다렸으며 모두 반환, 미해결 0(최대 0.54 ms). 이는 AVAssetReader 경로의 실제 관측이며, **AVPlayer 재생 경로의 취소 쪽 완료는 여전히 NOT_EXERCISED**다. Preview 합성기의 해제 기록은 프로세스 종료 전까지 없었다(INCOMPLETE_EVIDENCE, task 172와 같음).
- 자원: 2.26초, 앱 트리 RSS 최대 231 MiB, guard 중지·충돌 보고서 없음, 하네스가 스스로 종료.
- **증명하는 것:** 이 SD709 장면(한 클립, 1920×1080, 30 fps)에서, 실제 설치된 P1 Preview 항목의 비디오 출력 버퍼(멈춘 탐색과 PLAY)가 같은 설치 합성의 독립 Reader 출력과, 그리고 독립 YUV에 고정된 Engine anchor와 바이트 단위로 같다.
- **증명하지 않는 것:** 추가 출력이 없는 재생, AVPlayerLayer·물리 표시, overlay, 최종 인코딩 Export, Release, 실제 미디어(09-monochrome은 별도), 다른 장면·편집. CbCr만의 변조 대조는 없다(직접 비교는 두 평면 모두). P1 수락이 아니다.
- 증거 `Results/SpExportE4d-P1Parity-T176-01/`.

### 0.18 task 176 수락 기록과 Reader 경로 취소 증거 (2026-11-30) [확인]

- **소유자 수락(task 177 승인, 원래 범위 안):** SD709 MATCH. 비교 4개(멈춘 탐색 5·15, PLAY 5·15) 바이트 동일, Reader anchor 2개 VALID(전체 SHA-256), 음성 대조 3개 통과, 누락·불일치 0. 증거 `Results/SpExportE4d-P1Parity-T176-01/`(manifest `fc891179…`, 재검증 불일치 0). 추가 출력이 붙은 상태·SD709 한 장면 한정이며 P1 수락이 아니다.
- **Reader 경로 취소 쪽 완료(관측):** `cancelReading` 뒤 Reader 합성기 2개가 각각 취소 대상 4개 중 3개를 취소 스레드에서 완료하고 1개는 진행 중 렌더를 기다렸으며 모두 반환, 미해결 0이었다. **AVAssetReader 경로의 증거일 뿐이다.** AVPlayer 재생 경로의 같은 시나리오(취소 쪽 완료, 재진입, 동시 취소·수락, provablyEntered)는 여전히 **NOT_EXERCISED**다.

### 0.19 실제 미디어(09-monochrome) parity 프로필 설계 (task 177, 2026-11-30) [제안]

> **이후(task 178, 2026-12-01):** 소유자가 이 설계를 보정과 함께 승인했고 하네스에 구현했다(컴파일·실행 전). 반복 프레임 PLAY 버퍼 누락 예외는 **인정하지 않는다**(MISSING → INCONCLUSIVE). 구현 기록은 §0.20이다.

**결론:** 하네스를 복제하지 않고 같은 파일에 "프로필"을 더한다. SD709 프로필은 fixture 해시·전체 anchor·프레임 5·15·판정 계약을 그대로 유지하고(음성 대조 하나가 더해져 더 엄격해질 뿐), 09-monochrome 프로필은 **독립 anchor 없는 같은 합성 parity**로 따로 분류한다. 정확한 반복 표본 프레임은 남아 있는 증거만으로 확정할 수 없어(아래 증거 공백), 하네스가 실행 시 파일의 표본 표에서 가설을 먼저 확인하고 맞지 않으면 비교를 NOT_APPLICABLE로 닫게 한다.

**현재 하네스의 SD709 전용 가정(소스 확인):** `fixtureName`·`fixtureSHA256`, `anchors`(5·15), `anchorFit`(2.25/240), `frames = [5, 15]`, `checkPlan`의 `sourceFrames30`·`sourceNaturalSize640x480`·`instructionRange0to1s`, 장면(0에서 30프레임 한 클립), PLAY가 0에서 시작해 최대 3초, Reader가 처음부터 읽다 목표 뒤 `cancelReading`, 교차 대조 5 대 15, 변조 대상 프레임 5, STALE 대조의 29프레임 잘라내기, `decide`의 비교 4개·대조 3개 고정.
**그대로 쓰는 부분:** 훅·출력 부착, 설치 경로·세대·STALE 판정, `settle`, 정확 시각 획득 규칙, `inspect`(형식·첨부·보이는 바이트), 비교(`compare`), 대조 함수, 덤프 한도, 정리, JSON 기록.

**증거와 가설(구분):**
- 남은 증거(관측): T171·T172 앱 로그의 `MediaProbe` 기록 `imported media frames=9737 timing=30000/1001 fps CFR` — 정렬한 모든 PTS 간격이 정확히 1001/30000(`analyzeTiming`). T166: H.264 Main 8-bit 1920×1080, 324.59 s, colr 상자 없음, SPS VUI 1/1/1 video range. T171: 설치 경로 `sharedFrameP1`, 선언 BT.709 video range.
- **정정:** 2026-11-21 FX-02C의 33.4 s·66.8 s 반복 프레임 확인은 `05 Reading Light.mp4`(SHA-256 앞 16자리 `47d0b9982a9b3c31`, 381,948,482 바이트)에서 한 것이며 09-monochrome(`794f2c1d…`)이 아니다. 같은 29.97 fps라 위치가 비슷할 것으로 **예상**할 뿐이다.
- **증거 공백:** 09의 첫 표본 PTS와 트랙 시작의 관계, 편집 목록(segments), 표본 수는 어디에도 남아 있지 않다. 따라서 아래 프레임 번호는 가설 H다: 첫 PTS = 트랙 시작 = 0, 항등(또는 1배속 단일) 편집, 표본 i의 PTS = i·1001/30000, 합성 시각 t에는 PTS ≤ t인 마지막 표본.
- **가장 작은 추가 읽기 전용 검사(미실행, 승인 필요):** 격리 사본에서 기존 `VideoSampleIndex.load`와 같은 정보(트랙 `timeRange`, `segments`, 표본 커서의 PTS 수·처음 몇 개·구간 1000–1003 근처)를 읽는 것. 하네스 실행 자체에서 이 검사를 하도록 설계에 넣었다(아래).

**가설 H에서의 정확한 대응(Fraction 계산):** 반복은 k = 1 + 1001m(1, 1002, 2003, …, 9010; 10회). 각 반복 바로 앞 프레임 k = 1001m에서 표본 PTS가 합성 시각과 **정확히 같다**(경계 동률).

| 출력 프레임 k | 합성 시각 | 표본(H) | 표본 PTS | 역할 |
| --- | --- | --- | --- | --- |
| 300 | 300/30 = 10 s | 299 | 299299/30000 | 일반 재생 |
| 1000 | 1000/30 | 999 | 333333/10000 | 경계 바로 앞 |
| 1001 | 1001/30 | 1000 | 1001/30 (동률) | 반복 쌍 첫째 |
| 1002 | 1002/30 = 33.4 s | 1000 | 1001/30 | 반복 쌍 둘째(`repeats(1002)`) |
| 1003 | 1003/30 | 1001 | 1002001/30000 | 경계 바로 뒤 |

동률 때문에 AVFoundation이 < 규칙을 쓴다면 반복 쌍은 (1000, 1001)로 한 칸 옮겨진다. 1000–1003을 모두 잡으면 두 경우가 모두 드러난다.

**표본 대응 확인(순환 없음):** 기대값의 근거는 픽셀이 아니라 **컨테이너 표본 표**다. 하네스가 실행 시 `VideoSampleIndex.load`(앱에 있는 기존 코드, 표본 커서 + 편집 구간)로 각 k의 표본 번호·PTS를 계산해 기록하고, 가설 H의 표(`repeats(1002) = true`, 1000·1001·1003·300은 false)와 다르면 그 프로필의 비교를 NOT_APPLICABLE(가설 반증)로 닫는다. 바이트는 보조 확인만 한다: 같은 표본 쌍(1001, 1002)의 Preview·Reader 출력이 서로 같아야 하고(CONSISTENT), 다르면 INCONSISTENT로 기록한다. 서로 다른 표본의 출력이 같을 수 있으므로(정지 화면) 인접 프레임 차이는 요구하지 않고 UNDETERMINED로 남긴다.

**프로필 구조(제안):** `struct ParityProfile { name, fixtureName, fixtureSHA256, sourceFrames, naturalSize, expectedFit, expectedSummary, targets: [Int], playWindows: [(settle: Int, frames: [Int])], readerWindows: [ClosedRange<Int>], anchorPolicy: .anchored([Int: [String]]) | .unanchored, crossFramePair: (Int, Int), repeatExpectation: [(Int, Int)], staleTrimLength }`. 정적 상수 두 개(`sd709`, `mono09`). 활성화: `-OTFP1ReaderParityProfile <sd709|mono09>`(없으면 sd709 — 지금 실행과 같음). fixture 경로는 `sources/<fixtureName>`.

**09 프로필 값(제안):** fixture `09-monochrome.mp4`, `794f2c1da2406a8b3e054065c84a262d91917439bf49d8a82e9fd237b1fe7184`, 9737 타임라인 프레임, 1920×1080(fit = 항등), 요약 1/1/BT.709 video range, 목표 {300, 1000, 1001, 1002, 1003}, PLAY 창 (settle 290 → 300), (settle 990 → 1000–1003), Reader 창 [290, 300]과 [990, 1003], 교차 쌍 (300, 1003), 반복 기대 (1001, 1002), STALE 잘라내기 9736.

**Reader와 창 위험:** Reader 설정은 SD709와 같다(설치된 asset·video composition의 사본, 420v, `alwaysCopiesSampleData = true`, `false`는 진단 해시만). 324 s 전체를 읽지 않고 `timeRange`로 창만 읽는다. 위험(미검증 framework 동작): 창 시작에서의 디코더 preroll·표본 선택·합성 출력 시각이 연속 재생과 다를 수 있다. 대책: 앞 여유 10프레임을 두고, 경계 창을 여유 2프레임과 30프레임으로 두 번 읽어 목표 프레임 해시가 같아야 한다(창 불변 확인, 다르면 INCONCLUSIVE). Reader는 Preview 획득과 재생 정지가 끝난 뒤에만 돈다.

**판정 의미:**
- 결과에 `evidenceLevel`을 둔다: SD709 `anchoredComposition`, 09 `sameCompositionUnanchored`.
- 09의 Reader anchor는 `UNANCHORED`로 기록하며 **VALID로 보지 않는다.** 대신 Reader 자체 일관성(격자 위 PTS, 창 불변)을 요구한다.
- 종합 판정: SD709은 지금과 같다(MATCH). 09는 MATCH 대신 **`UNANCHORED_MATCH`**를 쓴다: 비교 10개(멈춘 탐색 5개 + PLAY 5개) 모두 MATCH, 표본 대응 확인 통과, 반복 쌍 CONSISTENT, 창 불변, 대조 4개 통과. 증명된 불일치는 여전히 MISMATCH이고 누락이 가리지 않는다. 원본 색 정확성은 주장하지 않는다.
- PLAY의 반복 프레임: 사용자 합성기에서 1002에 새 버퍼가 오는지는 미검증이다. 새 버퍼가 없으면 그 비교는 MISSING(원인 기록)이며, 예외로 인정할지는 소유자 결정 사항으로 남긴다(기본은 INCONCLUSIVE).

**음성 대조:** 기존 3개 유지 + **CbCr 전용 1바이트 변조**(두 프로필 모두): 멈춘 탐색 첫 목표의 CbCr 평면 사본 1바이트를 바꿔 Reader CbCr·원본 CbCr과 다르다고 나와야 하고, Y 사본은 그대로 같아야 하며, 원본 Preview·Reader 바이트의 해시는 바뀌지 않아야 한다. 교차 대조는 Reader 해시가 실제로 다른 쌍만 쓴다(09: 300 대 1003; Reader 해시가 같으면 "평가 불가" → INCONCLUSIVE). 반복 쌍은 불일치 기대 대조로 쓰지 않는다.

**최소 구현(제안, 미구현):** `app/OnTheFrame/P1PreviewReaderParity.swift`만 약 +170–220행(프로필 구조·상수 ≈50, 표본 대응 ≈40, PLAY·Reader 창 ≈45, CbCr 대조 ≈20, 판정·증거 수준 ≈30). `OnTheFrameApp.swift`·`ProjectStore`·`SharedFramePreview`·Engine·`PlaybackSpectrumController`(VideoSampleIndex는 읽기만)는 바꾸지 않는다. 자원: 09 사본은 APFS clone, 창 Reader는 짧은 구간만 디코딩, 실행 1회 60 s 안팎 예상, 덤프 한도는 프로필당 4쌍.
- 컴파일러 위험: task 175에서 630행 추가로 최대값이 약 6 MiB 늘었고 남은 여유는 약 34 MiB다. 약 200행 추가는 더 작을 것으로 예상하지만 측정 전이다. 넘으면 guard가 멈추고 재시도하지 않는다.

**회귀 계획:** 구현 뒤 guarded DEBUG 빌드 1회 → SD709 프로필 실행 1회(기존 해시·비교 4개 MATCH 유지 + CbCr 대조 통과 요구) → 09 프로필 실행 1회. 각각 별도 승인.

**한계:** 09 결과는 같은 합성 안의 Preview/Reader 일치일 뿐 원본 색 정확성·화면 표시·출력 없는 재생·Export·Release를 말하지 않는다. 가설 H가 반증되면 프레임 번호를 고친 새 설계가 필요하다.

### 0.20 parity 하네스 프로필 구현 (task 178, 2026-12-01) [구현, 미컴파일·미실행]

**승인(소유자, 2026-12-01):** §0.19 설계를 보정과 함께 승인. `P1PreviewReaderParity.swift`와 문서만 바꾼다. 실행 시 표본 표로 가설 H를 확인하고 다르면 NOT_APPLICABLE(목표를 옮기지 않음). 반복 프레임 PLAY 버퍼 누락 예외 없음. CbCr 전용 변조 대조를 두 프로필에 추가. 빌드·SD709 회귀·mono09 실행은 각각 별도 승인.

**바뀐 파일:** `app/OnTheFrame/P1PreviewReaderParity.swift`만(630 → 863행, `#if DEBUG`, 결과 버전 `p1-reader-parity-178`). `OnTheFrameApp`·`ProjectStore`·`SharedFramePreview`·`VideoSampleIndex`·Engine·Export는 바꾸지 않았다.

**프로필 구조:** `Profile`(이름, 증거 수준, 일치 판정 이름, fixture 이름·해시·출처, 원본 프레임 수·크기·기대 변환, 목표, PLAY 창, Reader 창(앞 여유 변형), anchor 또는 없음, 교차 쌍, 변조 프레임, 반복 쌍, 가설 H, 잘라내기 길이, 프로필 한계). 활성화 `-OTFP1ReaderParityProfile <sd709|mono09>`, 없으면 sd709, 값이 없거나 다른 값이면 NOT_RUN.
- **sd709(계약 유지):** fixture `5f82fe02…`, 전체 anchor 2개(소스 값이 task 162/169 로그와 다시 일치 확인), 목표 5·15, PLAY 창 (0 → 5, 15), Reader는 이전과 같이 시간 범위 없이 처음부터 읽고 목표 뒤 중단, 교차 5 대 15, 변조 프레임 5, 잘라내기 29, 판정 MATCH. 달라진 점: 음성 대조가 4개(CbCr 전용 추가), 교차 대조가 Reader 두 프레임이 실제로 다를 것을 먼저 요구, 변조 대조가 Preview=Reader 기준선을 요구, 결과 JSON 키 이름 일부(`planChecks`의 기대값 이름, `playWindows`, `readerReads`, `referenceStatus`)가 일반화됨. 판정 요구는 약해지지 않았다.
- **mono09:** fixture `794f2c1d…`, 9737프레임, 1920×1080(기대 변환 항등), 목표 300·1000·1001·1002·1003, 가설 H 300→299, 1000→999, 1001→1000, 1002→1000, 1003→1001, 반복 기대 1002만, PTS 확인 표본 298–300·998–1002, PLAY 창 (290 → 300), (990 → 1000–1003), Reader 창 [300](앞 여유 10 → [290, 301)), [1000–1003](앞 여유 10 → [990, 1004) 기준, 2 → [998, 1004)·30 → [970, 1004) 안정성 변형), 교차 300 대 1003, 변조 프레임 300, 반복 쌍 (1001, 1002), 잘라내기 9736, 증거 수준 `sameCompositionUnanchored`, 판정 `UNANCHORED_MATCH`.

**표본 대응(mono09):** 앱에 타임라인을 넣기 **전에** 기존 `VideoSampleIndex.load`(표본 커서 PTS, 단일 항등·1배속 편집)와 트랙 `timeRange`·`segments`를 읽기 전용으로 읽어 기록한다. 요구: 트랙 시작 0, 첫 표본 PTS = 트랙 시작, 확인 표본의 PTS가 정확히 i·1001/30000, 각 목표의 `lastIndex(atOrBefore: k/30)`가 가설과 같음, `repeats(sourceFrame:)`가 1002에서만 참. 하나라도 다르면 `HYPOTHESIS_REJECTED`, 색인을 만들 수 없으면 `UNAVAILABLE` → 종합 NOT_APPLICABLE이며 획득을 시작하지 않는다. 기록은 "컨테이너에서 얻은 기대값"이며 AVFoundation의 실제 표본 선택을 독립적으로 증명하지 않는다는 주석을 남긴다.

**획득·Reader:** 멈춘 탐색은 목표마다 정확히 k/30. PLAY는 창마다 시작 프레임에서 확정한 뒤 제품 `play()`로 앞으로 재생하고, 재생 중·시작 뒤·표시 시각 정확·요청 시각이 [k/30, (k+1)/30) 안인 새 버퍼만 받는다. 반복 프레임에 새 버퍼가 없으면 MISSING이며 이전·멈춘 버퍼로 대신하지 않는다. Reader는 Preview 획득 뒤 설치 객체의 사본으로 창마다 읽는다(시간 범위는 끝 제외, 모든 목표 포함). 첫 앞 여유가 기준이고 나머지는 해시만 비교한다(`STABLE`/`UNSTABLE`/`UNAVAILABLE`). `false` 변형은 기준 창에서 진단 해시만.

**비교·판정:** 하나의 비교 함수(`planeEquality`, 보이는 Y·CbCr 직접 비교)를 모든 비교와 대조가 쓴다. 기준 사용 가능 조건: sd709 = anchor VALID, mono09 = `UNANCHORED`(형식 문제 없음, 기준 읽기의 표본이 모두 1/30 격자 위, 경계 창이면 STABLE). 사용할 수 없는 기준으로는 불일치를 확립하지 않는다(NOT_APPLICABLE). 반복 쌍 일관성은 멈춘 탐색·PLAY·Reader 경로마다 따로 기록하고, 인접한 다른 표본이 다른 픽셀일 것은 요구하지 않는다. 종합: NOT_APPLICABLE(표본 대응) → NOT_RUN(활성화·경로) → MISMATCH(유효 기준과 전제 충족 비교의 바이트 차이, 다른 누락이 가리지 않음) → 프로필 일치 판정(sd709 MATCH: 비교 4개·anchor·대조 4개·계획·설치 객체 불변 / mono09 UNANCHORED_MATCH: 표본 대응 CONFIRMED·비교 10개·반복 일관성 3개 CONSISTENT·창 STABLE·대조 4개 등) → 그 밖 INCONCLUSIVE.

**음성 대조 4개:** (1) 교차 프레임: Reader 기준 두 프레임이 바이트로 달라야 평가하고(같으면 "평가 안 됨" → INCONCLUSIVE), Preview 프레임이 다른 프레임 Reader와 달라야 한다. (2) Y 1바이트 변조, (4) CbCr 1바이트 변조: 사본 한 평면만 바꿔 같은 비교 함수로 Reader·원본과 다르다고 나와야 하고, 다른 평면은 같으며, 원래 Preview·Reader 바이트 해시가 그대로여야 한다(기준선 Preview=Reader 필요). (3) STALE: 클립을 잘라 항목·세대를 실제로 바꾼 뒤 이전 항목 획득이 거부돼야 한다. 반복 쌍은 불일치 기대 대조로 쓰지 않는다.

**증거·자원:** JSON에 프로필, 증거 수준, 표본 대응, 창 경계, 프레임 시각, 평면별 해시, 일관성·안정성, 대조, 자원 한도를 남긴다. 덤프는 MISMATCH만 최대 4쌍. 보유 평면은 최대 목표 수 × 3(sd709 6, mono09 15 × 약 3.1 MB).

**검증 상태:** 소스 검토와 컴파일 없는 검사만 했다(괄호 균형, anchor 재대조, 상수, `git diff --check`). **컴파일·typecheck·실행하지 않았다.** 미검증 위험: Swift 5 + 엄격 동시성 경고 가능성, 시간 범위 Reader의 첫 출력 시각·preroll, 사용자 합성기에서 반복 프레임 PLAY 버퍼 존재, 긴 항목(324 s)의 탐색·재생 시작 지연(창별 3초 한도), 09 사본 `MediaProbe` 검사 시간, 컴파일러 RSS 여유 약 34 MiB.

### 0.21 프로필 하네스 DEBUG 빌드 (task 179, 2026-12-01) [확인 — 컴파일만]

- 소유자 승인: task 178을 소스 수준에서 수락, guarded DEBUG 빌드 1회, 정리 없음, 실패 시 수정·재시도 없음.
- task 175 절차 사본(같은 xcodebuild 명령, `DEBUG OTF_IMAGE_IMPORT`, 단일 job, guard 값 그대로). 후보 6개(하네스 `aa8321b7…`) 빌드 전후 불변. 실행 1회.
- **BUILD SUCCEEDED**, exit 0, 오류 0, guard 중지 없음, 184초. 경고 41줄(고유 30)로 task 175와 같은 집합, 새 경고 0. 새 하네스가 앱 대상에서 컴파일됐다.
- 컴파일러 RSS 표본 최대 1238.0 MiB, getrusage 최대 1238.2 MiB(한도 1280 MiB, 여유 약 41.8 MiB — task 175 1245.7 MiB보다 낮음), 트리 최대 1.85 GiB, 동시 컴파일러 최대 1.
- 앱 `DerivedData/SpExportE4d-P1ParityBuild-T179-01/Build/Products/Debug/OnTheFrame.app`, 실행 파일 `bf13e00b61c3b8b1b0259f85d41315ffff6109513e7a740acfe7612de8e7be10`, debug.dylib `01a10b8bc8ad2fa8ff5a8daaefb1512cba7e6c968614ef9cae2a3ca60e4ef4fc`, adhoc 서명 검증 OK, 빌드 gate OK.
- 읽기 전용 바이너리 검사: `-OTFP1ReaderParityProfile`·`sd709`·`mono09`·`UNANCHORED_MATCH`·`sameCompositionUnanchored`·`HYPOTHESIS_REJECTED` 문자열, SD709 anchor 3개 값, 두 fixture 해시, 표본 대응·창·비교·변조 대조 심볼, `VideoSampleIndex.load/lastIndex/repeats` 참조가 있다. **실행 검증이 아니다.**
- 실행으로 확인하지 않은 것: 표본 대응(가설 H), Reader 창 안정성, PLAY 창 획득(반복 프레임 포함), CbCr 대조, SD709 회귀.

### 0.22 SD709 회귀와 CbCr 대조 (task 180, 2026-12-01) [확인 — MATCH]

- task 179 앱(실행 파일 `bf13e00b…`, debug.dylib `01a10b8b…`, 실행 직전 해시·runtime gate 확인)으로 자동 실행 **1회**. `-OTFP1ReaderParityProfile`를 **주지 않았다**. 결과 `profile = sd709`, `evidenceLevel = anchoredComposition` — 기본값 호환 확인. 실행 폴더는 문서 URL과 `-OTFP1ReaderParity` 인수로 함께 넘겼다(task 176 규약). fixture SD709 clone(`5f82fe02…`) 실행 뒤 불변.
- **판정 MATCH**(사유 없음). JSON 필드에서 다시 계산해도 MATCH.
  - 설치 `sharedFrameP1`(1/1/BT.709 video range), 계획 검사 11개 참, 설치 객체 Reader 전후 불변, 항목 출력은 하네스 출력 1개뿐.
  - Reader anchor 5·15 **VALID**. 기준 읽기·`false` 진단 읽기 모두 표본 16개, 격자 밖 0, 해시가 task 176과 같다.
  - 비교 4개 MATCH: 멈춘 탐색 5(5/30), 15(15/30), PLAY 5(요청 0.170771375 s, 시작 0.182 s 뒤), PLAY 15(요청 0.509603334 s, 0.520 s 뒤). 네 버퍼 모두 420v·1920×1080·행 바이트 1920·ITU_R_709_2 첨부 3종. **평면별 전체 SHA-256이 task 176과 같고 anchor와 같다**(프레임 5 Y `ddcee734…`, 프레임 15 Y `eae2658f…`, CbCr `0a215a67…`).
  - 음성 대조 4개 통과: (1) 교차(Reader 5·15가 Y에서 다름 → Preview 5 대 Reader 15 Y 다름), (2) Y 변조(사본 바이트 1,036,800, 기준선 Preview=Reader, 감지, CbCr 그대로, 원래 바이트 불변), (3) STALE(generation 1 → 2, 새 항목도 sharedFrameP1, 이전 항목 획득 거부), (4) **CbCr 변조**(CbCr 사본 바이트 518,400 하나를 바꿔 같은 `planeEquality`로 Reader·원본과 다르다고 감지, Y 사본은 같음, 원래 Preview·Reader 네 평면 해시 불변, 기준선 Preview=Reader). 한 바이트만 바꾼다는 점은 소스(`cb[i] ^= 0x01` 한 번)에 근거하며 JSON에는 위치만 기록된다.
- 로그: 이상 징후·error 0, 모든 요약의 미완료 0, 미해결 0. Reader 합성기 2개는 각각 취소 대상 4개 모두 반환(task 176과 같은 모양, Reader 경로). Preview 합성기(세대 1)는 이번에 취소 대상 1개가 있었고 취소 반환 시점에 이미 반환됨(task 176에서는 0개; 재생 경로의 드문 시나리오는 여전히 발생하지 않음).
- 자원: 2.25초, 앱 트리 RSS 최대 229 MiB, guard 중지·충돌 없음, 하네스가 스스로 종료. 덤프 0.
- **의미:** task 178 프로필 확장이 task 176의 SD709 anchored parity를 바꾸지 않았고 CbCr 전용 대조가 실제 비교 경로에서 작동함을 이 장면에서 확인했다. 실제 미디어 parity나 제품 수락이 아니다.
- 증거 `Results/SpExportE4d-P1Parity-T180-01/`.

### 0.23 mono09 실행 (task 181, 2026-12-01) [NOT_RUN — 하네스 장면 결함]

- task 179 앱(`bf13e00b…`/`01a10b8b…`, 실행 전후 해시·runtime gate 확인)으로 자동 실행 **1회**, `-OTFP1ReaderParityProfile mono09`. fixture는 task 171 검증 사본의 APFS clone(`794f2c1d…`, 실행 뒤 불변). 앱은 1.13초 만에 스스로 종료, guard 중지·충돌 없음.
- **판정 NOT_RUN**(JSON과 다시 계산한 결과 일치). 획득·비교·대조·Reader 읽기 0건, 덤프 0.
- **원인(소스 확인, 미수정):** 하네스가 장면을 `placing(media:at:0, videoLane: Lane.videoID, audioLane: nil, …)`로 만든다. `Timeline.placing`은 소리 트랙이 있는 미디어에 오디오 레인을 요구하고 없으면 `laneKindMismatch`를 던진다(`Timeline.swift` 775행). 09-monochrome은 AAC 소리가 있고 SD709는 없어서 task 176·180에서는 드러나지 않았다. task 178 구현의 결함이며 앱·Engine 결함이 아니다.
- **표본 대응은 실제로 확인됐다(컨테이너 기대값, 관측):** 상태 `CONFIRMED`. 트랙 `timeRange` 0 + 29213184/90000, 편집 구간 1개 = 1배속 이동(원본 2002/30000 → 대상 0, 길이 29213184/90000), 이동 뒤 첫 PTS 0, 표본 9728개. 표본 298–300·998–1002의 PTS가 정확히 i·1001/30000(예: 표본 1000 = 1001000/30000 = 1001/30). 목표 대응 300→299, 1000→999, 1001→1000, 1002→1000(반복), 1003→1001이 가설 H와 같다. 이는 컨테이너 표본 표에서 얻은 기대값이며 AVFoundation의 실제 표본 선택을 증명하지 않는다. 앞의 "편집 목록 미상" 공백은 해소됐다.
- **실행으로 확인되지 않은 것:** 설치 경로·계획, 비교 10개, 반복 쌍 일관성, Reader 창 안정성, 음성 대조 4개 — 모두 미실행.
- 제안(미승인): 장면을 만들 때 미디어에 소리가 있으면 `audioLane: Lane.audioID`를 넘기는 최소 수정(하네스 파일 한 줄 수준) → guarded 빌드 → SD709 회귀 → mono09 재실행. 소리 클립이 함께 놓이면 오디오 믹스가 생기지만 video composition·P1 적격성은 task 171의 같은 영상(소리 포함, sharedFrameP1)과 같은 조건이다(추론, 실행으로 확인 필요).
- 증거 `Results/SpExportE4d-P1Parity-T181-01/`.

### 0.24 하네스 오디오 레인 수정 (task 182, 2026-12-01) [구현, 미컴파일·미실행]

- **소유자 수락:** task 181 NOT_RUN을 수락한다. 실제 미디어 parity는 여전히 미검증이다. 컨테이너에서 얻은 표본 대응은 수락한다: 편집 구간의 1배속 이동(원본 2002/30000 → 대상 0)을 `VideoSampleIndex`가 정규화했고, 그 결과 목표 대응이 가설 H와 같았다. AVFoundation의 실제 표본 선택을 증명하지는 않는다.
- **원인:** 장면 생성이 `audioLane: nil`로 고정돼 있어 소리가 있는 미디어에서 `Timeline.placing`이 `laneKindMismatch`를 던졌다.
- **수정(하네스 파일만, 3행):** `audioLane: media.hasAudio ? Lane.audioID : nil`(기존 공개 API `MediaAsset.hasAudio`, `Timeline.registering`이 같은 값을 `mediaHasAudio`에 넣고 `placing`이 그것으로 검사), 결과 JSON `fixture.hasAudio` 기록, 결과 버전 `p1-reader-parity-182`. 소리 없는 SD709은 이전과 같이 nil이다. 레인 검사를 우회하거나 소리를 제거·변환하지 않는다. `Timeline.swift`는 바꾸지 않았다. 하네스 SHA-256 `53b59cf5f522146837ad81734a506e506c78374ca2a34fbba99bc0c6a74d4d6d`(이전 `aa8321b7…`).
- **호환성 검토(소스 근거):**
  - 레인·클립: `Lane.defaults`에 `audioID`(오디오)가 있다. 소리 클립은 영상 클립과 연결되고 길이가 같아 타임라인 길이(9737)는 그대로다.
  - 계획: `CompositionPlanner`는 영상 명령을 영상 클립 구간에서만 만들고(`CompositionPlanner.swift` 120–139행) 소리는 별도 오디오 트랙(207행)이다. 따라서 명령 1개·[0, 9737/30)·원본 트랙 1개·변환 검사와 `nativeCompositionOneVideoTrack`(영상 트랙만 셈)은 그대로 적절하다. 오디오 믹스는 항목에 붙지만 video composition에는 들어가지 않는다.
  - P1 적격성: task 171에서 같은 영상을 앱으로 가져와(소리 클립 포함) `sharedFrameP1`로 설치된 것이 관측됐다.
  - Reader·서명: Reader는 영상 트랙만(`loadTracks(.video)`) 읽고, 서명은 video composition만 본다.
  - STALE: `trimmingForParity`는 연결된 소리도 함께 자르는 기존 묶음 잘라내기를 쓴다(장면 G 선례). 영상 입력이 바뀌어 항목·세대가 교체된다.
  - 정리·종료: 출력 제거·훅 해제·저장 없는 종료는 소리와 무관하다. PLAY 동안 실제 소리가 난다(일반 재생 유지).
- **계약 유지:** SD709(fixture, 전체 anchor, 비교 4개, 대조 4개, MATCH)와 mono09(fixture, 목표 5개, 실행 시 표본 대응, 비교 10개, 반복 일관성 3개, 경계 창 안정성, 대조 4개, UNANCHORED_MATCH) 그대로. PLAY 누락 예외·목표 변경 없음.
- **검증 상태:** 소스 검토와 컴파일 없는 검사만 했다(괄호 균형, 의도한 줄 외 차이 없음, 상수·anchor 유지, `git diff --check`). **컴파일·실행하지 않았다.** 미검증 가정: 소리 클립이 있는 장면에서도 설치 경로가 `sharedFrameP1`이고 계획 검사가 모두 참일 것(task 171 관측에 근거한 추론), 소리 재생이 PLAY 창 획득 시간에 영향을 주지 않을 것.

### 0.25 조건부 검증 순서 (task 183–185, 2026-12-01) [185 INCONCLUSIVE]

**task 183 — guarded DEBUG 빌드(1회): 통과.** task 179 절차 사본, 후보 6개(하네스 `53b59cf5…`) 전후 불변. **BUILD SUCCEEDED**, exit 0, 오류 0, 새 경고 0, guard 중지 없음, 184초. 컴파일러 RSS 표본 1227.1 MiB, getrusage 1235.9 MiB(한도 1280), 트리 1.84 GiB. 앱 `DerivedData/SpExportE4d-P1ParityBuild-T183-01/…/OnTheFrame.app`, 실행 파일 `b7e76c3ed16b2db19b761da778de1f51c287b96780b1e49e0aac0ce85e357bfe`, debug.dylib `dc9e0d0d45befc0fbc0ee545b9c02604828c2b0d24be2bf312f9a1ef14e8cbeb`, 서명·gate OK, `p1-reader-parity-182` 포함. 증거 manifest `d0cb94db…`.

**task 184 — SD709 회귀(실행 1회): MATCH.** 프로필 인수 없음 → sd709, `anchoredComposition`, `hasAudio = false`. sharedFrameP1, 계획 11/11, 설치 객체 불변, anchor 2개 VALID, 비교 4개 MATCH(평면 SHA-256이 task 176·180과 같음), 대조 4개 통과(CbCr 포함), 판정 다시 계산 MATCH, 이상 징후 0, 2.25초. 증거 manifest `678c009a…`.

**task 185 — mono09(실행 1회): INCONCLUSIVE → 순서 중단.**
- 통과한 것: `hasAudio = true`로 소리 포함 타임라인 구성 성공(task 182 수정 확인), 설치 `sharedFrameP1`, 계획 11/11(명령 [0, 9737/30), 변환 항등), 설치 객체 불변, 표본 대응 CONFIRMED(task 181과 같음), 프레임 300 멈춘 탐색·PLAY MATCH, 음성 대조 4개 통과(교차 300 대 1003은 Y·CbCr 모두 다름), 이상 징후·실패 렌더 0, 5.07초, 정상 종료.
- **관측:** 반복 표본 프레임 1002에 대해
  - PLAY 경계 창은 새 버퍼 88개, 표시 시각 87종(990/30–1077/30)이었고 **1002/30 버퍼가 없었다** → PLAY 1002 MISSING(예외 없음).
  - Reader는 경계 창 세 변형 모두에서 **1002/30 표본을 내지 않았다**([990, 1004)에서 14프레임 중 13, [998, 1004) 6 중 5, [970, 1004) 34 중 33). Reader 합성기 렌더 수도 정확히 그만큼이다.
  - 멈춘 탐색 1002는 표시 시각 1002/30 버퍼를 얻었고 1001과 바이트가 같았다(반복 일관성 CONSISTENT).
- **판정 경로(규칙대로):** Reader 1002 없음 → 경계 창 안정성 UNAVAILABLE → 규칙상 1000·1001·1003 기준도 사용 불가 → 그 비교 6개 NOT_APPLICABLE. PLAY·Reader 반복 일관성 UNAVAILABLE. MISMATCH 없음. 종합 INCONCLUSIVE(JSON과 다시 계산한 결과 일치).
- **판정 밖 관측(기록만):** Reader 1000·1001·1003의 보이는 평면 SHA-256이 모든 앞 여유 변형에서 Preview 멈춘 탐색·PLAY 해시와 같았다. 하네스 비교기로 판정된 결과가 아니므로 MATCH로 세지 않는다.
- **추론(미검증):** 연속 재생과 합성 읽기에서 AVFoundation은 원본 표본이 반복되는 출력 프레임에 별도의 합성 프레임을 요청·제공하지 않고 앞 프레임을 이어 쓴다(Spectrum 시각 코드의 REAL-MEDIA-FIX-01 주석과 같은 방향). 그렇다면 현재 mono09 계약(PLAY·Reader에서 1002의 정확한 버퍼 요구)은 이 미디어에서 충족될 수 없다. 계약을 바꿀지는 소유자 결정이다.
- 증거 `Results/SpExportE4d-P1Parity-T185-01/`(manifest `bb22566829e715a28d8fe1413fa6c16cf1555c511ddbd1d89e5a5ae0abc67388`).

### 0.26 반복 표본 parity 계약 검토 (task 186, 2026-12-01) [제안]

> **이후(task 187–190):** 소유자가 이 제안을 보정과 함께 승인했다(성공 판정 `UNANCHORED_OUTPUT_MATCH`, Preview는 `OUTPUT_SEQUENCE_CONSISTENT`, 반복 표본 대조 4개, 제품 합성기 계측 없음). 구현·실행 결과는 §0.27이다.

**소유자 수락(task 186 승인):** task 183 빌드, task 184 SD709 MATCH, task 182 오디오 레인 수정의 런타임 확인(task 185에서 `hasAudio = true` 타임라인 구성 성공)을 수락한다. task 185 INCONCLUSIVE는 그대로 보존한다. task 185의 정식 MATCH는 프레임 300의 두 비교(멈춘 탐색·PLAY)뿐이며, 1000·1001·1003의 Reader·Preview 해시 동일은 보조 관측이지 추가 MATCH가 아니다.

**task 185 판정 재구성(변경 없음):** Reader 1002 없음 → 경계 창 안정성 UNAVAILABLE → 1000·1001·1003 기준 사용 불가 → 비교 6개 NOT_APPLICABLE, PLAY 1002 MISSING, PLAY·Reader 반복 일관성 UNAVAILABLE, 불일치 없음 → INCONCLUSIVE. 남은 증거로 다시 계산해도 같다.

**프레임 1002 누락 분석**

| 주장 | 근거 | 종류 |
| --- | --- | --- |
| 1001·1002 → 원본 표본 1000 | `sampleMapping` CONFIRMED(편집 이동 2002/30000 정규화 뒤 표본 PTS·`lastIndex`·`repeats`) | 컨테이너 기대값(관측) |
| 멈춘 탐색 1002의 정확한 획득 | 표시 시각 1002/30 버퍼, 확정 뒤 1.5 ms | 관측 |
| 멈춘 탐색 1001 = 1002 바이트 | `repeatConsistency` pausedSeek CONSISTENT(Y·CbCr 직접 비교) | 관측 |
| PLAY에 1002/30 버퍼 없음 | 1002 `attempts = 0`(정확한 표시 시각 일치 전에는 거르지 않으므로 하네스 걸러냄 아님), 경계 창 복사 88개·표시 시각 87종(990/30–1077/30, 88칸) | 관측 |
| Reader에 1002/30 표본 없음 | 세 경계 읽기 모두 표본 수 = 칸 수 − 1(13/14, 5/6, 33/34), 첫·끝 시각 990/30·1003/30 등 | 관측 |
| Reader 합성기가 1002 요청을 받지 않음 | Reader 합성기 6개 모두 admitted = composed = 표본 수(11, 11, 13, 13, 5, 33), 취소 대상 0 | 관측 |

- **원인 위치:** Reader 경로에서는 합성 요청 단계에서 이미 빠졌다(합성기 수락 수가 근거). 하네스 시각 규칙·걸러냄은 원인이 아니다(소스·`attempts` 근거).
- **소스 근거 가설:** P1 명령 `SharedFramePreviewInstruction.containsTweening = false`(`SharedFramePreview.swift` 359행). 문서화된 API 의미대로라면 원본 프레임이 같은 시각에 AVFoundation은 합성을 다시 요청하지 않고 앞 결과를 쓸 수 있다. 이 저장소에서 그 동작을 직접 검증하지는 않았다(미검증 framework 동작). 이미지 미리보기 명령은 `true`다.
- **PLAY 경로 미해결:** Preview 합성기 요약(수락 123)은 요청 시각을 남기지 않아 PLAY에서 1002 요청이 있었는지 알 수 없다. 복사 88개 중 표시 시각이 겹친 1개가 무엇인지(예: 1002 칸에서 1001 버퍼가 다시 왔는지)도 기록되지 않았다. Reader 표본의 지속 시간도 기록되지 않았다.
- **추론하지 않는 것:** 출력 시각이 빠졌다는 사실만으로 앞 프레임 재사용이나 화면 표시 구간을 확정하지 않는다.

**제안 계약 — 두 구성 요소로 분리**

1. **직접 픽셀 parity(mono09):** 목표 300·1000·1001·1003, 멈춘 탐색·PLAY 각 4개 = 비교 8개. 보이는 Y/CbCr 직접 비교(`planeEquality`), 정확한 k/30, 420v·크기·색 첨부, PLAY 신선도, 항목·세대 보호를 그대로 요구한다. 해시만으로 대신하지 않는다.
2. **반복 표본 동작(프레임 1002, 명시적 목표로 유지):**
   - 전제: 표본 대응 CONFIRMED, 멈춘 탐색 1002 정확 획득, 멈춘 탐색 1001 = 1002(직접 비교).
   - Reader 시간 범위: 각 Reader 표본의 PTS와 **지속 시간**을 기록하고, 1001 표본이 [1001/30, 1003/30)을 정확히 덮는지(PTS 1001/30, 지속 2/30, 다음 표본 1003/30)를 유리수로 판정한다.
   - Preview 출력 시간 범위: PLAY 창의 모든 복사 버퍼(요청 item 시각, 반환 표시 시각, host 시각)를 기록해, 요청이 [1002/30, 1003/30)에 있는 동안 새 표시 시각이 없었거나 다시 온 버퍼가 1001이었는지, 그리고 1003/30 버퍼가 그 뒤 처음 온 새 시각인지 판정한다.
   - Preview 화면 표시 범위: AVPlayerLayer 주사 출력은 관측 수단이 없으므로 항상 `UNOBSERVABLE`로 기록하고 통과로 보지 않는다.

**프레임별 Reader 안정성(제안):** 창 단위 대신 프레임마다, 그 프레임을 포함하는 모든 읽기 변형([290, 301); [990, 1004)·[998, 1004)·[970, 1004))에서 분류한다.
- `STABLE`: 포함해야 할 모든 변형에 있고 해시가 같으며 형식 문제 없음.
- `UNSTABLE`: 모든 변형에 있으나 해시가 다름.
- `PARTIAL`: 일부 변형에만 있음.
- `ABSENT`: 모든 변형에 없음(반복 표본 계약에서 다룸).
- `INVALID`: 형식·첨부 문제.
- 직접 비교 기준은 `STABLE`(단일 변형 창은 격자 위 기준 읽기)만 쓴다. 한 프레임의 누락이 다른 프레임의 안정성을 무효로 만들지 않는다. 증명된 바이트 불일치는 다른 곳 누락과 관계없이 MISMATCH로 남는다. 안정성은 고른 경계 프레임에서만 확인된다는 한계는 유지한다.

**분류와 종합 판정(제안)**

| 항목 | 값 |
| --- | --- |
| `pixelParity` | MATCH(8개 모두) / MISMATCH / INCOMPLETE |
| `repeatOutputPresence` (경로별: pausedSeek, play, reader) | PRESENT / OMITTED / UNOBSERVED |
| `readerTemporalCoverage` | COVERED / NOT_COVERED(틈·겹침·지속 부족) / UNRESOLVED |
| `previewOutputCoverage` | COVERED / NOT_COVERED / UNRESOLVED |
| `previewPresentationCoverage` | UNOBSERVABLE(항상) |
| `evidenceCompleteness` | COMPLETE_FOR_OUTPUT / INCOMPLETE |

- **우선순위:** NOT_APPLICABLE(표본 대응) → NOT_RUN → **MISMATCH**(픽셀 불일치) 또는 **TEMPORAL_FAULT**(원본이 바뀌는 프레임의 누락, 덮지 못함, 반복 쌍 불일치) → 성공 판정 → INCONCLUSIVE.
- **성공 판정 이름:** 화면 표시 범위를 관측할 수 없으므로 "완전한" `UNANCHORED_MATCH`는 선언하지 않는다. 대신 **`UNANCHORED_OUTPUT_MATCH`**(제안)를 쓴다: 픽셀 8개 MATCH, 4개 목표 STABLE, 표본 대응 CONFIRMED, 멈춘 탐색 반복 CONSISTENT, Reader·Preview 출력 시간 범위 COVERED, 대조 모두 통과. 결과에 `previewPresentationCoverage = UNOBSERVABLE`을 한계로 남긴다. `UNANCHORED_MATCH`라는 이름은 현재 API로 달성할 수 없음을 기록한다(소유자 결정).
- 컨테이너가 반복을 예측한다는 이유만으로 누락을 받아들이지 않는다: 누락은 위 시간 범위 증거가 COVERED일 때만 "예상된 반복 누락"이다.

**추가 음성 대조(제안, 기존 4개 유지):**
- (5) 다른 원본 표본의 누락: 기록된 표본 목록에서 1003을 지운 합성 입력을 같은 분류기에 넣어 `TEMPORAL_FAULT`가 나와야 한다.
- (6) 지속 시간 부족: 1001 표본 지속을 1/30로 바꾼 합성 입력 → `NOT_COVERED`.
- (7) 앞 프레임 대체 오류: 실제 데이터에서 Reader 1003 ≠ Reader 1001일 때(관측상 해시가 다름) 멈춘 탐색 1003이 멈춘 탐색 1001과 달라야 한다(같으면 대체 오류). Reader 두 프레임이 같으면 "평가 불가".
- (8) 한 프레임만 불안정: 한 변형에서 1001 해시 하나만 바꾼 합성 입력 → 1001만 `UNSTABLE`, 1000·1003은 `STABLE`.
- (5)(6)(8)은 실제 측정값의 사본으로 만든 합성 입력이며 원래 기록은 바꾸지 않는다.
- SD709 anchored MATCH 계약은 바꾸지 않는다(새 분류는 mono09 프로필에만 적용).

**최소 구현(제안, 미구현):** `P1PreviewReaderParity.swift`만(약 +150–200행).
- `read`: 표본마다 PTS·`CMSampleBufferGetDuration`(창당 최대 34개).
- `acquirePlay`: 창마다 복사 버퍼 목록(요청·표시·host 시각, 최대 약 100개)과 [1001/30, 1003/30) 요청 구간의 poll 요약.
- 새 함수: 프레임별 안정성, Reader·Preview 출력 시간 범위 분류, 대조 (5)–(8).
- mono09 프로필: `pixelTargets` [300, 1000, 1001, 1003], `repeatTargets` [1002](멈춘 탐색 정확 획득 요구, PLAY·Reader는 존재·시간 범위로 분류), 판정 `UNANCHORED_OUTPUT_MATCH`.
- 결과 필드: `pixelParity`, `repeatOutputPresence`, `readerTemporalCoverage`, `previewOutputCoverage`, `previewPresentationCoverage`, `evidenceCompleteness`, `frameStability`, `readerSamples`, `playBufferLog`.
- 제품 렌더링·PlayerItem·합성기 일정은 바꾸지 않는다. PLAY에서 Preview 합성기가 1002 요청을 받았는지 직접 보려면 `SharedFramePreview`에 DEBUG 요청 시각 기록이 필요하다(제품 소스, 이번 제안 밖). 출력 시간 범위 판정에는 필요하지 않다.
- 자원: 기록은 수 KB, 컴파일러 RSS 여유 약 44 MiB(task 183 1235.9 MiB).

**조건부 순서(제안, 각 단계 통과 조건):** 구현 → guarded 빌드(성공·새 경고 0·guard 중지 없음) → SD709 회귀(MATCH·해시 task 176/180/184와 같음·대조 4개 + 새 대조 중 SD709 적용분 통과) → mono09(`UNANCHORED_OUTPUT_MATCH`가 아니면 중단·보고).

### 0.27 반복 표본 출력 parity 순서 (task 187–190, 2026-12-01) [190 INCONCLUSIVE]

> **이후(task 191–194):** 소유자가 187–189와 190의 픽셀 8/8·출력 순서를 수락했다(190 전체 INCONCLUSIVE 보존). 대체 타이밍 API도 지속 시간을 주지 않았다. §0.28.

**task 187 — 하네스 구현(소스만):** `P1PreviewReaderParity.swift`만(866 → 1139행, 삭제 57·추가 330, SHA-256 `6415052f777497ec08ee9f7953016f20d2dc6a1c686cec02a50534b6dd980381`, 결과 버전 `p1-reader-parity-187`).
- 프로필에 `pixelTargets`·`repeatTargets` 추가(sd709 [5, 15]/[]; mono09 [300, 1000, 1001, 1003]/[1002]), mono09 판정 이름 `UNANCHORED_OUTPUT_MATCH`.
- 프레임별 Reader 안정성 `frameStability`: STABLE / UNSTABLE / PARTIAL / ABSENT / INVALID / SINGLE_WINDOW_VALID(한 변형만: 유효한 기준이지만 여러 창 안정성 미시험 — 프레임 300).
- Reader 표본마다 PTS와 `CMSampleBufferGetDuration` 기록(읽기당 최대 64), 시간 범위가 있는 읽기는 범위 끝까지 읽는다(sd709의 시간 범위 없는 읽기는 이전과 같이 목표 뒤 중단).
- `readerCoverage`: 기록된 지속 시간으로만 [r/30, (r+1)/30)을 판정(PTS로 추론하지 않음). 누락된 반복 프레임은 (r−1)/30 표본이 덮고 (r+1)/30 경계에서 끝나야 COVERED, 틈·겹침·부족은 NOT_COVERED, 지속 시간이 무효면 UNRESOLVED. 컨테이너가 예상하지 않은 누락은 TEMPORAL_FAULT.
- 표본 대응에 Reader 창 범위 안의 컨테이너 반복 프레임 집합(`windowRepeatFrames`)을 더해 가설의 반복 집합과 같아야 CONFIRMED.
- PLAY 기록: 복사한 모든 버퍼와 반복 프레임 주변 요청의 poll(요청·표시·host 시각, 버퍼 주소·IOSurface ID, 창당 최대 300). `outputSequence`: PRESENT/OMITTED/UNOBSERVED와 `OUTPUT_SEQUENCE_CONSISTENT` / `_INCONSISTENT` / `UNRESOLVED`(반복 구간 요청 poll 최소 3개). 화면 표시 범위는 항상 `UNOBSERVABLE`.
- 직접 비교는 pixelTargets만(mono09 8개), 반복 쌍 일관성은 멈춘 탐색 필수, PLAY·Reader는 전달됐을 때만 판정(아니면 NOT_DELIVERED).
- 반복 표본 대조 4개(실제 분류·비교 함수, 사본 입력): (5) Reader 기록 사본에서 (r−2)=1000 표본 제거 → 예상하지 않은 누락 검출, (6) 덮는 표본 지속 시간을 반으로 → 원래 COVERED일 때 NOT_COVERED, (7) Preview 1001 바이트를 1003 자리에 → 유효한 Reader 1003 기준과 불일치, (8) 한 변형의 1001만 바꿈 → 1001만 UNSTABLE.
- 판정 순서: NOT_APPLICABLE → NOT_RUN → MISMATCH → TEMPORAL_FAULT → 성공 → INCONCLUSIVE. `evidenceCompleteness` COMPLETE / COMPLETE_FOR_OUTPUT / INCOMPLETE. SD709 계약(anchor, 비교 4개, 대조 4개, MATCH)은 그대로.
- 소스 검사: 괄호 균형, anchor 두 로그와 재대조, 상수, `git diff --check` 통과.

**task 188 — guarded DEBUG 빌드(1회): 통과.** task 183 절차 사본, 후보 6/6 전후 불변, **BUILD SUCCEEDED**, exit 0, 오류 0, 새 경고 0, guard 중지 없음, 179초, 컴파일러 RSS 표본 1238.1 MiB / getrusage 1239.5 MiB(한도 1280), 트리 1.84 GiB. 실행 파일 `6f398dc1ecd829ab67af68f2f758253784265de334aa168fe766f1a6551c44c4`, debug.dylib `b9920e80116e8d7ec0b1e97979cfc1560d5888e264856e7369e520a42c22272b`, 서명·gate OK, 새 판정·분류 문자열과 심볼 포함. 증거 manifest `7f8da92e…`.

**task 189 — SD709 회귀(실행 1회): MATCH.** 기본 sd709, `anchoredComposition`, `hasAudio = false`, anchor 2개 VALID, 비교 4개 MATCH(평면 SHA-256이 task 176·180·184와 같음), 대조 4개 통과, `evidenceCompleteness` COMPLETE, 판정 다시 계산 MATCH. 관측: STALE 대조로 만든 교체 항목(종료 20 ms 전 생성)의 `appWillTerminate` 분리 요약에 `outstanding = 1`(수락 2, 진입 1, 반환 1) — 종료 시 처리 중이던 요청으로, 기존 "종료 수명 주기 INCOMPLETE_EVIDENCE" 범주이며 시험 대상 항목이 아니고 이상 징후가 없어 판정에 들어가지 않는다. 증거 manifest `711c713c…`.

**task 190 — mono09(실행 1회): INCONCLUSIVE → 순서 중단.**
- 통과: 소리 포함 타임라인, `sharedFrameP1`, 계획 11/11, 설치 객체 불변, 표본 대응 CONFIRMED(`windowRepeatFrames` [1002]), **직접 픽셀 parity 8/8 MATCH**(300·1000·1001·1003 × 멈춘 탐색·PLAY), 프레임 안정성 1000·1001·1003 STABLE·300 SINGLE_WINDOW_VALID·1002 ABSENT, 멈춘 탐색 1001 = 1002(CONSISTENT), **Preview 출력 순서 `OUTPUT_SEQUENCE_CONSISTENT`**(1001 버퍼 poll 76 IOSurface 401 → 1001 요청 4개·1002 요청 5개 동안 새 버퍼 없음 → 1003 버퍼 poll 86 IOSurface 496), 대조 7개 통과(교차, Y, CbCr, STALE, repeat-5, repeat-7, repeat-8), 이상 징후 0.
- **INCONCLUSIVE 이유(관측):** `CMSampleBufferGetDuration`이 모든 Reader 합성 출력 표본에서 무효(0/0)였다(읽기 6개, 유효 0). 설계대로 PTS에서 지속 시간을 추론하지 않으므로 Reader 시간 범위는 UNRESOLVED이고, 대조 repeat-6은 원래 범위가 COVERED가 아니어서 "평가 안 됨"이다. 불일치·TEMPORAL_FAULT는 없다.
- 관측: 두 PLAY 창 모두 시작 프레임(290/30, 990/30)이 재생 시작 때 다른 IOSurface로 두 번 전달됐다(task 185의 "복사 88개·표시 시각 87종"도 같은 형태였을 것으로 추론).
- 남은 공백: Reader 출력의 시간 범위를 확정할 지속 시간 정보가 이 API로는 나오지 않는다. 다른 근거(예: 출력 sample timing 배열, 또는 Reader 출력의 다음 PTS를 정의상 지속 끝으로 받아들일지에 대한 소유자 결정)가 필요하다. 화면 표시 범위는 여전히 관측 불가이며, `containsTweening` 원인 가설은 미검증이다.
- 증거 `Results/SpExportE4d-P1Parity-T190-01/`(manifest `a8a98c3720d078936786db555d4800ec4f440a215cdf58c9596bed072c6cfbd1`).

### 0.28 Reader 타이밍 진단과 원본 충실도 관문 (task 191–194, 2026-12-01) [194 INCONCLUSIVE]

> **이후(task 195):** 소유자가 191–194를 수락하고 Reader 지속 시간 조사를 종료했다(시간 범위는 공백으로 보존). 아래 '권고'는 이 결정으로 처리됐다. 초기 충실도 범주 8개가 승인됐다. §0.29.

**소유자 수락(task 191 승인):** task 187–189를 검증 범위 안에서 수락한다. task 190의 직접 픽셀 parity 8/8 MATCH와 관측된 `OUTPUT_SEQUENCE_CONSISTENT`를 수락하고, task 190 전체 판정 INCONCLUSIVE는 그대로 둔다.

**task 191 — Core Media 타이밍 API 검토 [확인: 문서·SDK].** 근거: Xcode 27.2 SDK `CoreMedia.framework/Headers/CMSampleBuffer.h`(SHA-256 `d45f80d5…`, 선언 1209–1395행)와 Apple 개발자 문서(각 함수의 JSON 문서 페이지).

| API | 문서상 의미 | 독립성 |
| --- | --- | --- |
| `CMSampleTimingInfo.duration` | "The duration of the sample." 표본별 표시 길이 | 버퍼에 저장된 타이밍 원본 |
| `CMSampleBufferGetSampleTimingInfo(_:at:timingInfoOut:)` | 지정한 표본의 `CMSampleTimingInfo`. 타이밍이 없으면 `kCMSampleBufferError_BufferHasNoSampleTimingInfo`(-12736) | 같은 저장값 |
| `CMSampleBufferGetSampleTimingInfoArray` | 표본별 배열. 항목 하나면 모든 표본에 적용. 타이밍이 없으면 -12736, 필요 개수 0 | 같은 저장값 |
| `CMSampleBufferGetDuration` | "개별 표본 지속 시간의 합". 오류 시 `kCMTimeInvalid` | 저장값에서 계산 |
| `CMSampleBufferGetOutputDuration` | `(Duration − TrimDurationAtStart − TrimDurationAtEnd) / SpeedMultiplier` | Duration에서 파생 |
| `CMSampleBufferGetOutputSampleTimingInfoArray` | 출력(트림·속도 반영) 타이밍 배열 | 같은 저장값에서 파생 |

결론: 다섯 값은 모두 같은 버퍼의 타이밍 저장값을 읽거나 그것에서 계산한다. 서로 맞는지는 일관성 검사일 뿐 독립 확인이 아니다. 출력 쪽 API가 있다고 해서 유효한 증거를 준다고 가정하지 않는다. `AVAssetReaderVideoCompositionOutput` 문서는 내보내는 표본의 타이밍·지속 시간에 대해 아무것도 말하지 않는다(확인한 페이지 기준). 부모 `AVAssetReaderOutput` 페이지는 읽지 않았다.

**task 191 — 하네스 변경(`P1PreviewReaderParity.swift`만, 1139 → 1284행, SHA-256 `e6a2e87c07d170a569faf551b01d69157b240315d09d01c85b0c87e5de444671`, 결과 버전 `p1-reader-parity-191`).**
- Reader 표본마다 다섯 API의 상태 코드와 원래 값(value, timescale, flags, epoch, numeric)을 기록한다(`captureTiming`). PTS, 표본 수, DTS, 출력 PTS도 함께 남긴다.
- `durationEvidence`(순수 함수): 표본이 하나이고, 표본별 타이밍을 상태 0으로 얻었고, 그 지속 시간이 수치이며 0보다 크고, PTS가 버퍼 PTS와 같고, `CMSampleBufferGetDuration`과 타이밍 배열이 같은 값을 주고, 수치로 나온 출력 쪽 값도 모두 같을 때만 VALID다. 아니면 UNRESOLVED / NO_TIMING_INFO / INVALID / CONFLICT. 다음 표본 PTS에서 지속 시간을 만들지 않고, 공칭 프레임 길이로 대신하지 않는다.
- Reader 시간 범위 분류는 VALID 지속 시간만 쓴다. 나머지 규칙(직접 비교, 프레임 안정성, 출력 순서, 음성 대조, 판정 순서, 대조 8개)은 그대로다.
- repeat-6: 관측 범위가 COVERED면 기존처럼 관측 기록 사본으로 평가한다. 아니면 **합성 입력**으로 평가한다. 실제 분류 함수로 양성 기준(COVERED)을 먼저 확인하고, 덮는 표본을 줄인 경우(NOT_COVERED)를 확인한다. 이 대조는 `evidence = "synthetic"`으로 표시한다. 통과해도 판정 사유("control passed on synthetic input only")로 남아 성공 판정을 열지 못한다. 관측된 Reader 시간 범위로 세지 않는다.
- 수명 주기 기록: STALE 교체 항목의 식별자와 관측 시각, 결과를 쓴 시각을 `lifecycleNotes`에 남긴다. 기록만 하고 판정에는 쓰지 않는다. 대기는 추가하지 않았다.
- 검사: 역변환으로 task 187 파일 해시(`6415052f…`)를 재현해 의도한 변경만 있음을 확인했고, 괄호 균형, 공백, 상수·anchor 존재, Swift 이름(apinotes)을 확인했다. 컴파일하지 않았다.

**task 189 `outstanding=1` 검토 [관측 + 추론].** 보존된 로그: STALE 대조로 만든 교체 항목 `ebdd92899ae803f8`(합성기 `674dfcaf…`)가 설치 20 ms 뒤 `appWillTerminate`로 분리됐고, 그 시점 요약은 수락 2, claim 2, 렌더 진입 1, 반환 1, 미완료 1, 취소 3회(대상 0), 미해결 0, 이상 징후 0이었다. 수락·claim됐지만 아직 렌더에 들어가지 않은 요청이 종료 시점에 남아 있었던 것으로 보인다(추론). 프로세스가 곧바로 끝나므로 그 뒤 반환 여부는 관측할 수 없다. 하네스로 더 강한 증거를 얻는 방법을 검토했다: 장부(`SharedFrameRequestLedger.outstandingCount`, `diagnosticsSnapshot`)와 합성기 타입은 Engine 모듈 내부라 앱 대상에서 읽을 수 없고, 읽으려면 Engine 변경이 필요하다(범위 밖). 종료 전에 기다리는 것은 임의 지연이거나 요청 완료를 증명하지 않는 대리 조건이라 문제를 가릴 수 있어 넣지 않았다. 결론: 종료 수명 주기 INCOMPLETE_EVIDENCE로 유지하고, 요청 완료를 주장하지 않는다. task 193(22.8 ms)·194(97.2 ms)에서 같은 교체 항목의 종료 요약은 수락 1·반환 1·미완료 0이었다. 깨끗한 두 표본이 재발 불가를 뜻하지는 않는다.

**task 192 — guarded DEBUG 빌드(1회): 통과.** task 188 절차 사본(guard 본문 동일), 후보 6/6 전후 불변, **BUILD SUCCEEDED**, exit 0, 오류 0, 경고 41행·고유 31종이 task 188과 같음(새 경고 0), guard 중지 없음, 193초, 컴파일러 RSS 표본 1232.1 MiB / getrusage 1241.2 MiB(한도 1280), 트리 1.85 GiB, 저장공간 +388,096 KiB. 실행 파일 `20d60ee7eeea3edc0b2c6a705dc936321c15404be77d87fa07335522168e8b59`, debug.dylib `2c1eb886c56dd2b0c541f10bfe4ca1a4a42237bbd4b6f25d1ef223af3983add5`, 서명·gate OK, 새 문자열·심볼과 Core Media 타이밍 함수 6개 import 확인. 증거 manifest `d2be2b3f…`.

**task 193 — SD709 회귀(실행 1회): MATCH.** 기본 sd709, anchor 5·15 VALID, 비교 4개 MATCH, Preview·Reader 평면 SHA-256이 task 189·anchor와 같음, 대조 4개 통과(모두 runtime), `evidenceCompleteness` COMPLETE, 2.88초, 이상 징후 0, 모든 합성기 요약 미완료 0. 새 타이밍 기록: 모든 Reader 표본이 표본 1개, 표본별 타이밍 상태 0이지만 지속 시간 0/0(플래그 0, 비수치) → INVALID(sd709 판정에는 쓰지 않음). 증거 manifest `d59c81aa…`.

**task 194 — mono09 타이밍 진단(실행 1회): INCONCLUSIVE 유지 → 순서 중단.**
- 유지된 것: 소리 포함 `sharedFrameP1`, 계획 11/11, 설치 객체 불변, 표본 대응 CONFIRMED(`windowRepeatFrames` [1002]), 직접 비교 8/8 MATCH(모든 평면 해시가 task 190과 같음), 프레임 안정성(300 SINGLE_WINDOW_VALID, 1000·1001·1003 STABLE, 1002 ABSENT), 멈춘 탐색 1001 = 1002, Preview 출력 순서 `OUTPUT_SEQUENCE_CONSISTENT`(1001 버퍼 poll 92 IOSurface 476 → 1001 요청 5개·1002 요청 6개 동안 새 버퍼 없음 → 1003 버퍼 poll 104 IOSurface 475), runtime 대조 7개 통과.
- **Reader 타이밍(관측, 읽기 6개의 표본 86개 전부, 누락 기록 0):** 표본 수 1. `CMSampleBufferGetSampleTimingInfo` 상태 0, 지속 시간 value 0 / timescale 0 / flags 0(비수치), DTS도 같음. `CMSampleBufferGetDuration`·`CMSampleBufferGetOutputDuration` 0/0 flags 0. 두 타이밍 배열 함수 상태 0, 필요 항목 1, 지속 시간 0/0 flags 0. PTS는 모든 소스(표본별 타이밍, 두 배열, 출력 PTS)에서 수치(flags 1)이고 버퍼 PTS와 같다. 모든 표본 `durationEvidence` INVALID.
- 판정: Reader 1002 시간 범위 UNRESOLVED(세 경계 변형 모두 OMITTED, 예상하지 않은 누락 없음). repeat-6은 합성 입력에서만 통과(양성 COVERED, 단축 NOT_COVERED)했고 판정 사유로 남는다. 불일치·TEMPORAL_FAULT 없음. 계약은 바꾸지 않았고 추가 실험·재시도는 하지 않았다.
- 해석(추론): 이 경로의 합성 출력 버퍼에는 표시 시각만 있고 지속 시간이 없다. 이 API들로는 Reader 시간 범위를 확립할 수 없다.
- 증거 manifest `a1adaa04…`.

**권고(제안, 소유자 결정 필요):** Reader 시간 범위를 **범위가 정해진 증거 공백**으로 남기고 다음 제품 개발 단계로 진행하는 것을 권한다. 이유: 직접 픽셀 parity와 Preview 출력 순서는 두 번(task 190·194) 같은 결과였고, 남은 공백은 Reader 쪽 지속 시간이 API에서 나오지 않는다는 것 하나이며, 판정 규칙을 약하게 하지 않고는 닫을 수 없다. 이 공백을 받아들이면 mono09 판정은 INCONCLUSIVE 그대로이고, P1 수락 판단에서 "실제 미디어 반복 표본의 Reader 시간 범위 미확립"을 명시 한계로 둔다.

**원본 충실도 관문(D-052, PRODUCT R-51) [소유자 결정 + 제안].** 소유자 결정 내용은 R-51·D-052에 있다. 이 절은 현재 증거와 공백을 정리하고 검증 표를 제안한다. **아직 확립되지 않음.** 원본 충실도, Preview/Reader parity, 최종 내보내기 충실도는 서로 다른 증거다.

| 단계 | 영상: 있는 증거(범위) | 영상: 공백 | 정지 이미지: 있는 증거 | 정지 이미지: 공백 |
| --- | --- | --- | --- | --- |
| 원본 디코딩·해석 | `SourceColorNormalizer` 독립 기준 시험 6/6(task 162, Engine, 통제된 fixture). D-047 잠정 정책(모호한 색 정보 추측 안 함, SD601은 P1 부적격 → 기존 경로). Reader 기준 디코딩은 `alwaysCopiesSampleData = false`일 때만 독립 YUV와 일치(원인 미확인) | 표기 없음·모호한 메타데이터·HDR·다른 코덱의 최종 정책(D6 열림), 실제 미디어 종류별 검증 | ICC·Display P3 프로필을 실제 색 공간으로 해석해 Preview sRGB 버퍼로 명시 변환, 원본 ICC·치수·방향·알파 보존(DEBUG 게이트 구현) | 독립 기준과 비교한 디코딩 값 수락 증거를 이 문서들에서 찾지 못함 |
| 독립 기준 대비 Preview | SD709: Engine anchor(task 162/169) = 앱 Preview = Reader(task 176·180·184·189·193). 이 연결의 독립 기준성은 Engine 시험에서 온다 | mono09는 anchor 없음(Preview = Reader만). 화면 표시(scan-out)는 관측 안 함. 다른 미디어 종류 없음 | 없음 | 전부 |
| 인코딩 전 렌더 | S2B DEBUG 경로에서 인코딩 전 합성기 출력 캡처(task 136·139). 차이는 인코딩 뒤에만 나타남 | 독립 기준 대비 D 경계 x=59·Cp13 색차 잔차 미해결, 제품(non-DEBUG) 경로 없음 | 없음 | 전부 |
| 디코딩한 최종 내보내기 | S6 여섯 표본 원본 판별·시각 PASS | legacy C7(기하) FAIL, S6 화소 충실도 미해결, 인코딩 출력 충실도 한도 미정, E2 원본 프레임 불일치(A-003) | IMG-1A 격리 실험은 REVISE(공통 sRGB 품질 기준 미달, 제품 채택 불가) | 제품 경로 증거 없음 |
| 타이밍 | S6 시각 정확(29.97 → 30), mono09 반복 표본의 Preview 출력 순서 CONSISTENT | Reader 시간 범위 공백(위), F1 재생 시작 프레임, A-010 frame 0 불일치 | 해당 없음(지속 시간은 편집 값) | 이미지 클립 시간 경계의 출력 프레임 검증 |
| 회귀 | SD709 parity 반복(같은 해시) | 영상 종류별 회귀 묶음 없음 | 없음 | 전부 |

**제안: 범위를 정한 종단 충실도 검증 표(미승인, 수치 기준 없음).**
- 미디어(최소 묶음): 영상 — SD709 fixture(표기 있음), SD601 fixture(표기 있음, 현재 부적격 경로), 표기 없는 SD·HD fixture 각 1개, 소유자 실제 영상 09(격리 사본). 정지 이미지 — sRGB JPEG, Display P3 JPEG, 알파 있는 PNG 각 1개(생성 fixture 우선, 소유자 파일은 승인 시).
- 단계별 독립 기준: (1) 디코딩 — 앱 경로와 별개인 기준 디코딩(영상은 검증된 기준 YUV, 이미지는 ImageIO/ColorSync로 만든 기준 RGB와 선언된 변환식), (2) Preview — 설치된 Preview 출력 버퍼 대 (1)에서 같은 변환식으로 만든 기준, (3) 인코딩 전 — 쓰기 직전 합성 출력 대 같은 기준, (4) 최종 — 내보낸 MP4를 독립 디코딩한 값 대 같은 기준, 손실 인코딩 차이는 (3)과 (4)의 차로 따로 기록, (5) 타이밍 — 출력 프레임별 원본 표본 판별.
- 판정: 단계마다 MATCH / 허용 범위 안 / 불일치 / INCONCLUSIVE를 따로 낸다. 허용 범위 값, 지원 포맷, 색 공간 보장은 **소유자 승인 전까지 비워 둔다**. Preview/Reader 일치는 (2)의 대체 증거가 아니다.
- 크기: 영상 5종 × 대표 프레임 2–3개, 이미지 3종 × 1장. 빌드·실행 횟수와 저장공간은 각 단계 승인 때 정한다.

### 0.29 P1 수락 준비·Release 검증 설계·P3 회귀·원본 충실도 로드맵 (task 195, 2026-12-01) [설계]

조사·설계·문서만이다. 빌드, 시험, 앱 실행, 미디어 검사는 하지 않았다. 아래에서 **[관측]**은 보존된 실행 증거, **[소스]**는 읽기 전용 소스 확인, **[제안]**은 소유자 승인 전 절차, **[가정]**은 확인하지 않은 전제다.

**소유자 결정(task 195 승인, 2026-12-01):**
- task 191–194를 검증 범위 안에서 수락한다. mono09 INCONCLUSIVE는 그대로다.
- Reader 지속 시간 조사를 **종료**한다. Reader 시간 범위는 해결되지 않은 증거 공백으로 남는다. 이 실험을 다시 열지 않는다.
- 종료 수명 주기 공백(task 172 분리 뒤 활동·합성기 해제, task 189 `outstanding=1`)은 앞으로의 수명 주기·메모리 감사로 넘긴다. 해소된 것이 아니다.
- R-51/D-052는 v1.0 필수 관문으로 유지한다(미충족).
- 초기 충실도 검증 표의 미디어 범주를 승인한다: 영상 5종(SD709, SD601, 표기 없는 SD, 표기 없는 HD, 09-monochrome 실제 영상), 정지 이미지 3종(sRGB JPEG, Display P3 JPEG, 알파 PNG). 이 범주는 포맷 지원 범위를 정하지 않는다.

#### A. P1/P2 수락 준비 표

분류: VERIFIED_WITHIN_SCOPE(시험한 범위 안에서 확인) / INCOMPLETE_EVIDENCE / NOT_EXERCISED / NOT_VERIFIED / BLOCKED. 과거 판정은 그대로 둔다. 기준은 §0.2(D-051 확정 범위)와 §15 P1·P2 행(설계 기준)이며, 어느 조건도 면제하지 않는다.

| # | 요구사항 | 근거 | 분류 | P1 기술 수락과의 관계 |
| --- | --- | --- | --- | --- |
| A1 | Engine 적격성·거부·어댑터·명령 복사, 렌더 = Normalizer = DEBUG S1 | task 162(42/42), 164(52/52), 169(62/62) guarded Engine. 통제된 SD709 fixture, 가짜 요청 | VERIFIED_WITHIN_SCOPE | 충족(범위 안) |
| A2 | 플래그 꺼짐이면 선택 작업 없이 기존 계획 | 단위 시험 `testDisabledFlagSelectsLegacyWithoutAdaptationWork`, task 171 세션 A `legacyFlagDisabled` 14건 [관측] | VERIFIED_WITHIN_SCOPE | 충족(범위 안) |
| A3 | 플래그 꺼짐 상태에서 기존 시험 통과(§15 P1 기준) | P1 코드가 들어간 뒤 Engine 전체 suite와 앱 자체 검사 회귀를 실행하지 않음. 실행한 것은 SharedFramePreview 시험과 선택한 Export 회귀 15/15뿐 | NOT_VERIFIED | **차단** |
| A4 | 실제 설치 경로와 fallback | task 171 직접 기록: P1 38건, SD601 `unsupportedPrimaries`, 혼합 `multipleLayers`·계획 전체 fallback, 적응 실패 0 [관측] | VERIFIED_WITHIN_SCOPE | 충족(범위 안) |
| A5 | 실행 중 편집·재생 | task 166·171 소유자 조작(재생, seek, 분할·트림, Undo/Redo, 자연 종료, 프로젝트 교체, 정상 종료) [관측: 소유자] | VERIFIED_WITHIN_SCOPE | 충족(두 세션, 이 Mac) |
| A6 | 요청 수명·취소(관측된 경로) | task 171: 11,673건 수락 = 반환, 취소 373회 모두 메인 아님, 진행 중 렌더 대기 21회 해소, 이상 0 [관측] | VERIFIED_WITHIN_SCOPE | 충족(범위 안) |
| A7 | 드문 취소 시나리오(취소 중 수락, 재진입, provablyEntered, 늦은 수락·완료, 오래된 선택 폐기) | 장부 결정적 시험만(보조 증거, task 172 방침) | NOT_EXERCISED | **P1 수락 검토에서 소유자 판단 필요**(요건 유지) |
| A8 | 활성 P1 종료 | task 172: 분리 시점 2,512건 반환, 미완료 0 [관측] | VERIFIED_WITHIN_SCOPE(분리 시점까지) | 충족(범위 안) |
| A9 | 분리 뒤 활동·합성기 해제, task 189 `outstanding=1` | 관측 불가 구간, 하네스로 장부 접근 불가 | INCOMPLETE_EVIDENCE | 수명 주기·메모리 감사로 이월(소유자 승인) |
| A10 | CIContext 해제(L-4 비용 포함) | 측정 없음 | INCOMPLETE_EVIDENCE(해제) / NOT_VERIFIED(L-4) | 메모리 감사로 이월. L-4가 §15 P2 기준이라 P1 수락 검토에서 이월을 확인해야 함 |
| A11 | L-3 취소 정지 | 취소 최대 2.97 ms, 메인 0회(task 171) [관측] | VERIFIED_WITHIN_SCOPE | 충족(범위 안) |
| A12 | SD709 독립 anchor parity | task 176·180·184·189·193 MATCH, 같은 해시 [관측] | VERIFIED_WITHIN_SCOPE(추가 출력 부착, SD709 한 장면) | 충족(범위 안) |
| A13 | mono09 직접 픽셀 parity와 출력 순서 | task 190·194: 8/8 MATCH, `OUTPUT_SEQUENCE_CONSISTENT` [관측] | VERIFIED_WITHIN_SCOPE(anchor 없는 출력 증거) | 충족(범위 안). 전체 판정 INCONCLUSIVE 보존 |
| A14 | mono09 Reader 시간 범위 | 조사 종료(소유자 승인) | INCOMPLETE_EVIDENCE | 공백으로 보존. P1 수락 검토에서 명시 한계로 표기 |
| A15 | Release 격리(DEBUG 하네스·증명·진단·P1 플래그 제외) | [소스] 모두 `#if DEBUG` 안. P1 코드가 들어간 뒤 Release 빌드 없음 | NOT_VERIFIED | **차단** |
| A16 | Release 제품 동작(기존 Preview 기본 경로, 기존 게이트, Spectrum Export 차단, 이미지 가져오기 꺼짐) | [소스] 확인만 | NOT_VERIFIED | **차단** |
| A17 | 화면 표시(AVPlayerLayer), overlay, Export parity | 범위 밖 | NOT_VERIFIED | P1 기술 수락 대상 아님(P4–P6, E4-d) |
| A18 | 원본 충실도 R-51/D-052 | 확립 안 됨 | NOT_VERIFIED | P1 기술 수락과 별개인 v1.0 관문 |
| A19 | E4-d 제품 수락, 공개 Spectrum Export | 제품 gate | BLOCKED | P1 기술 수락과 별개 |

**P1 기술 수락 차단 요소:** A3(플래그 꺼짐 회귀), A15·A16(Release 격리와 제품 동작). **P1 수락 검토에서 소유자가 명시적으로 판단해야 할 항목:** A7(NOT_EXERCISED 유지 상태로 수락할지), A10의 L-4 이월, A14 공백 표기. 이것들은 지금 면제하지 않는다. **이월(소유자 승인):** A9, A10 해제 확인. **제품 수준(P1과 분리):** A17–A19.

#### B. Release 설정과 DEBUG 격리 조사 [소스]

- **구성:** 프로젝트 Release는 `SWIFT_ACTIVE_COMPILATION_CONDITIONS`를 정하지 않는다(Debug만 `DEBUG $(inherited)`). Release는 `SWIFT_COMPILATION_MODE = wholemodule`, 최적화 기본값, `dwarf-with-dsym`. 앱 대상 Release: 번들 ID `dev.ontheframe.app`, ad-hoc 서명(`CODE_SIGN_IDENTITY = "-"`), 샌드박스 켬, hardened runtime 끔, entitlement 3개(샌드박스, 사용자 선택 파일 읽기·쓰기, app-scope 북마크). 진단 대상 2개(Spectrum·Subtitle Diagnostics)는 Debug 구성만 있다.
- **대상 소속:** `app/OnTheFrame/`는 파일 시스템 동기화 그룹이라 모든 Swift 파일이 세 대상에 들어간다. 그래서 격리는 대상 소속이 아니라 컴파일 조건으로 이루어진다. 앱 Swift 95개(40,271행) 중 73개(27,540행)가 파일 전체 `#if DEBUG`다(`P1PreviewReaderParity.swift`, `SharedPlaybackProofSelfTest.swift`, `FullPreviewParitySelfTest.swift` 포함). 나머지 22개(12,731행)는 부분 조건이다.
- **활성화 경로:** `application(_:open:)`의 자체 검사·parity 분기 전체가 `#if DEBUG` 안이다(`OnTheFrameApp.swift:224–514`). `productionPreviewP1Enabled`, P1 선택, `itemCreatedHookForTest`, 진단 분리 기록은 `ProjectStore.swift`의 `#if DEBUG` 안이며, `#else` 쪽은 언제나 `plan.videoComposition`을 설치한다. 그래서 Release에는 P1을 켤 경로가 없다(D-051: DEBUG 실행 인수로만).
- **Engine:** `SharedFramePreviewDiagnostics`와 모든 사용처가 `#if DEBUG` 안이다(스크립트로 확인: 밖에 있는 사용 0). P1 어댑터·합성기 자체는 O-3에 따라 Release에서 컴파일되는 Engine 코드지만, Release 앱에서 부르는 곳이 없다. `ExportService.exportSpectrumSlice`·`exportSpectrumTimeline`(DEBUG 내부 진입점)은 `#if DEBUG` 안이다.
- **제품 게이트:** 공개 Spectrum Export 사전 차단 `spectrumExportBlockReason`(`ProjectStore.swift:3270`)은 조건 없이 컴파일된다(엔진 거부는 마지막 방어선). 이미지 가져오기는 `#if DEBUG && OTF_IMAGE_IMPORT`와 `-OTFEnableImageImport`가 모두 필요하며 Release에서는 `false`다(`ProjectStore.swift:677–683`).
- **기존 제품 안전 시험:** `ProductionContentSafetyTests`(4개: 기존 어댑터·작성기 동일, 이미지 저장 사전 거부, planner 카탈로그 거부, 이미지 없는 격리 어댑터와 일반 Reader의 이전 형식 거부). Engine 시험이며 Release 앱 동작 증거는 아니다.
- **이력:** Release 빌드는 2026-10월에 있었다(경고 0, Release 실행 파일에 자체 검사 문자열 없음 확인). P1·parity·진단 코드가 들어간 뒤, 그리고 외부 APFS 정책·guard 절차가 생긴 뒤 Release 빌드는 없다. 2026-11 Spectrum 작업의 non-DEBUG 타입 검사는 Debug 설정으로 한 것이라 Release 빌드가 아니었다.
- **guard 절차의 Release 호환성:** `otf_build_gate`와 `otf_runtime_gate`(gates192.zsh 24·55행)는 앱 경로를 `Build/Products/Debug/…`로 고정한다. Release 산출물은 `Build/Products/Release/…`라 그대로는 gate가 실패한다. **경로만 바꾼 Release용 gate 사본에는 소유자 승인이 필요하다**(resource guard 값은 바꾸지 않음).
- **자원 위험 [가정]:** Release는 whole-module이라 앱 모듈(조건 적용 뒤 약 12.7천 행 + 부분 조건 파일)과 Engine(38개, 11,042행)을 각각 한 컴파일러 프로세스로 최적화한다. RSS는 측정된 적이 없다. Debug 단일 파일 빌드도 최대 약 1.24 GiB였으므로 1280 MiB guard에 걸릴 수 있다. 걸리면 그 자체가 결과이며 재시도하지 않는다.
- **DEBUG 검증은 Release 동작을 증명하지 않는다.**

#### C. 제안: guarded Release 검증 절차 [제안, 실행 안 함]

**R1 빌드(1회):**
- 위치: `DerivedData/SpExportE4d-ReleaseVerify-T196-01`, `Results/SpExportE4d-ReleaseVerify-T196-01`(외부 APFS, 볼륨 없으면 중지).
- 명령: task 192 빌드와 같은 형식에서 `-configuration Release`, `-destination platform=macOS,arch=arm64`, `-jobs 1`, `COMPILER_INDEX_STORE_ENABLE=NO`, `SWIFT_ENABLE_BATCH_MODE=NO`, `OTHER_SWIFT_FLAGS=$(inherited) -j1`, `CODE_SIGN_IDENTITY=-`. `SWIFT_ACTIVE_COMPILATION_CONDITIONS`·`SWIFT_COMPILATION_MODE`·최적화는 **덮어쓰지 않는다**(Release 그대로). DEBUG 조건을 넣지 않으므로 `OTF_IMAGE_IMPORT`도 없다.
- 번들 ID: 실행 시 소유자의 `dev.ontheframe.app` 샌드박스 컨테이너를 건드리지 않도록 `PRODUCT_BUNDLE_IDENTIFIER=dev.ontheframe.releaseverify`로 덮어쓰기를 제안한다. 코드에는 영향이 없지만 배포 번들 ID와 다르다는 점을 기록한다(**소유자 승인 항목**).
- guard: 컴파일러 RSS 1280 MiB, 트리 2.7 GiB, 투영 1536 MiB, 컴파일러 1개, 메모리 압력, 관리 저장공간 39.25 GiB, 사전 점검(컴파일러·색인 프로세스 없음) — 값 변경 없음. Release 경로용 gate 사본(경로만 변경, 승인 필요).
- 통과 조건: exit 0, `** BUILD SUCCEEDED **`, 오류 0, guard 중지 없음, 경고 목록 기록(Release는 기준선이 없으므로 새 기준선으로 기록하고 Debug 경고 집합과 비교), 후보·보호 소스 전후 불변.

**R2 정적 산출물 검사(읽기 전용):**
- 컴파일 조건: 빌드 로그의 swift-frontend 호출에 `-D DEBUG`·`-D OTF_IMAGE_IMPORT`가 없고 `-O`와 whole-module이 있다.
- 없어야 하는 것(실행 파일 전체, `strings -a`와 `nm`): `P1PreviewReaderParity`, `p1-reader-parity`, `-OTFP1ReaderParity`, `-OTFProductionPreviewP1`, `-OTFPreviewDiagnostics`, `-OTFSharedPlaybackProof`, `-OTFSharedFrameProof`, `-OTFFullPreviewParity`, `-OTFSelfTest`, `-OTFEnableImageImport`, `SharedFramePreviewDiagnostics`, `itemCreatedHookForTest`, `exportSpectrumTimeline`, `exportSpectrumSlice`, 그리고 앱 DEBUG 자체 검사 유형 이름 표본.
- 있어야 하는 것: Spectrum 사전 차단 문구, 일반 제품 문자열(가져오기·내보내기 안내).
- Engine P1 합성기 기호는 있어도 된다(O-3). 앱에서 참조하지 않는다는 것은 소스 근거이며, 정적 검사로는 dead stripping 여부만 기록한다.
- 번들: `OnTheFrame.debug.dylib` 없음, arm64, `LC_BUILD_VERSION` minos 15.0, `codesign --verify --strict` 통과, entitlement가 `Config/OnTheFrame.entitlements`와 같고 `get-task-allow` 없음, `Info.plist` 기록, dSYM 존재. (task 197 정정: 로컬 ad-hoc 빌드에서는 Xcode가 `get-task-allow`를 넣었다. 이 기대가 검증 빌드에 맞는지는 소유자 결정 대기다. §0.31)
- 실행 파일·번들 파일 해시와 manifest(자기 자신 제외).

**R3 Release 실행 검사(별도 승인, 소유자 조작):** Release에는 자체 검사 진입점이 없으므로 실행 검사는 소유자 수동 확인이다.
- 정적 검사로 충분한 것: DEBUG 하네스·증명·진단·P1 플래그 부재, 이미지 가져오기 컴파일 제외, 서명·entitlement.
- 실행이 필요한 것: 앱 시작과 창, 격리 fixture(SD709·SD601·09-monochrome 사본, 소리 파일 1개) 가져오기와 재생·seek·분할·트림·Undo/Redo, Spectrum 만들기(Debug·Release 공통 기능), Spectrum이 있는 프로젝트의 내보내기 사전 차단 문구, Spectrum 없는 짧은 내보내기(저장 패널은 소유자가 직접 조작, 출력은 격리 폴더), 저장·다시 열기, 이미지 가져오기 입구가 없음, DEBUG 인수(`-OTFProductionPreviewP1`, `-OTFEnableImageImport`)를 주어도 동작이 달라지지 않음(관찰), 정상 종료.
- 판정: 각 항목을 자동 정적 / 소유자 관찰로 나누어 기록한다. Release 성능·메모리는 측정 기록일 뿐 기준이 없다.

**중지 조건:** guard 중지, 빌드 실패, gate 실패, 정적 검사에서 금지 기호 발견(그 자체가 결과, 수정·재시도 없음), 보호 소스 변경, 저장공간 조기 중지.

#### D. P3 회귀 준비 [제안]

P3는 §15 정의대로 base 미디어·타임라인 회귀다(시험만, 모든 기존 기능 유지). P4(overlay 공유 프레임)·P5(Export 어댑터)는 포함하지 않는다. **선행:** P1 기술 수락과 P2 수락. 플래그 꺼짐 회귀(A3)는 P1 수락 차단 요소라 P3보다 먼저 필요하며, 같은 묶음을 플래그 켬으로 다시 돌리는 것이 P3의 핵심이다.

| 영역 | 자동(기존 시험, 실행 승인 필요) | 소유자 조작 | 열린 문제(해소 아님) |
| --- | --- | --- | --- |
| 가져오기·타임라인 편집 | Engine `TimelineTests`, `InputCompatibilityTests`, `CompositionEdgeCoverageTests`. 앱 `EditFixSelfTest`, `CopyPasteSelfTest`, `LaneSelfTest`, lane·layout 스크립트 | 분할·트림·이동·복사·붙여넣기·삭제 | Native Inspector 7 FAIL/4 SKIP |
| 재생·seek·Undo/Redo | 앱 `PreviewSelfTest`(편집 뒤 갱신), 구간 fixture 검사 | 재생·정지·재개·끝 프레임(D-018)·scrub·빠른 seek | 내부 Undo/Redo Seek 지연, F1, A-010, 간헐 자체 검사 실패 |
| 오디오·파형 | Engine `AudioMixExportTests`, `SourceTimeOriginTests` | 소리·파형 일치 | 실제 MP3 미검증 |
| 저장·다시 열기·원본 보호 | 앱 `ProjectSelfTest`, `FileGuardSelfTest`, Engine `ProductionContentSafetyTests` | 저장·다시 열기·재연결 | — |
| 자막·Spectrum | Engine `SubtitleExportTests`, `SubtitlePumpExportTests`, Spectrum 시험. 앱 `SpectrumPlaybackSelfTest`, `SpectrumPlaybackEndSelfTest`, `SpectrumPublicSelfTest` | 위치·시각·반응(overlay는 그대로여야 함) | 공개 Spectrum Export 차단 유지 |
| legacy·부적격 fallback | `SharedFramePreviewTests` 적격성 묶음, 경로 로그(DEBUG) | SD601·혼합 타임라인 | D6 최종 OPEN |
| 이미지(승인 범위 안) | 앱 `ImageRelinkSelfTest`, `ImageSpectrumSelfTest`, `OpenImport` 검사(DEBUG+OTF_IMAGE_IMPORT) | 이미지 배치·재생(게이트 켠 Debug) | Release 이미지 지원 없음 |

자원: Engine 전체 suite와 앱 자체 검사 묶음은 각각 guarded 실행 1회씩 승인이 필요하다. 시험 수·소요 시간은 이번에 세지 않았다. 각 묶음은 플래그 꺼짐/켬 두 번을 기본으로 한다.

#### E. 원본 충실도 검증 로드맵 (R-51/D-052, 승인된 초기 범주) [범주 승인 + 증거 요건 제안]

**공통 증거 요건(범주마다, 따로 판정):**
1. 독립 원본 디코딩·해석: 앱 경로와 별개인 기준값(알려진 값으로 만든 fixture 또는 독립 디코더)과 선언된 해석(원색·전달·행렬·범위, 이미지 ICC).
2. Preview 충실도: 설치된 Preview 출력 버퍼 대 (1)에서 선언된 변환으로 만든 기준. Preview/Reader 일치는 대체 증거가 아니다.
3. 인코딩 전 렌더: 쓰기 직전 합성 출력 대 같은 기준.
4. 최종 디코딩 Export: 내보낸 MP4를 독립 디코딩한 값 대 같은 기준. 손실 인코딩 차이는 (3)과 (4)의 차로 따로 기록한다.
5. 시각·기하·알파: 출력 프레임별 원본 표본, 위치·크기·경계, 해당하면 알파 합성.
6. 회귀 보호: 위 결과를 해시·기록으로 고정해 다음 변경 때 다시 비교.

**의도한 변환과 의도하지 않은 열화의 구분:** 비교 전에 범주마다 예상 변환을 선언한다. 의도한 편집(사용자 transform·불투명도·trim), 필요한 색 변환(이미지 → sRGB Preview, 출력 BT.709 표기 — D-045 조건부), 출력 설정(FHD 30 fps SDR H.264, 크기 맞춤, 29.97 → 30 fps 표본 선택), 피할 수 없는 손실 인코딩(H.264). 선언되지 않은 차이는 의도하지 않은 열화 후보다. **수치 허용 오차는 정하지 않았다**(소유자 승인 필요).

| 범주 | 재사용 가능한 것 | 없는 독립 기준 | 새로 필요한 fixture | 연결되는 열린 문제 |
| --- | --- | --- | --- | --- |
| SD709 | `IndColor-20261127-01/full/SD709.mp4`(`5f82fe02…`)와 독립 기준 `ref-SD709.yuv`(알려진 값 생성), Engine anchor, task 176–193 parity | Preview 이후 단계의 독립 기준 연결(Preview는 anchor로 연결됨), 최종 Export 대비 | 장면 다양화(필요 시) | C7·Cp13·x59(S2B, 인코딩 전·최종), F1(시각) |
| SD601 | `IndColor/full/SD601.mp4`, `ref-SD601.yuv`, task 171 경로 기록(P1 부적격) | legacy Preview 경로의 독립 비교, 최종 Export | — | D6, C7·Cp13·x59(혼합 원본), D-045 출력 표기 |
| 표기 없는 SD | 없음(현재 확인한 보존 fixture 중 없음) | 전부 | 알려진 값 fixture(색 표기 없음) | D6(해석 정책), D-047 |
| 표기 없는 HD | 없음 | 전부 | 알려진 값 HD fixture(색 표기 없음, 1080p 이하) | D6, D-047 |
| 09-monochrome(실제) | T171 격리 사본(`794f2c1d…`), task 190·194 parity, 표본 대응 | anchor 없음(독립 기준 자체가 없음) — 실제 영상이라 알려진 값이 없음 | 독립 디코딩 기준을 어떻게 세울지 설계 필요 | Reader 시간 범위 공백, A-010·F1(시각), S6 화소 충실도 |
| sRGB JPEG | 이미지 가져오기 구현(DEBUG 게이트), IMG-1A 기록(실험, REVISE) | 전부 | 알려진 값 sRGB JPEG | IMG-1A(최종 Export 품질) |
| Display P3 JPEG | P3 → sRGB Preview 명시 변환 구현 | 전부 | 알려진 값 P3 JPEG | 변환 선언(P3 → sRGB → 출력 BT.709)의 기준 |
| 알파 PNG | 알파 보존 구현 기록, IMG-1A 알파 실험 | 전부 | 알려진 값 알파 PNG(가장자리 포함) | IMG-1A(경계 1 px) |

**범주에 매이지 않는 열린 문제의 위치:** A-003(E2 4K 원본 프레임 불일치)는 4K가 초기 범주 밖이라 이 표의 시각 단계 밖에 둔다(4K 범주를 연다면 그때 시각 단계). F1·A-010은 모든 영상 범주의 시각 단계, C7은 인코딩 전·최종 기하, Cp13·x59는 인코딩 전·최종 색·경계, D6는 표기 없는 범주의 디코딩·해석 단계, IMG-1A는 이미지 범주의 최종 Export 단계.

이 초기 표는 포맷 지원 범위를 확립하지 않는다. 지원 포맷·색 공간 보장은 새로 정하지 않았다.

#### F. 진행 제안 [제안]

순서: **Release 검증(R1·R2, 그 뒤 R3)** → 플래그 꺼짐 회귀(A3) → **P1 기술 수락 검토**(A7·L-4·A14 소유자 판단 포함) → P3 회귀(플래그 꺼짐/켬) → P3 진행 검토. 원본 충실도(R-51) 검증은 P1 기술 수락과 독립적으로 진행할 수 있으나 v1.0 전 필수이고, P4–P6 Export 경로와 겹치는 단계(인코딩 전·최종)는 그 단계와 함께 계획한다. P1 기술 수락 ≠ E4-d 제품 수락 ≠ v1.0 충실도 관문.

**가장 작은 다음 작업(제안): task 196 — Release 빌드 1회와 정적 산출물 검사(R1·R2).**
- 선행: 이 설계 승인, Release 경로 gate 사본 승인(경로만), 번들 ID 덮어쓰기 여부 결정, 사전 점검 통과, 관리 저장공간 여유(현재 약 16.5 GB / 39.25 GiB).
- 자원: 빌드 1회, guard 값 변경 없음, 저장공간 예상 [가정] Debug 빌드와 비슷한 0.4 GiB 안팎(측정 전).
- 수락 기준: §C R1 통과 조건과 R2 검사 전부.
- 중지 조건: §C. 실행(R3)은 포함하지 않는다(별도 승인).

### 0.30 guarded Release 빌드 R1 (task 196, 2026-12-01) [guard 중지]

> **이후(task 197):** 소유자가 1번(이 빌드에 한한 임시 한도)을 승인했다. R1 통과, R2는 entitlement 검사에서 멈췄다. §0.31.

**소유자 승인:** §0.29 설계 수락, R1 1회와 성공 시 R2, 경로만 바꾼 Release gate 사본, 임시 번들 ID `dev.ontheframe.releaseverify`. R3는 별도 승인.

**R1 판정: guard 중지(실패). R2: NOT_EXECUTED.** 빌드 시도 1회, 재시도 없음. 앱은 실행하지 않았다.
- 준비: `build196.zsh`는 task 192 사본에서 `-configuration Release`, DEBUG·`OTF_IMAGE_IMPORT` 조건 덮어쓰기 제거, 임시 번들 ID만 바꿨다. 최적화·whole-module·서명·entitlement는 덮어쓰지 않았다. `gates196.zsh`는 앱 경로 두 곳(24·55행)만 Debug → Release로 바꿨다. sampler와 guard 값은 그대로다. 사전 점검 통과(후보 6/6, 보호 소스 불일치 0, 컴파일러·색인 프로세스 없음, 메모리 압력 정상).
- **관측된 컴파일 설정(빌드 로그):** Engine과 앱 모듈 모두 `-O`, `-whole-module-optimization`, `-j1`, `-target arm64-apple-macos15.0`, `-DDEBUG`·`-DOTF_IMAGE_IMPORT` 없음(task 192 Debug 앱 호출에는 둘 다 있었다). Release 컴파일 조건은 의도대로 적용됐다.
- **경과:** Engine whole-module 컴파일은 끝나고 링크됐다(sampler 최대 1,291,568 KiB = 1261.3 MiB, 한도 아래). 이어 앱 모듈 whole-module 컴파일이 약 14초 만에 1,320,448 KiB = 1289.5 MiB로 1280 MiB를 넘었고 계속 오르는 중에 sampler가 이 빌드의 xcodebuild를 중지했다(`stop-record.txt`). xcodebuild 종료 코드 75, 43초, getrusage 최대 1,360,855,040 B(1297.8 MiB), 프로세스 트리 최대 1.90 GiB, 동시 컴파일러 1개.
- 오류 0. 중지 전 경고 5곳(Engine 1, 앱 4)은 모두 task 192 Debug 로그에 있는 것이다. Release 경고 전체 목록은 얻지 못했다.
- 앱 실행 파일은 만들어지지 않았다(`OnTheFrame.app/Contents/MacOS` 비어 있음). post-build gate, 바이너리 해시, R2 정적 검사는 실행하지 않았다.
- 보호 소스·후보·프로젝트 설정·동결 V3.2·이전 바이너리 변경 없음. 관리 저장공간 +237,200 KiB. 증거 `Results/SpExportE4d-P1ReleaseBuild-T196-01/`(manifest `89b3d7cf…`).

**해석:** §0.29의 위험 가정이 실제로 나타났다. 현재 guard(컴파일러 RSS 조기 중지 1280 MiB, 투영 1536 MiB)로는 Release 구성 그대로의 앱 whole-module 컴파일을 끝낼 수 없다. 최종 최대값은 알 수 없다(중지 때도 오르는 중). Release 격리·제품 동작(A15·A16)은 여전히 NOT_VERIFIED이고 P1 기술 수락 차단 요소로 남는다.

**다음에 필요한 소유자 결정(제안, 해당 결정 없이는 진행 불가):**
1. **Release 전용 compiler RSS 한도(권고):** 다른 guard는 그대로 두고, 이 Release 빌드 1회에 한해 컴파일러 RSS 조기 중지와 투영 한도를 올린다. 상한은 기존 hard 중지 2 GiB(app/README) 안에서 소유자가 정한다. Release 구성을 그대로 검증할 수 있다. 새 값에서도 넘으면 다시 멈춘다.
2. **single-file 컴파일 덮어쓰기:** `SWIFT_COMPILATION_MODE=singlefile`로 기존 guard 안에서 빌드한다. 컴파일 조건(DEBUG 격리)은 검증할 수 있지만 배포 구성(whole-module 최적화)과 다른 산출물이다.
3. **소스 분할 등 모듈 메모리 감소:** 제품 소스 변경이라 이 단계 범위 밖이다.

### 0.31 Release 빌드 임시 RSS 한도 R1·R2 (task 197, 2026-12-01) [R1 통과 · R2 entitlement 실패]

> **이후(task 198):** 소유자가 1번(로컬 검증 산출물의 `get-task-allow` 예외)을 승인했다. 이 R2 FAIL 기록은 그대로이며, 남은 R2 검사는 같은 산출물로 완료됐다(R2_PASS_LOCAL_VERIFICATION_ONLY). §0.32.

**소유자 승인:** task 196 guard 중지 수락. 이 빌드 1회에만 컴파일러 RSS 조기 중지 1792 MiB, 투영 1920 MiB, hard 2048 MiB. 다른 guard·정책은 그대로. 영구 정책이 아니다.

**임시 한도 적용 [확인]:** `sample197.zsh`에서 `LIMIT_SINGLE` 1,310,720 → 1,835,008 KiB, `LIMIT_PROJ` 1,572,864 → 1,966,080 KiB와 메시지만 바꿨다. 컴파일러 hard 한도는 원래부터 sampler의 별도 검사가 아니다(app/README의 정책 값). 1792 MiB 조기 중지가 먼저 판정되므로 검사를 더하지 않고도 의미가 유지된다. 트리 2.7 GiB, 컴파일러 1개, 메모리 압력, 저장공간 39.25 GiB, 0.5초 표본, 중지 순서는 그대로다. 사본 diff는 증거 폴더에 있다. 실행 뒤 정본 정책·스크립트(README, `storage-budget.sh`, `derived-data.sh`, `build.sh`, task 192·196 사본) 12개 해시 불변.

**R1: 통과.** 빌드 1회, exit 0, **BUILD SUCCEEDED**, 오류 0, 44초, guard 중지 없음, build gate OK. 경고 6곳은 모두 task 192 Debug 로그에도 있다(새 경고 0). 컴파일 설정: 두 모듈 모두 `-O`, `-whole-module-optimization`, `-j1`, `arm64-apple-macos15.0`, `-DDEBUG`·`-DOTF_IMAGE_IMPORT` 없음.

| 측정 | 값 | 임시 한도까지 | 정본 한도 대비 |
| --- | --- | --- | --- |
| 컴파일러 RSS 표본(Engine) | 1240.6 MiB | 551.4 MiB(1792) | 1280보다 39.4 MiB 아래 |
| 컴파일러 RSS 표본(앱) | 1391.6 MiB | 400.4 MiB(1792), 656.4 MiB(2048) | 1280을 111.6 MiB 초과 |
| getrusage 최대 | 1397.6 MiB | 394.4 MiB(1792) | 1280을 117.6 MiB 초과 |
| 0.2초 투영 최대 | 1416.9 MiB | 503.1 MiB(1920) | 1536보다 119.1 MiB 아래 |
| 프로세스 트리 최대 | 2055.2 MiB | 709.6 MiB(2.7 GiB, 변경 없음) | — |
| 메모리 압력 | 정상 유지 | — | — |
| 저장공간 | +274,876 KiB | 관리 16.97 GB / 39.25 GiB | — |

**R2: entitlement 검사에서 실패 → 중지.** 앱은 실행하지 않았다.
- 통과한 검사: 앱 경로 `DerivedData/SpExportE4d-P1ReleaseBuild-T197-01/Build/Products/Release/OnTheFrame.app`, 실행 파일 SHA-256 `fe9ceb54d8cf5f89eca96dcd68a601ac56feedbeb7f0d8af2b874f24b6cd3621`, arm64 단일, minos 15.0, 번들 ID와 서명 Identifier `dev.ontheframe.releaseverify`, debug dylib 없음, `codesign --verify --strict` 통과(ad-hoc), dSYM UUID `9B310915-D0B8-3964-9338-26B40C2897EE` 일치, 프로젝트 entitlement 3개 포함.
- **실패:** 서명된 entitlement에 `com.apple.security.get-task-allow = true`가 있다. §0.29 체크리스트의 "get-task-allow 없음"에 어긋난다.
- **원인 [관측]:** 프로젝트 entitlement 파일에는 이 키가 없다. 빌드 로그의 `ProcessProductPackaging` 단계에서 Xcode가 `OnTheFrame.app.xcent`에 이 키를 넣었고, 그 파일로 서명했다. task 192 Debug 앱에도 같은 키가 있다.
- **해석 [추론, 미검증]:** 로컬 ad-hoc 서명 빌드에서 Xcode가 기본으로 넣는 기반 entitlement로 보인다. 배포용 서명·내보내기에서 빠지는지는 확인하지 않았다. §0.29의 기대("없음")는 로컬 검증 빌드에 대해 정확하지 않았을 수 있다. 이 해석으로 실패를 통과로 바꾸지 않는다.
- **실행하지 않은 R2 검사(NOT_EXECUTED):** DEBUG 격리 문자열·기호 목록 전체(하네스, 증명, 진단, P1 활성화, 테스트 hook, DEBUG Spectrum Export, 이미지 가져오기 활성화), 제품 정책 문자열(Spectrum 사전 차단 문구 등). 중지 조건에 따라 멈췄다.
- 증거 `Results/SpExportE4d-P1ReleaseBuild-T197-01/`(manifest `fd53546f…`).

**의미:** Release 구성 그대로의 컴파일이 가능하고 필요한 컴파일러 메모리가 약 1.4 GiB라는 것은 측정됐다. Release 격리(A15)와 제품 동작(A16)은 여전히 NOT_VERIFIED다(정적 격리 검사 미실행, 실행 검사 없음).

**다음에 필요한 소유자 결정(제안):**
1. **(권고)** 로컬 ad-hoc 검증 빌드의 `get-task-allow`를 "배포 서명이 아닌 검증 산출물의 예상 항목"으로 인정할지 결정한다. 인정하면 **새 빌드 없이** 이 산출물로 남은 R2 검사(DEBUG 격리·제품 정책 문자열)를 실행한다. 배포 entitlement 확인은 앞으로의 배포 포장 단계 검사로 따로 둔다.
2. `CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO` 같은 빌드 설정 덮어쓰기로 다시 빌드해 키가 없는 산출물을 검증한다(빌드 1회 추가, 임시 RSS 한도 다시 필요).
3. 배포용 archive·export 경로로 확인한다(서명 정책 결정이 필요해 지금 범위 밖).

### 0.32 Release 정적 격리 검증 완료 (task 198, 2026-12-01) [R2_PASS_LOCAL_VERIFICATION_ONLY]

**소유자 결정(task 198 승인):** task 197 R1 성공을 수락하고 task 197 R2 FAIL 기록은 그대로 둔다. `get-task-allow = true`는 **이 격리된 로컬 검증 산출물에만** 허용한다(`LOCAL_VERIFICATION_ONLY`). 앞으로의 배포 산출물에서는 `get-task-allow`가 없거나 꺼져 있어야 하며, 독립된 배포 서명과 해당하는 공증 검증이 필요하다. 이 산출물은 배포 승인 대상이 아니다.

**판정: R2_PASS_LOCAL_VERIFICATION_ONLY** (수정된 로컬 전용 계약 기준). 빌드·컴파일·앱 실행·재서명·산출물 변경 없음.

**산출물 동일성 [정적]:** task 197 앱(`…/SpExportE4d-P1ReleaseBuild-T197-01/Build/Products/Release/OnTheFrame.app`), 실행 파일 `fe9ceb54d8cf5f89eca96dcd68a601ac56feedbeb7f0d8af2b874f24b6cd3621`. 검사 전후로 번들 파일·CodeResources·Info.plist·dSYM 해시 불변, task 197 manifest 불일치 0. arm64 단일, minos 15.0, 번들 ID·서명 Identifier `dev.ontheframe.releaseverify`, ad-hoc, `codesign --verify --strict --deep` 통과, CDHash `68bc87a4…`, dSYM UUID `9B310915-…` 일치, debug dylib·Frameworks 없음.

**Entitlement:** 샌드박스, 사용자 선택 파일 읽기·쓰기, app-scope 북마크(프로젝트 파일과 같음) + `get-task-allow = true`(유일한 승인 예외). 수정하지 않았다.

**DEBUG 격리 [정적 증거]:**

| 기능 | 실행 파일 문자열 | 실행 파일 기호 | dSYM | 참조 분석 | 결과 |
| --- | --- | --- | --- | --- | --- |
| parity 하네스(`-OTFP1ReaderParity`, `-OTFP1ReaderParityProfile`, `p1-reader-parity`) | 0 | 0 | 0 | 코드 없음 | 제외 |
| 동결 DEBUG 증명(공유 재생·프레임 증명, 전체 Preview parity, L1, 시범 합성기) | 0 | 0 | 0 | 코드 없음 | 제외 |
| DEBUG 진단(`-OTFPreviewDiagnostics`, 진단 enum, 분리 기록) | 0 | 0 | 0 | 코드 없음 | 제외 |
| 실험 P1 활성화(`-OTFProductionPreviewP1`, 플래그, 경로 기록) | 0 | 0 | 0 | `SharedFramePreview.select/adapt` 참조 함수 0 | 활성화 제외. Engine P1 코드는 있으나 참조 없음(O-3) |
| 테스트 hook·자체 검사 진입점(`-OTF…` 전체, `*ForTest`) | `-OTF` 문자열 0개(Debug dylib는 115개) | 0 | 0 | 코드 없음 | 제외 |
| DEBUG Spectrum Export 진입점 | 0 | 0 | 0 | 코드 없음 | 제외 |
| DEBUG 이미지 가져오기 활성화(`-OTFEnableImageImport`) | 0 | 0(게터가 상수 false로 접힘) | 0 | — | 제외 |

- **양성 대조:** 같은 명령을 task 192 Debug dylib에 적용하면 시험한 항목이 모두 검출된다. 참조 분석은 비동기 호출(ProjectStore → `CompositionPlanner.plan`, async function pointer 경유)과 동기 호출(ProjectStore → `Timeline.splitting`)을 모두 잡았다.
- **설명된 발견:** "OTF" 바이트는 제품 UI 타입(`OTFTheme`, `OTFSpinner`, `OTFProgressBar`, `OTFCardButtonStyle`)과 non-DEBUG Engine 표지(`OTFInternalImagePreview` 오류 도메인, `OTF-preview-clock-` 임시 폴더)다. Engine P1 합성기·장부 코드 62개와 ObjC 클래스 메타데이터는 남아 있지만(O-3, Release 컴파일 가능한 Engine 코드) 외부 코드 참조가 없다. 처음 전체 기호 분석에서 보인 참조는 같은 값의 상수(field offset)가 한 주소로 합쳐진 것이지 호출이 아니다. 동적 클래스 조회 함수(NSClassFromString 등) import는 없다. 사전 존재하는 `ExperimentalCompositor`(P1 목록 밖)의 참조 1건은 동일 코드 병합에 따른 주소 별칭으로 보이며 확인하지 않았다(정보용).

**제품 정책 [정적 증거, 실행 미검증]:** Spectrum 사전 차단 문구와 다른 내보내기 차단 문구가 실행 파일에 있다. 기존 Preview 경로는 소스(`#else`에서 `plan.videoComposition` 설치)와, P1 선택 함수가 참조되지 않는다는 산출물 근거로 뒷받침된다. 이미지 가져오기는 활성화 문자열이 없고 게터가 false로 접혔다. DEBUG 실행 인수 문자열이 없으므로 인수 비교가 일치할 수 없다.

**한계:** 정적 검사만이다. 문자열·기호 부재와 직접·페이지 상대 참조 부재가 모든 간접 호출(keypath, witness table, ObjC runtime)을 배제하지는 않는다(예: `exportBlockReason` 게터는 직접 호출자 0으로 나온다). 실제 실행 시 경로·대화상자·메뉴는 R3 전까지 미검증이다. 배포 준비 상태는 미검증이다.

**자원 정책 감사 항목(task 197 발견, 이월):** 문서상 컴파일러 hard 한도(정본 2 GiB, task 197 임시 2048 MiB)를 따로 강제하는 sampler 검사가 없다. 0.5초 표본의 조기 중지만으로는 hard 한도 강제가 보장되지 않는다(표본 사이 급증). 해결 기준(제안): (1) hard 한도를 실제로 강제하는 방법(독립 검사, 더 짧은 표본, 또는 OS 수준 한도) 또는 문서상 "정책 목표"로 낮춰 쓰는 정정 중 소유자 결정, (2) 선택한 방법의 합성 시험(한도를 넘는 가짜 프로세스로 중지 확인), (3) README와 사본 스크립트의 문구 일치. task 197 임시 한도는 만료됐고 guard는 바꾸지 않았다.

**증거:** `Results/SpExportE4d-P1ReleaseStatic-T198-01/`(manifest `d5bd3c1e…`).

**제안: 가장 작은 R3(소유자 조작, 별도 승인).** 이 산출물을 그대로 1회 실행한다(새 빌드 없음, 임시 번들 ID라 기존 `dev.ontheframe.app` 컨테이너와 분리).
- 준비: 격리 fixture 사본(SD709, SD601, 09-monochrome, 소리 파일 1개)과 출력 폴더. 로그 수집은 Release에 DEBUG 진단이 없으므로 앱 동작 관찰과 프로세스 상태만.
- 소유자 확인: 시작·창, 가져오기와 재생·일시정지·seek·분할·트림·Undo/Redo, Spectrum 만들기, Spectrum이 있는 프로젝트의 내보내기 사전 차단 문구, Spectrum을 지운 뒤 짧은 내보내기(저장 패널은 소유자가 직접), 저장·다시 열기, 이미지 가져오기 입구 없음, `-OTFProductionPreviewP1 -OTFEnableImageImport`를 붙여 실행해도 동작 차이 없음, 정상 종료.
- 판정: 항목별 소유자 관찰로 기록하고 정적 증거와 구분한다. 성능·메모리는 기록만 한다.
- 실행 뒤 산출물 해시와 서명 불변을 다시 확인한다.

### 0.33 R3 Release 실행 확인 (task 199, 2026-12-01) [INCOMPLETE_EVIDENCE]

> **이후(task 200):** R3-07·R3-08과 진짜 1초 내보내기를 보완 실행으로 확인했다. task 199+200으로 R3 충족. §0.34.

**판정: INCOMPLETE_EVIDENCE.** 실행한 확인 항목에서는 결함이 관측되지 않았지만, 필수 항목 R3-07(저장·다시 열기)과 R3-08(이미지·DEBUG 제한)은 NOT_EXERCISED다. 실행 1회(소유자 조작), 다시 실행하지 않았다.

- **산출물:** task 197 Release 앱(`fe9ceb54…`, 임시 번들 ID, `LOCAL_VERIFICATION_ONLY` 예외). 실행 전후 번들 해시 동일, strict 서명 통과. 일반 `dev.ontheframe.app` 컨테이너는 쓰지 않았다.
- **실행 인수:** `-OTFProductionPreviewP1 -OTFPreviewDiagnostics -OTFEnableImageImport`(자체 검사·레이아웃 인수 없음). 감시 guard 중지 없음, 트리 최대 371,984 KiB, 1314초, 충돌 보고서 없음.
- **fixture:** 격리 사본 5개(SD709, SD601, 09-monochrome, `otf-tone-5s.wav`(G5 fixture pack), 기존 relink 묶음 4×2 JPEG) 전후 해시 동일. AGENT-WORKFLOW의 소유자 지정 오디오·이미지 파일은 문서 경로에 없어 쓰지 않았다(소유자 수락용 대체로 보지 않음).
- **로그:** 64줄, error·fault 0. 범주는 alerts·trace·store·export·save뿐이고 `p1` 기록은 0이다. Release에는 DEBUG 진단이 없으므로 이것을 P1/legacy 경로 관측으로 해석하지 않는다.

| 항목 | 결과 | 근거 |
| --- | --- | --- |
| R3-01 시작 | OBSERVED_NO_FAULT | 소유자: 창·초기 상태 정상, DEBUG 화면 없음 |
| R3-02 가져오기·재생 | OBSERVED_NO_FAULT | 소유자: 4개 모두 그림·소리·파형·반응성 정상. store 로그 가져오기 4건 |
| R3-03 편집 | OBSERVED_NO_FAULT | 소유자: seek(재생·정지), 분할, 트림, Undo/Redo, 편집 뒤 재생 정상 |
| R3-04 Spectrum 만들기 | OBSERVED_NO_FAULT | 소유자: 만들기·반응·재생 정상 |
| R3-05 Spectrum 내보내기 차단 | OBSERVED_NO_FAULT | 소유자: 저장 패널 전에 차단 안내. 출력·프로젝트 파일 생성 0(직접 확인) |
| R3-06 일반 내보내기 | OBSERVED_NO_FAULT(한계 있음) | 아래 |
| R3-07 저장·다시 열기 | NOT_EXERCISED | 종료 전 격리 폴더 저장만 함(형식 8, durationFrames 9887, SD709 클립 1개). 다시 열기 안 함 |
| R3-08 이미지·DEBUG 제한 | NOT_EXERCISED | 실행 확인 없음. task 198 정적 증거만 |
| R3-09 종료 | OBSERVED_NO_FAULT | Command-Q, 프로세스 종료, 충돌 없음 |

**R3-06 상세:** 내보내기 완료(`exports/r3-export-sd709.mp4`). 읽기 가능, 1920×1080 avc1, nclx 1/1/1 video range, 9,887프레임(1/30) = 329.567초, 소리 트랙 없음. 프레임 0–29가 SD709이고 30–9886은 정지 내용(81–461 B)이다. 소유자는 SD709를 맨 앞에 둔 뒤 다른 클립을 추가했다가 일반 삭제로 지웠고, 타임라인 길이는 약 5:29로 남아 있었다(소유자 관찰). 이는 **D-020의 기존 동작**이다: 일반 삭제는 빈틈을 남기고 타임라인 길이를 유지하며, 리플 삭제(⇧Delete)만 길이를 줄인다(`Timeline.swift:366`, app/README 126–127, 소유자가 이전에 통과시킨 끝 검정 내보내기). 소유자의 나란히 보기에서 눈에 띄는 차이는 없었다. 끝 구간이 검정인지는 디코딩으로 확인하지 않았다. R-51 충실도 증거가 아니다.

**절차상 오류(기록):** R3-06에서 처음에 이 길이를 FAULT_OBSERVED로 분류하고 중지 조건을 적용했다. 그 분류는 D-020을 확인하기 전의 오판이었고 철회했다(증거의 `checkpoints.txt`에 두 기록 모두 보존). 이 중지 때문에 R3-07·R3-08이 실행되지 않았다. 앞으로 실행 중 판정 전에 기존 결정·소스 규칙을 먼저 확인한다.

**증거:** `Results/SpExportE4d-P1ReleaseRuntime-T199-01/`(manifest `3c42996b…`). 내보낸 파일과 저장한 프로젝트를 포함한다(프로젝트 파일에는 격리 경로가 들어 있으며 커밋하지 않는다).

**남은 것:** R3-07·R3-08 실행 확인(별도 승인 실행 1회 필요), 플래그 꺼짐 회귀, P1 수락 검토 판단 항목, 배포 준비, R-51.

### 0.34 R3 완료와 Engine 전체 회귀 (task 200–201, 2026-12-01) [R3 충족 · Engine FAIL]

**task 199 정정(보존):** task 199의 INCOMPLETE_EVIDENCE와, R3-06을 처음 결함으로 잘못 분류했다가 D-020 확인 뒤 철회한 기록은 그대로 둔다(§0.33).

**task 200 — R3 보완 실행(소유자 조작 1회): 통과.** 같은 task 197 Release 산출물(`fe9ceb54…`), 전후 번들 해시·strict 서명 동일. 실행 인수 `-OTFProductionPreviewP1 -OTFPreviewDiagnostics -OTFEnableImageImport`. guard 중지 없음, 트리 최대 221,856 KiB, 515초, 소유자 종료(저장 안 함), 충돌 없음. 로그 81줄, error·fault 0, `p1` 기록 0(경로 관측으로 해석하지 않음). 시작 전에 D-020을 다시 검토했다.

| 항목 | 결과 | 근거 |
| --- | --- | --- |
| R3-07 저장·다시 열기 | OBSERVED_NO_FAULT | SD601 + 09-monochrome, 09를 4조각으로 분할·트림(빈틈, 연결 소리 포함). 저장(형식 8, durationFrames 9754) → 닫기 → 같은 세션에서 다시 열기. 소유자: 배치·길이·편집·미디어 연결 동일, 재생 정상 |
| R3-08 이미지·DEBUG 제한 | OBSERVED_NO_FAULT | 소유자: 이미지 입구 없음, 가져오기 패널·Finder 끌어놓기 모두 JPEG가 들어가지 않음(10:30:15 알림 표시), 실험·진단 UI 없음. 정적 근거: task 198 |
| R3-06 진짜 1초 내보내기 | OBSERVED_NO_FAULT | 새 프로젝트에 SD709만 0에 배치, 내보내기 전 길이 약 1초(30프레임, 소유자). 출력 1.0000초, 30프레임(1/30), 1920×1080 avc1, nclx 1/1/1 video range, 소리 없음, 동기 표본 1·30, 17,273 B. 소유자 QuickTime 나란히 보기: 4:3 → 16:9 좌우 검은 띠(예상된 크기 맞춤) 외 차이 없음 |
| 종료 | OBSERVED_NO_FAULT | Command-Q, 프로세스 종료 |

- **내보내기 시간(관측된 것만):** 로그 `export temp dir created` 10:32:53.187 → 출력 파일 생성 10:32:53.189, 마지막 쓰기 10:32:53.366(0.179초). 완료 화면 경과 표시는 소유자가 "약 1초 안"으로 읽었다(정확한 값은 기록 안 함). 저장 패널을 닫은 시각과 준비·렌더·인코딩 구분은 Release 로그로 관측할 수 없다.
- **한계:** 출력 화소를 도구로 디코딩해 확인하지는 않았다(컨테이너 프레임 수·길이와 소유자 재생 확인). R-51 충실도 증거가 아니다.
- **절차상 이탈:** 저장 패널이 이전 폴더를 기억해 프로젝트와 내보낸 파일이 task 199 증거 폴더에 저장됐다(격리 작업 공간 안, 그대로 둠, task 200 폴더에 동일 사본). Finder가 task 199 폴더의 `.DS_Store`를 다시 써서 task 199 manifest의 그 항목만 불일치가 됐다(증거 내용 아님; `.DS_Store`를 manifest에 넣은 것은 범위 오류였고 새 manifest는 제외한다).
- **R3 종합(task 199 + 200): 충족.** R3-01–09가 모두 OBSERVED_NO_FAULT다(로컬 검증 산출물 범위, 정적 R2와 함께). 배포 준비는 아니다.
- 증거 `Results/SpExportE4d-P1ReleaseRuntime-T200-01/`(manifest `ab7258a7…`).

**task 201 — Engine 전체 회귀(1회): FAIL / INCOMPLETE.**
- 명령: task 169 절차에서 시험 필터만 없앴다. 상속된 `OTF_*` 변수는 모두 지우고 `OTF_DERIVED_DATA`·`OTF_ENGINE_TEST_ROOT`·`OTF_IND_FIXTURES`만 설정했다. xctest 프로세스에는 P1·진단 실행 인수가 없다. 정본 guard, 중지 없음, 713초, 컴파일러 최대 712.2 MiB, 트리 0.81 GiB, 컴파일 성공, 경고 25곳(task 169와 동일, 새 경고 0).
- 기대 목록(실행 전 소스 스캔): 684개 시험, 103개 클래스, 139개 파일. 실행: 525개 시작 — 통과 391, 건너뜀 126(모두 opt-in 사유), 실패 7, 중단 1. 159개는 실행되지 않았다. 종료 코드 1.
- **중단:** `StillImageImportTests.testProbeToAtomicOperationalInsertion`이 환경 변수 `OTF_MODEL03_RUN`을 강제로 풀다가(force unwrap) 프로세스가 끝났다. 이번 실행은 이 변수를 지웠다(task 169도 지웠지만 필터 때문에 이 시험을 돌리지 않았다). 시험 환경 전제 조건이며 제품 단언 실패가 아니다. "opt-in 변수가 없으면 건너뛰거나 일찍 끝난다"는 사전 가정이 강제 풀기에는 틀렸다.
- **실패 7개(소스 검토):** `ClipAudioTests.testProjectRoundTripAndOlderFiles`(현재 형식 8을 기대, 실제 11 — 오래된 기대값), `OperationalStillImageTests.testRightEdgeResizeAcrossWholeSongDoesNotRipple`(형식 10 기대, 실제 11), `SpectrumModelTests.testSpectrumLaneRemovalHistoryAndFormat10Persistence`(`OTF_MODEL03_RUN` 없음), `CompositionEdgeCoverageTests` 3개(기본 합성기 확대 영상 끝 열·행 누락, 열린 결함), `ExperimentalCompositorEdgeModeTests.testUntaggedSDColorMatchesDefaultCompositor`(표기 없는 SD 색 차이 Y 14·Cb 8 > 2, 열린 항목).
- **P1 관련 시험:** SharedFramePreview 41, SourceColorNormalizer 6, ProductionContentSafety 4, ProductionContentPlanner 1, ExportEndToEnd 7, SpectrumExportEligibility 3 — 모두 통과(명시적 P1 API 시험은 P1을 내부에서 실행하며 제품 기본 동작이 아니다).
- **해석(추론, HEAD 단독 실행으로 확인하지 않음):** HEAD와 다른 Engine 소스는 새 `SharedFramePreview.swift` 하나이고 실패 시험은 그것을 참조하지 않는다. 실패와 중단은 P1 작업과 무관한 기존 상태로 보인다. 그래도 수락 기준(실패 0, 전부 실행)은 충족하지 못했다.
- 증거 `Results/SpExportE4d-P1EngineRegression-T201-01/`(manifest `af70d32b…`).

**앞으로의 개선 후보(제안·백로그, 구현·기본 동작 변경 없음):**
- *내보내기 범위 UX:* 프로젝트 전체(D-020 그대로), 실제 내용 범위, 사용자 지정 In/Out, 내보내기 전에 예상 출력 길이 표시, 끝에 긴 빈 구간이 있으면 알림 검토.
- *내보내기 성능:* 관측 가능한 곳에서 준비·렌더·인코딩·전체 시간을 따로 잰다. 실제 출력 길이와 통제된 fixture로 재현 가능한 기준선을 만든다. 속도를 위해 R-51/D-052 원본 충실도를 희생하지 않는다.

**다음(제안):** Engine 전체 회귀를 다시 판단하려면 소유자 결정이 필요하다 — (1) `OTF_MODEL03_RUN`을 격리 scratch 경로로 설정하는 것을 정식 시험 환경으로 둘지, (2) 오래된 형식 기대값 시험 2개와 알려진 열린 결함 시험 4개를 어떻게 다룰지(시험 수정은 소스 변경이라 별도 승인), (3) 그 뒤 전체 suite 1회 재실행.

### 0.35 Engine 회귀 계약과 실패 조사 (task 202, 2026-12-01) [조사·설계]

시험 실행·소스 수정·빌드·체크아웃·worktree는 없었다. 근거 구분: **[관측]** 보존 로그, **[소스]** 읽기 전용 소스, **[이력]** 과거 기록, **[가설]** 미검증.

**소유자 결정(task 202 승인):** task 200과 task 199+200의 R3 충족을 수락한다. task 201 FAIL/INCOMPLETE는 그대로 둔다.

**A. 전체 suite 실행 계약 [소스 + 이력]**
- 목록: 684개 시험, 103개 클래스, 139개 파일. task 201 상태별 시험 목록과 분류는 증거 폴더 `test-inventory.json`·`tiers.json`에 있다.
- **`OTF_MODEL03_RUN`:** 소비자 5곳(ProjectPersistenceTests, StillImageProjectModelTests, SpectrumSoftnessPersistenceTests는 없으면 임시 폴더로 대체; SpectrumModelTests는 `XCTUnwrap`으로 실패; StillImageImportTests는 강제 풀기로 프로세스 중단). 쓰기 가능한 상위 폴더일 뿐 기능 활성화 효과는 없다. 대부분 고유 하위 폴더를 만들지만 StillImageImportTests는 `public-import` 아래 고정 이름을 쓰므로 실행마다 비어 있는 새 폴더가 필요하다. 과거 넓은 실행(IMG-CP-10/12, IMG-EXPORT-01)은 이 변수를 항상 새 고유 폴더로 설정했고, IMG-EXPORT-01에는 같은 중단("runner omitted required OTF_MODEL03_RUN")이 이미 기록돼 있다. task 201 실행기는 이 기존 계약을 따르지 않았다.
- **분류(제안, DR-):** M 필수 회귀 506, C 조건부 기능(생성 fixture 필요: 이미지 내보내기·제품 이미지 Preview·끝 재생·carrier·clock·scope·캐시) 24, X 외부·수동 전제(소유자 미디어·실제 미디어) 5, D 선택 진단·시제품·벤치마크 149.
- **task 201 건너뜀 126개:** D 102, C 23, X 1. 모두 opt-in 사유가 로그에 있다. D·X는 회귀 수락을 막지 않는다. C는 기능 범위 수락에는 필요하지만 별도 fixture 생성과 승인이 필요하다. 기본 opt-in SKIP을 실행 PASS로 부르지 않는다(기존 원칙).
- **미실행 159개:** M 119(StillImageProbe 19, StillImageProjectCodec 20, StillImageProjectModel 7, StillImageImport 1, SubtitleEffects 12, SubtitleExport 7, SubtitleModel 9, SubtitlePreviewEdit 10, SubtitlePumpExport 7, Timeline 12, TransformExport 2, TransformModel 5, WaveformPeaks 8), D 36, X 4. 핵심 회귀가 중단 때문에 빠졌다.
- **제안 계약:** 모든 `OTF_*`를 지운 뒤 `OTF_DERIVED_DATA`·`OTF_ENGINE_TEST_ROOT`·`OTF_IND_FIXTURES`와 **필수 `OTF_MODEL03_RUN`(실행마다 새 빈 고유 폴더)**만 설정한다. C 변수는 별도 승인 때만, X·D 변수는 설정하지 않는다. 실행 전 점검 스크립트로 환경·폴더·fixture 해시·기대 목록·분류를 확인한다. 정본 guard 유지.

**B. 프로젝트 형식 기대값 [소스 + 이력]**
- `ClipAudioTests.testProjectRoundTripAndOlderFiles` 145행: 같은 줄의 `doc.version == 8`(계보만 있는 파일은 형식 8 — 지금도 맞음)은 통과했고 `ProjectFile.currentVersion == 8`이 실패했다(실제 11). 시험은 2026-10-25(형식 8 도입) 뒤 바뀌지 않았고 `currentVersion`은 2026-11-13에 10, 2026-11-18에 11이 됐다(모두 HEAD 조상). 목적: 계보 파일의 내용 기반 형식 8과 이전 형식 4·5 읽기·거부. **제안(최소):** 최신 형식 스냅숏을 `spectrumVersion == 8`과 `currentVersion >= spectrumVersion`으로 바꾸고 낡은 주석("읽을 수 있는 최신 형식은 8")을 고친다. 형식 4·5 호환·거부 검사는 그대로.
- `OperationalStillImageTests.testRightEdgeResizeAcrossWholeSongDoesNotRipple` 37행: 실제 Spectrum이 있는 이미지 프로젝트는 지금 규칙상 형식 11(`ProjectPersistence.swift:33`, 2026-11-18). 시험은 그 전날(2026-11-16) 작성돼 10을 기대한다. **제안(최소):** 기대값을 11로 바꾸고 내용 규칙을 주석으로 단다. 내용 동일성 검사는 그대로.
- 두 실패 모두 HEAD 상수만으로 결정되므로 P1과 무관하다(소스 근거).

**C. 환경 실패와 중단 [소스]**
- SpectrumModelTests 402행 `XCTUnwrap`(실패), StillImageImportTests 29행 강제 풀기(중단). 둘 다 시험 저장 위치일 뿐이다.
- **제안:** 계약에서 변수를 필수로 설정한다. 선택적 시험 전용 보강: 두 곳을 형제 시험과 같은 "없으면 고유 임시 폴더" 대체로 바꾼다(건너뜀이 아니라 그대로 실행). 강제 풀기 때문에 전체 suite가 중단되는 일을 막는다.

**D. 화소·색 실패 4개 — 미해결 유지 [관측 + 이력]**
- `CompositionEdgeCoverageTests` 3개(6×, 2.25×, 실효 3×): 기대 사각형의 오른쪽 열과 아래 행이 원본 값이 아니다(2999 / 2519 / 1499 화소). 제품 기본 합성기 경로(계획 → AVFoundation 기본 합성기, 내보내기와 같은 리더 설정). **2026-11-24 보존 실행 3개(P1 이전)에서 같은 화소 수로 실패**했고 1×·1.5×는 통과, 실험 `fullRectangle`은 통과(D-041 목표). 시험 계약은 유효하며 R-51의 "의도하지 않은 기하 변화"에 해당하는 열린 제품 결함이다.
- `ExperimentalCompositorEdgeModeTests.testUntaggedSDColorMatchesDefaultCompositor`: 기본 (83,110,206) 대 보정 (69,118,206), Y 14·Cb 8 > 2. 2026-11-24에는 기본 동일, 보정 (69,119,207)(실험 경로 1단계 변동, 원인 미확인). 이 시험은 "실험 = 기본"을 요구하지만 다음 날 D-041 (2)가 표기 없는 SD를 여러 레인 쪽 해석으로 바꾸는 것을 받아들였으므로 **계약이 D-041에 의해 대체됐을 가능성이 크다(소유자 결정 필요)**. 어느 해석이 원본에 충실한지는 독립 기준이 없어 알 수 없다(D6 열림, R-51 표기 없는 SD 범주).
- 허용 오차 변경·단언 삭제·예상 실패 표시·제외를 하지 않는다. 확인된 원인과 가설을 구분한다(가장자리 결함의 근본 원인은 기본 합성기 동작으로 관측됐으나 내부 원인은 미확인).

**E. HEAD 대 후보 비교 설계 [제안]**
- 기준 스냅숏: `git archive f5b4209 app/Engine experiments/e2-4k`를 외부 Results 폴더에 푼다(체크아웃·worktree 없음, 작업 트리 불변; 추적 파일 e2-4k 93개 확인). 후보는 현재 작업 트리.
- 같은 Xcode 27.2, task 201과 같은 플래그·guard·환경(각자 새 `OTF_MODEL03_RUN`), 같은 필터: 영향 시험 8개 + 같은 클래스의 통과 시험(대조).
- 목록 차이: HEAD에는 SharedFramePreviewTests(41)가 없고 ProductionContentSafetyTests는 task 161 이전 판이다(HEAD에서 형식 9 기대 실패 예상) — 대상 선택 밖.
- 판정: 같은 결과·같은 값 → 기존 결함/시험 계약 결함/기반 문제(분류대로), HEAD 통과·후보 실패 → 새 회귀, 값 차이 → 조사. 참조 부재만으로 독립성을 추론하지 않는다.
- 비용: 시험 실행 2회(각자 시험 대상 컴파일, 컴파일러 약 0.7 GiB).

**전체 suite 재실행 수락 기준(제안):** 정본 guard 안 컴파일·중지 없음·프로세스 중단 없음, M 전부 실행, 건너뜀은 C(미활성)·X·D만이고 사유 일치, HEAD 기준 대비 새 실패 0(네 화소·색 결함은 계속 보이게 실패), 새 경고 0. 열린 제품 결함 4개가 있는 상태에서 회귀 수락을 인정할지는 소유자 결정이다(여기서 면제하지 않음).

**증거 메타데이터 오염 기록:** task 199 manifest의 `./.DS_Store` 불일치는 Finder가 나중에 다시 쓴 것이다(증거 내용 아님). 원래 manifest는 고치지 않는다. 이후 manifest는 `.DS_Store`를 제외한다.

**유지:** task 199/200의 내보내기 범위 UX·성능 백로그(§0.34), D-020, E4-d NO-GO, 공개 Spectrum Export 차단, P1/P2 수락 보류, R-51 미충족. 증거: `Results/SpExportE4d-P1EngineContract-T202-01/`.

### 0.36 HEAD 비교·시험 계약 수정·Engine 전체 회귀 (task 203–205, 2026-12-01) [203 비교 완료 · 204 소스 검사 통과 · 205 FAIL/INCOMPLETE]

근거 구분: **[관측]** 이번 실행 로그, **[소스]** 읽기 전용 소스 검토, **[이력]** 과거 기록. 실행 횟수: 시험 실행 3회(203 표적 2회, 205 전체 1회), 재시도 없음, 앱 빌드·실행 없음.

**소유자 승인(2026-12-01):** task 202 분류(M 506·C 24·X 5·D 149)와 실행 계약을 승인했다 — 모든 `OTF_*`를 지운 뒤 `OTF_DERIVED_DATA`·`OTF_ENGINE_TEST_ROOT`·`OTF_IND_FIXTURES`와 **필수 `OTF_MODEL03_RUN`(실행마다 새 빈 격리 폴더)**만 설정한다. C·X·D 변수는 설정하지 않는다. task 201 FAIL/INCOMPLETE와 R3 충족(로컬 검증 범위)은 그대로 둔다.

**task 203 — HEAD 대 후보 표적 비교(2회): 비교 완료, 새 회귀 0 [관측].**
- 기준: `git archive f5b4209`(`app/Engine`, `experiments/e2-4k`, 그리고 e2-4k가 의존하는 `experiments/e1-fhd` — task 202 설계 목록에 빠져 있던 필수 추적 의존성)을 외부 Results 폴더에 풀었다. 326개 파일 모두 HEAD blob과 같다. 체크아웃·브랜치 전환·worktree 없음. 후보는 작업 트리(task 201 candidate 6/6)다. 대상 6개 시험 파일은 두 트리에서 바이트가 같다.
- 같은 Xcode·플래그·guard·필터, 각자 새 `OTF_MODEL03_RUN`. 대상 61개(영향 8 + 같은 클래스 대조 53).
- 결과(두 쪽 동일): 실행 61/61, 통과 53, 실패 6, 건너뜀 2(D `OTF_EDGE_FIRST_FRAME`, X `OTF_EDGE_REAL_MEDIA`). 분류: 같은 통과 53, **기존 실패·같은 값 6**, 같은 건너뜀 2, 새 회귀 0, 값 차이 0, 증거 부족 0. 종료 코드 1(알려진 단언 실패, XCTest 실패 줄 19).
  - 형식 기대값 2개: ClipAudio 145행 11 ≠ 8, OperationalStill 37행 11 ≠ 10 — HEAD·후보·task 201 같음.
  - 가장자리 3개: 원본 값이 아닌 화소 2999 / 2519 / 1499, 변별 값도 같음. 표기 없는 SD: 기본 (83,110,206) 대 보정 (69,118,206), Y 14·Cb 8 — 같음.
  - `OTF_MODEL03_RUN`을 설정하자 SpectrumModel 레인 삭제 시험과 StillImageImport 시험이 두 쪽 모두 통과했다. task 201의 실패·중단은 환경 전제 조건이었다.
- 자원: head 171초·컴파일러 최대 713.8 MiB, cand 172초·696.7 MiB, guard 중지 없음. 경고는 후보 세트가 task 201 세트와 같음.
- 증거 `Results/SpExportE4d-P1EngineCompare-T203-01/`(manifest `1f1d3b80…`).

**task 204 — 승인된 시험 전용 수정 4곳: 소스 검사 통과 [소스].** 4개 파일, 5줄 추가·5줄 삭제. 제품 소스·다른 시험·화소/색 단언·허용 오차는 바꾸지 않았다.
1. `ClipAudioTests` 144–145행: 오래된 `currentVersion == 8` → `spectrumVersion == 8`과 `currentVersion >= spectrumVersion`. 주석을 내용 기반 형식 8로 고쳤다. `doc.version == 8`, 형식 4·5 호환·거부 검사, 자막 형식 상수는 그대로다.
2. `OperationalStillImageTests` 37행: 10 → 11. 내용 규칙을 소스에서 확인했다: Spectrum이 있으면 `ProjectPersistence.Project.init`(`ProjectPersistence.swift:33`)이 `ProjectFile.appearanceVersion`(11)을 쓴다. 이 시험은 실제 Spectrum을 추가한다. 내용 동일성 검사는 그대로다.
3. `StillImageImportTests` 29행: 강제 풀기 제거. 변수가 있으면 그것을, 없으면 `temporaryDirectory/otf-model03-<UUID>`(고유, 형제 시험과 같은 방식)를 쓴다.
4. `SpectrumModelTests` 402행: `XCTUnwrap` → 변수가 있으면 그것을, 없으면 `temporaryDirectory`(ProjectPersistenceTests와 같은 방식). 하위 폴더는 이미 고유하다. 건너뜀을 추가하지 않았다(항상 전체 단언 실행).
- 대체 위치는 `TMPDIR`을 따른다. 정식 실행기는 `TMPDIR`을 외부 Results 폴더로 둔다. 쓰는 파일은 KB 수준이다. 정식 전체 실행기에서 `OTF_MODEL03_RUN`은 여전히 필수다(없거나 비어 있지 않으면 시작 거부).
- 검사: 정확한 diff 검토, `git diff --check` 통과, API 정합성 검토(비컴파일), 시험 목록 684개 불변. 수정 시험 해시: ClipAudio `47e3b69e…`, OperationalStill `bd60e9f7…`, StillImageImport `73cd6a49…`, SpectrumModel `c95f8a97…`. 증거 `Results/SpExportE4d-P1EngineTestFix-T204-01/`(manifest `3b3e612f…`).

**task 205 — Engine 전체 회귀(필터 없음, 1회): FAIL / INCOMPLETE [관측].** `NO_NEW_REGRESSION_WITH_KNOWN_FAILURES` 조건을 충족하지 못했다.
- 정본 guard 중지 없음, 772초, 컴파일러 최대 739.5 MiB, 트리 최대 956.3 MiB, 컴파일 성공, 경고 = task 201 세트(새 경고 0). 종료 코드 **1**, XCTest 실패 줄 **16**.
- 목록: 684/684 시작, 미실행 0, 추가 0, **프로세스 중단 없음**. 통과 495·실패 4·건너뜀 185.
- 계층별: **M 506 = 통과 483 + 실패 4 + 건너뜀 19**, C 24 = 통과 1 + 건너뜀 23, X 5 = 건너뜀 5, D 149 = 통과 11 + 건너뜀 138. 모든 건너뜀에 opt-in 사유가 있다.
- 수정 시험 4개 모두 통과. task 201에서 통과한 시험은 모두 통과(회귀 0). task 201에서 미실행이던 M 119개 중 100개가 실행됐다.
- P1 관련: SharedFramePreview 41, SourceColorNormalizer 6, ProductionContentSafety 4, ProductionContentPlanner 1, ExportEndToEnd 7, SpectrumExportEligibility 3 — 모두 통과(명시적 API 시험이며 제품 기본 동작이 아님).
- **발견 1 — M 계층 건너뜀 19개:** `StillImageProbeTests`는 `setUpWithError`에서 `OTF_STILL_PROBE_RUN`이 없으면 클래스 전체를 건너뛴다. task 202 계약은 이 변수를 C 계층으로 적었지만 `tiers.json`은 이 19개를 M으로 분류했다(task 201에서 미실행이었고 시험별 분류기가 클래스 수준 setUp 게이트를 보지 못했다). **승인된 분류의 결함**이며 여기서 다시 분류하지 않았다(소유자 결정 필요).
- **발견 2 — 설명되지 않은 단언 차이:** `testLetterboxedSourceCoversItsRectangleAndLeavesTheBarsBlack`는 같은 변별 값(1 / 1080 / 1 / 1440)으로 실패했지만, task 201과 task 203 두 실행에 있던 다섯째 실패(사각형 안 전체 2519)가 기록되지 않았다. 소스상 안쪽 개수는 오른쪽 열을 포함하므로, 같은 프레임에서 오른쪽 열이 1080이면 0일 수 없다. 원인 미확인. 재시도하지 않았다.
- 보존한 알려진 실패(면제 아님): 6× 2999, 실효 3× 1499(task 203과 같은 값), 표기 없는 SD Y 14·Cb 8(같은 값). 위 발견 2의 2.25× 시험도 실패로 남아 있다.
- 무결성: Git 상태·추적 Swift(task 204 고정)·후보 10/10·frozen V3.2·문서·설정/guard·`.claude`·IND fixture·T200–T204 manifest 모두 불변. 증거 `Results/SpExportE4d-P1EngineRegression-T205-01/`(manifest `d5e0b301…`).

**R-51/D-052 기록:** 가장자리 실패 3개는 계속 필수 제품 결함 해결 항목이다. 표기 없는 SD 색 정확도는 독립 기준과 D6/D-041 검토 전까지 미해결이다. 어느 합성기도 색이 맞다고 가정하지 않는다.

**남은 조건부·외부 범위:** C 24(생성 fixture·별도 승인 필요, 1개는 opt-in 없이 통과), X 5(소유자·실제 미디어), D 149(선택 진단). 발견 1의 19개는 계층 결정 전까지 실행 증거가 없다.

**유지:** 내보내기 범위 UX·성능 백로그(§0.34), D-020, E4-d NO-GO, 공개 Spectrum Export 차단, P1/P2 수락 보류, R-51/D-052 원본 충실도 미충족. Reader 지속 시간 실험은 다시 열지 않는다.

**다음(제안, 가장 작은 단계):** 소유자가 (1) `StillImageProbeTests` 19개를 C로 옮길지 아니면 `OTF_STILL_PROBE_RUN`(새 빈 고유 폴더)을 필수 계약에 넣을지, (2) 발견 2의 조사 방법(소스 읽기 조사, 또는 해당 클래스만 대상으로 한 표적 재실행 1회)을 결정한다. 그 뒤 전체 suite를 다시 판정한다.

### 0.37 필수 시험 범위 보정과 2.25× 단언 조사 (task 206–208, 2026-12-01) [206 조사 완료 · 207 중지 · 208 NOT_EXECUTED]

근거 구분: **[관측]** 이번·과거 실행 로그, **[소스]** 읽기 전용 소스, **[가설]** 미검증. 실행 횟수: 시험 실행 1회(207 표적), 208은 실행하지 않았다. 재시도·소스 변경·앱 빌드 없음.

**소유자 결정(2026-12-01):** task 203·204를 수락한다. task 205 FAIL / INCOMPLETE는 그대로 둔다. 분류 M 506·C 24·X 5·D 149를 유지한다. `StillImageProbeTests` 19개는 M에 남기고, 정식 실행기에서 `OTF_STILL_PROBE_RUN`을 필수로 한다.

**task 206 — 조사와 실행 계약 보정: 완료 [소스 + 관측].**
- **`OTF_STILL_PROBE_RUN` 전제 조건:** 쓰기 가능한 빈 폴더 하나뿐이다. `StillImageProbeTests.setUpWithError`는 변수가 없으면 클래스 전체를 건너뛴다. 변수가 있으면 `<변수>/<시험 이름>` 폴더를 만들고, 이미 있으면 실패한다. 그래서 실행마다 새 폴더가 필요하다. 모든 fixture는 시험 안에서 만든다(외부 fixture·`otf-dev fixtures`·소유자 미디어 없음). 가장 큰 쓰기는 3072×2304 PNG와 8 MiB+1 B 파일이다. 같은 클래스의 X 4개는 별도 변수(보존 fixture·소유자 미디어)가 필요해 계속 건너뛴다.
- **결합 발견(208 차단):** `ImagePreviewCacheTests`(C 7개)도 `OTF_HIGHRES_CACHE_RUN ?? OTF_STILL_PROBE_RUN`을 읽는다. 그래서 필수가 된 변수를 설정하면 필터 없는 실행에서 승인되지 않은 C 시험 7개가 함께 실행된다. 소스 변경 없이는 피할 수 없으므로 소유자 결정이 필요하다.
- **보정한 계약:** 모든 `OTF_*`를 지운 뒤 `OTF_DERIVED_DATA`·`OTF_ENGINE_TEST_ROOT`·`OTF_IND_FIXTURES`·`OTF_MODEL03_RUN`·`OTF_STILL_PROBE_RUN` 다섯 개만 설정한다. 두 run 폴더는 실행기가 새로 만들고(이미 있으면 거부) 비어 있고 쓰기 가능해야 한다. 실효 환경의 `OTF_*`가 정확히 5개인지 점검한다. 정본 guard, 후보 10개, 추적 Swift는 task 204 고정본이다(`run207.zsh`).
- **2.25× 조사:**
  - T201·T203(두 쪽)의 정규화한 클래스 블록은 서로 같다(실패 줄 15). T205에는 사각형 안 전체(2519) 줄 하나만 없고, XCTest의 클래스 집계도 14다. 로그 잘림이 아니라 XCTest가 그 issue를 기록하지 않은 것이다.
  - 네 변 값과 다른 두 구성의 값은 모두 같다. 같은 T205 프로세스 뒤쪽의 `ExperimentalCompositorEdgeModeTests` 기본 합성기 진단은 같은 640×480 구성에서 "inside total 2519"를 출력했다(T201·T203과 같은 줄). **출력은 바뀌지 않았다.**
  - 소스상 안쪽 개수는 같은 프레임의 오른쪽 열을 포함하므로 1080 이상이다. 단언이 통과할 수 없다. 원인은 미해결이다.
- 증거 `Results/SpExportE4d-P1EngineContract-T206-01/`(manifest `bf50a2a6…`).

**task 207 — 표적 1회: 중지 [관측].**
- 대상 28개(`StillImageProbeTests` 23, `CompositionEdgeCoverageTests` 5), 다섯 변수 계약. 종료 코드 1, XCTest 실패 줄 14. 28/28 실행, 중단 없음. 97초, 컴파일러 최대 701.8 MiB, guard 중지 없음, 새 경고 0.
- **`StillImageProbeTests` M 19/19 통과**(필수 범위 충족). X 4개는 각자의 사유로 건너뛰었다.
- 가장자리: 1×·1.5× 통과, 6×(2999)·3×(1499)는 값이 같다. **2.25×는 네 변 값은 같지만 안쪽 전체(2519) 실패가 다시 기록되지 않았다(클래스 14).** 클래스가 맨 먼저 실행된 28개 프로세스에서도 재현됐으므로, 전체 suite 앞쪽 시험의 공유 상태 가설은 배제된다.
- 시험 파일 `CompositionEdgeCoverageTests.swift`는 모든 실행에서 같다(`97ada93c…`). 15를 기록한 실행(T201, T203)은 task 204 이전 시험 소스이고, 14를 기록한 실행(T205, T207)은 task 204 수정 시험 소스다. **관측된 공통 차이는 이것뿐이다(상관관계, 기전 미확인).** 결함이 해결됐다는 근거로 쓰지 않는다.
- 판정: "설명되지 않은 단언 값 변화 없음"을 충족하지 못해 멈췄다. 증거 `Results/SpExportE4d-P1EngineTargeted-T207-01/`(manifest `763554ba…`).

**task 208 — NOT_EXECUTED.** (1) 2.25× 차이가 충분한 증거로 설명되지 않았고, (2) 보정한 계약은 필터 없는 실행에서 승인되지 않은 C 시험 7개를 실행한다.

**R-51/D-052 기록(유지):** 가장자리 결함 3개는 필수 해결 항목이다. 표기 없는 SD 색 정확도는 독립 기준과 D6/D-041 검토 전까지 미해결이다. 어느 합성기도 색이 맞다고 가정하지 않는다.

**남은 범위:** C 24(이 중 7개는 결합으로 실행될 수 있음 — 결정 필요), X 5(`StillImageProbeTests` 4 포함), D 149.

**유지:** 내보내기 범위 UX·성능 백로그(§0.34), D-020, E4-d NO-GO, 공개 Spectrum Export 차단, P1/P2 수락 보류, R-51 미충족. Reader 지속 시간 실험은 다시 열지 않는다.

**다음(제안, 가장 작은 단계):** 소유자 결정 2개.
1. 2.25× 기록 누락의 기전 조사 방법: (가) task 204 이전·이후 시험 번들을 같은 조건에서 `CompositionEdgeCoverageTests`만 대상으로 각 1회 실행해 상관관계를 확인하거나, (나) 해당 단언의 기록 경로를 읽기 전용으로 조사한다.
2. `ImagePreviewCacheTests` 결합 처리: C 7개가 결합으로 실행되는 것을 인정할지, 시험 전용 분리를 승인할지 정한다.

### 0.38 2.25× 단언 기록 차이 조사 (task 209–210, 2026-12-01) [209 원인 미확립 · 210 NOT_EXECUTED]

근거 구분: **[관측]**, **[소스]**, **[가설]**. 실행: 기존 시험 번들 실행 2회(빌드 없음, 각 1회). 210은 실행하지 않았다. 재시도·소스 변경·앱 빌드 없음.

**소유자 결정(2026-12-01):** task 207 영상 probe 필수 시험 19/19를 수락한다. task 205 FAIL / INCOMPLETE와 task 208 NOT_EXECUTED는 그대로다. `OTF_STILL_PROBE_RUN`으로 함께 켜지는 `ImagePreviewCacheTests` 7개의 실행을 승인한다. 분류는 C로 유지한다.

**task 209 — 읽기 조사 [관측 + 소스].**
- 보존된 시험 번들(재빌드 없음, 해시 확인): T201 `8ed506c2…`·T203 cand `580ea7fa…`(task 204 이전, `swift test`에서 15), T205 `9e261b9c…`·T207 `a205a4db…`(이후, `swift test`에서 14).
- `CompositionEdgeCoverageTests.swift.o`의 기계어(__text 역어셈블)는 네 빌드에서 **완전히 같다**.
- T201 대 T205: 오브젝트 201개, 코드가 다른 것은 task 204의 시험 파일 4개뿐이다. Engine·OTFDevSupport·E2Core와 가장자리 시험은 코드가 같다. 가장자리 시험은 그 4개 파일을 호출하지 않는다[소스].
- 재료 영상은 프로세스마다 임시 폴더에 만들고 지운다(실행 사이 공유 상태 없음).
- 읽기만으로는 번들 의존인지 실행 경로·런타임 의존인지 가를 수 없어, 승인된 실행 2회를 했다.

**task 209 — 기존 번들 실행(각 1회, `CompositionEdgeCoverageTests`만) [관측].**
- 실행 방식은 SwiftPM의 macOS 실행 형식이다: `xcrun xctest -XCTest OnTheFrameEngineTests.CompositionEdgeCoverageTests <번들>`, Xcode 플랫폼 경로의 DYLD 설정. 다섯 변수 계약, 새 폴더, 정본 한도(guard 중지 없음).
- **pre(T201 번들): 실패 15, T201과 같은 블록(2519 포함).**
- **post(T205 번들): 실패 15, T201과 같은 블록(2519 포함).**
- 결과(두 번들 같음): 1×·1.5× 통과, 6× 2999·2.25× 2519(변 1/1080/1/1440)·3× 1499 실패 — 기존 값과 같다.
- 각 2초, xctest RSS 약 97 MB, 저장소 +72 KiB.

**결론.**
- `swift test`에서 14를 기록한 바로 그 T205 번들이 직접 xctest 실행에서는 15를 기록했다. 따라서 14는 task 204 이후 번들의 결정적 성질이 아니다. task 204와의 상관관계는 원인이 아니며, 이 번들과 실행 경로에서는 반박됐다.
- 렌더링 출력은 측정한 모든 곳에서 같다. 결함이 바뀌거나 해결됐다는 증거는 없다.
- **정확한 증거 공백:** 14는 task 204 이후 빌드의 `swift test` 실행(T205·T207, 2/2)에서만 나왔다. 15는 이전 빌드의 `swift test` 실행(T201·T203×2, 3/3)과 두 번들의 직접 xctest 실행(2/2)에서 나왔다. `swift test` 실행 경로(환경·인수·출력 처리)와 이후 빌드의 상호작용인지, XCTest의 간헐적 issue 기록 누락인지는 정하지 못했다[가설, 미시험].
- **진행 관문 미충족 → task 210 NOT_EXECUTED.**
- 증거 `Results/SpExportE4d-P1AssertionReview-T209-01/`(manifest `71015beb…`).

**R-51/D-052(유지):** 가장자리 결함 3개는 필수 해결 항목이다. 표기 없는 SD 색 정확도는 독립 기준과 D6/D-041 검토 전까지 미해결이다.

**남은 범위:** C 24(이 중 7개는 결합 실행 승인됨, 아직 미실행), X 5, D 149. 필수 M 506의 전체 실행 증거는 아직 없다(task 205: 19개 건너뜀. 그 19개는 task 207에서 단독 통과).

**유지:** 내보내기 UX·성능 백로그(§0.34), D-020, E4-d NO-GO, 공개 Spectrum Export 차단, P1/P2 수락 보류, R-51 미충족. Reader 지속 시간 실험은 다시 열지 않는다.

**진행 결정 제안(소유자 결정, 가장 작은 단계):** 다음 둘 중 하나를 고른다.
- (가) **판정 기준 명시 후 전체 suite 1회.** 가장자리 시험은 *시험 결과(실패)와 기록된 각 단언 값이 이전과 같음*으로 판정한다. 2.25× 시험의 단언 줄 수 차이(14/15)는 XCTest 기록 차이로 공개 기록하고, 결함 해결로 해석하지 않는다. 시험 결과가 실패가 아니거나 기록된 값이 다르면 FAIL로 한다.
- (나) **`swift test` 경로 확인 1회.** `swift test -v`로 실제 xctest 실행 인수·환경을 기록하는 표적 1회로 실행 경로 차이를 확인한 뒤 결정한다.

### 0.39 보고 공백 예외를 둔 Engine 전체 회귀 (task 211, 2026-12-01) [NO_NEW_REGRESSION_WITH_KNOWN_FAILURES_AND_REPORTING_GAP]

근거 구분: **[관측]** 이번 실행, **[이력]** task 201–209 기록, **[미해결]**. 실행: 필터 없는 Engine 시험 1회. 재시도·소스 변경·앱 빌드 없음.

**소유자 결정(2026-12-01):** task 209 관찰을 수락하고 단언 기록 조사를 종료한다(원인 미해결로 보존). task 205 FAIL / INCOMPLETE와 task 208·210 NOT_EXECUTED는 그대로다.
- **좁은 보고 예외:** 2.25× 시험의 사각형 안 전체(2519) 단언 기록 하나에만 적용한다. 그 시험은 실패여야 하고, 기록된 네 변 값은 1 / 1080 / 1 / 1440이어야 한다. 15줄 기록이든, 그 줄만 빠진 14줄 기록이든 인정한다.
- 기록이 없다는 것을 화소 차이 0으로 해석하지 않는다. 원인을 XCTest 결함으로 확정하지 않는다.
- 결합된 `ImagePreviewCacheTests` 7개의 실행을 포함한다(분류는 C 유지).

**결과 [관측].**
- **실행:** task 207 계약(`OTF_*` 다섯 개, 두 run 폴더는 새로 만들어 비어 있음), 제품 실험 활성화 꺼짐. 사전 점검(후보 10/10, 추적 Swift는 task 204 고정본, frozen·설정·`.claude`·T203–T209 manifest 불일치 0) 통과.
- **자원:** 정본 guard 중지 없음, 772초, 컴파일러 최대 685.4 MiB, 트리 최대 942.8 MiB, 경고 = task 201 세트(새 경고 0).
- **원시 결과:** 종료 코드 **1**, XCTest 실패 줄 **16**("684 tests, 159 skipped, 16 failures").
- **목록:** 684/684 시작, 추가·미실행·중단 0. 통과 521·실패 4·건너뜀 159.
- **계층별:** **M 506 = 통과 502 + 실패 4(건너뜀 0)**. C 24 = 통과 8(승인된 캐시 7 + opt-in 없이 기본 실행되는 `EndTimelinePlaybackTests/testExactBoundaryPolicy`) + 건너뜀 16. X 5 건너뜀. D 149 = 통과 11 + 건너뜀 138. 모든 건너뜀에 opt-in 사유가 있다.
- **필수 범위:** `StillImageProbeTests` M 19/19 통과(X 4 건너뜀), `ImagePreviewCacheTests` 7/7 통과, task 204 수정 시험 4/4 통과, P1 관련 62/62 통과. task 201 통과 시험 중 지금 통과하지 않는 것 0.
- **알려진 실패 4개(값은 기준 기록과 같음):**
  - 6× — 변 1/1080/1/1920, 안쪽 2999.
  - 3× — 변 1/540/1/960, 안쪽 1499.
  - **2.25× — 실패, 변 1/1080/1/1440, 안쪽 전체(2519) 기록 없음 → 예외 적용**(조사한 형태 그대로, 다른 차이 없음). 같은 프로세스의 기본 합성기 진단은 같은 구성에서 "inside total 2519"를 출력했다(T201과 같음).
  - 표기 없는 SD — 기본 (83,110,206) 대 보정 (69,118,206), Y 14·Cb 8 > 2.
  - 가장자리 클래스 실패 줄은 14다(완전한 기록은 15).
- **판정: NO_NEW_REGRESSION_WITH_KNOWN_FAILURES_AND_REPORTING_GAP.** 시험한 목록과 보존된 비교 증거의 범위 안에서만 성립한다. 깨끗한 Engine PASS, P1/P2 수락, 원본 충실도 결함 해결이 아니다.
- 증거 `Results/SpExportE4d-P1EngineRegression-T211-01/`(manifest `ea3ae448…`).

**남은 범위와 공백.**
- C 16(이미지 내보내기·제품 이미지 Preview·끝 재생·carrier·clock·scope — 생성 fixture와 별도 승인 필요), X 5(소유자·실제·보존 미디어), D 138(선택 진단).
- 2.25× 기록 공백의 원인은 미해결이다(§0.38).
- 앱 수준 자체 검사(샌드박스 앱 selftest)는 이번 범위가 아니며 실행하지 않았다.

**R-51/D-052(유지):** 가장자리 결함 3개는 필수 해결 항목이다. 표기 없는 SD 색 정확도는 독립 기준과 D6/D-041 검토 전까지 미해결이다. 어느 합성기도 색이 맞다고 가정하지 않는다.

**유지:** 내보내기 범위 UX·성능 백로그(§0.34), D-020, E4-d NO-GO, 공개 Spectrum Export 차단, P1/P2 수락 보류, R-51 미충족. 단언 기록·Reader 지속 시간 조사는 다시 열지 않는다.

**다음(제안, 가장 작은 앱 자체 검사 회귀):**
- guarded DEBUG 앱 빌드 1회(현재 후보, P1 플래그 꺼짐) 뒤 `app/scripts/selftest.sh` 1회. 생성 fixture(`otf-dev fixtures`)만 쓰고 제품 실험 활성화 인수는 넣지 않는다.
- 주의: 이 스크립트는 저장소 안 `app/.build`·`app/Engine/.build`·`app/selftest-work`에 쓰고 fixture를 생성한다. 그래서 별도 승인과 관리 예산 확인이 필요하다.
- 판정은 `verify-result.json`과 이전 selftest 기록 비교로 한다.
- 이 제안은 task 212(§0.40)에서 실행 계약 **제안**으로 다시 정리했다. 그 결과 `selftest.sh`를 그대로 실행하는 방식은 권고하지 않는다.

### 0.40 앱 자체 검사 회귀 준비 (task 212, 2026-12-02) [조사·설계]

근거 구분: **[소스]** 이번 읽기 전용 검사, **[관측]** 이번 해시·크기·상태 측정, **[이력]** 과거 증거, **[제안]** 미승인 계약. 이번 작업에서는 빌드, 컴파일, fixture 생성, 시험 실행, 앱 실행, 저장공간 정리, guard·소스·시험 변경, 스테이징을 하지 않았다.

**소유자 결정(2026-12-02):** task 211을 판정 범위 안에서 수락한다. 판정은 **NO_NEW_REGRESSION_WITH_KNOWN_FAILURES_AND_REPORTING_GAP**다. 깨끗한 Engine PASS, P1/P2 수락, 원본 충실도 결함 해결은 아니다. 알려진 화소·색 실패 4개와 2.25× 기록 공백(원인 미해결)은 그대로 남는다. 단언 기록 조사와 Reader 지속 시간 조사는 다시 열지 않는다.

**1. `app/scripts/selftest.sh`의 실제 단계 [소스].** 스크립트 SHA-256은 `7e640a25…`다.
1. `derived-data.sh`를 source한다. 외부 APFS 검사가 실패하면 멈춘다. 기본 앱 경로는 `$OTF_DERIVED_DATA/Build/Products/Debug/OnTheFrame.app`이고 `APP`으로 바꿀 수 있다. 앱이 없으면 exit 2로 끝난다. 이 스크립트는 앱을 빌드하지 않는다.
2. `swift build --package-path Engine --product otf-dev`를 실행한다. 단일 작업 옵션, scratch path, 자원 guard가 없고, `| grep … || true` 때문에 빌드 실패가 가려진다. 산출물은 저장소 안 `app/Engine/.build`에 쓴다.
3. `Engine/.build/debug/otf-dev fixtures .build/test-work/fixtures`를 실행한다. `DevFixtures.ensureAll`은 이미 있는 파일을 그대로 둔다(덮어쓰기 없음). 없는 파일만 `.tmp-…`로 만든 뒤 옮긴다.
4. `app/selftest-work/outside-probe.txt`를 쓴다(있으면 덮어씀). 그다음 `app/selftest-work/run-<UTC>/sources`를 만들고 fixture 전부를 `cp -c`(APFS 복제)로 복사한다.
5. 실행 명령은 `open -n -W -a "$APP" "$PWD/$RUN" --args -OTFLayoutSuite dev.ontheframe.test.layout -OTFSelfTest`이다. 결과 파일은 최대 300초 기다린다.
6. 시간 초과면 exit 1로 끝난다. 이때 **앱을 종료하지 않는다.**
7. `otf-dev verify $RUN`이 `verify-result.json`을 쓴다. 종료 코드가 판정이다.
8. `KEEP=1`이 아니면 `last-verify-result.json`·`last-selftest-result.json`을 복사한 뒤 **run 폴더를 `rm -rf`로 지운다**(내보낸 영상 증거가 사라짐).

**2. 그대로 실행하면 안 되는 이유 [소스·관측].**
- **in-repo 쓰기:** 단계 2–4가 저장소 안 무시 경로에 쓴다. 외부 볼륨 정책과 어긋난다.
- **guard 없는 Swift 빌드:** 단계 2는 정본 중지 조건(단일 컴파일러, RSS 감시)을 지키지 않는다.
- **오래된 판정기로 대체될 위험:** 저장소 안에 2026-11-04 `otf-dev`(`app/Engine/.build/out/Products/Debug/otf-dev`)가 남아 있다. 단계 2가 실패해도 출력이 가려지므로, 판정이 현재 후보가 아닌 이 오래된 바이너리로 조용히 진행될 수 있다.
- **증거 삭제:** 단계 8이 run 폴더를 지운다.
- **시간 초과 처리:** 시간 초과 때 앱이 남는다. 실행 중인 다른 OnTheFrame도 확인하지 않는다.
- **README 기록과의 차이:** README 102행은 `app/selftest-work/last-verify-result.json`에 결과가 남는다고 쓰지만, 현재 그 파일은 없다 [관측].

**3. 앱 쪽 검사 목록 [소스].** `SelfTest.swift`(`3d0c2d1d…`)와 `SelfTestQueueChecks.swift`(`a45b1104…`)는 2026-11-23 기록(아래)과 해시가 같다. 결과 행은 62개다. hardlink 생성에 실패하면 61개가 된다.

| 묶음 | 행 수 | 항목 |
| --- | --- | --- |
| 샌드박스 | 4 | `sandbox.active`, `outsideReadDenied`, `outsideWriteDenied`, `grantedFolderWritable` |
| 가져오기·probe | 13 | `fixtures.present`, `import.batchProgress`, `import.accepted`, `probe.timing.*` 3, `import.rejectionsReported`, `probe.reject-*` 5, `probe.rotation` |
| 편집 | 11 | `edit.add` … `edit.trimStart` |
| 프리뷰·빈틈 | 4 | `preview.latestSnapshotApplied`, `preview.playsAndEditPauses`, `edit.liftLeavesTrailingGap`, `preview.gapTimelinePlanned` |
| 내보내기 | 23 | 성공·취소·실패·대치·변경 보존·생김 보존(진행·경과 포함) 14, `export.sourceRejected.path/hardlink` 2, `export.unconfirmedRejected`, `alert.queuedNotReplaced`, `queue.*` 3, `export.cancelRepeated(.exportsRan)` 2. (`export.timedSources`는 아래 행에 있다.) |
| 정리·순서 | 7 | `export.timedSources`, `import.cancel`, `ops.serializedNoOverlap`, `sources.unchanged`, `export.noSiblingTempFiles`, `export.tempDirsRemoved`, `import.ignoredAfterDiscard` |

`otf-dev verify`(main.swift `0573cdcd…`)가 추가로 판정하는 것:
- 행 전체 통과 여부.
- `out/export.mp4`의 프레임 수, 경계 프레임, 클릭 onset.
- `out/timed.mp4`(29.97·VFR 원본)의 같은 항목.
- 전체 PASS 조건은 행 실패 0, export PASS, timed PASS 세 가지다.

**4. 진입 조건과 DEBUG 경계 [소스].**
- **진입:** `-OTFSelfTest`는 `#if DEBUG` 안의 `application(_:open:)` 분기다. 실행 인수와 폴더 URL이 둘 다 있어야 한다. 앞쪽 분기들은 각자의 인수가 없으면 지나간다.
- **레인 구성:** `-OTFSelfTest`는 `legacyTwoLaneEntryPoints`에 있으므로 두 레인 새 프로젝트로 시작한다. 이것은 의도된 DEBUG 회귀 호환이며, 제품 여섯 레인 경로는 이 검사에 들어 있지 않다.
- **P1:** `ProjectStore.productionPreviewP1Enabled`는 실행 인수 `-OTFProductionPreviewP1`가 있고 `-OTFSharedPlaybackProof`가 없을 때만 참이다. 환경 변수나 UserDefaults로는 켜지지 않는다.
- **P2 진단:** `SharedFramePreviewDiagnostics.isEnabled`는 실행 인수 `-OTFPreviewDiagnostics`로만 켜진다.
- **환경 변수로 열리는 진입점:** `OTF_CONTINUOUS_RUN`, `OTF_DIRECT_REGRESSION`, `OTF_CONTINUOUS_FIXTURE`, `OTF_RESULT_FD`를 쓰는 진입점이 있다. 다만 각각 자기 실행 인수(`-OTFStartupFrameContract`, `-OTFContinuousParityTest`, `-OTFStillFrameParityTest`)도 함께 있어야 열린다.
- **Release:** 이 경로들은 Release에 없다(task 198 정적 격리).

**5. 재사용할 수 있는 산출물 [관측].**
- **앱:** task 192 DEBUG 앱(`DerivedData/SpExportE4d-P1ParityBuild-T192-01/…/OnTheFrame.app`)이다. 실행 파일 `20d60ee7…`과 debug.dylib `2c1eb886…`이 빌드 기록과 같고, `codesign --verify --strict`를 통과했다. entitlement는 app-sandbox, user-selected read-write, app-scope bookmarks, get-task-allow다.
  - task 192 이후 바뀐 Swift 파일은 task 204의 Engine 시험 파일 4개뿐이다(T192 snapshot 대조, 불일치 4). 이 시험 대상은 Xcode 앱 프로젝트에 없다(`project.pbxproj` 참조 0).
  - 설정 파일(pbxproj, entitlement, Info.plist, Package.swift, scripts)은 T192 기록과 같다.
  - 빌드 플래그(`DEBUG OTF_IMAGE_IMPORT`, 번들 ID `dev.ontheframe.spectrumfx02c.flickerfix02`, `-jobs 1`)는 2026-11-23 자체 검사 빌드와 같다.
  - → **새 빌드는 필요하지 않다**(실행 전 같은 검사를 다시 통과하는 조건).
- **판정기:** task 211이 같은 후보로 만든 `DerivedData/SpExportE4d-P1EngineRegression-T211-01/arm64-apple-macosx/debug/otf-dev`(`5cdc49dd…`)다. 생성 시각이 T211 실행 창 안이다. 후보 10개는 T211 `candidate.sha256`과 모두 일치하고, 추적 Swift 327개는 T211 snapshot과 불일치 0이다. 저장소 안 오래된 `otf-dev`는 쓰지 않는다.
- **fixture:** `app/.build/test-work/fixtures`(25개, 할당 약 38 MiB, `.tmp-` 잔여 없음)는 2026-11-23 실행의 `sources`와 25개 해시가 모두 같다. `DevFixtures.swift`(`622d4ea8…`)는 마지막 커밋 이후 바뀌지 않았다. → **새 생성 없이 읽기 전용 복제로 쓸 수 있다.** 새로 생성하면 인코더 출력이 달라져 이력 비교성이 떨어질 수 있다(가설).
- **이력 비교 기준:** `Results/SpPublicSelfTest-Validate-20261123-01/suites/selftest`(2026-11-23 06:53–06:53:41Z). **62 PASS / 0 FAIL of 62**, 기대 62. 그 실행은 `otf-dev verify`를 하지 않았다(내보내기 프레임 판정 없음). 더 오래된 기록(README: 41/41, 43/43, 58/58과 내보내기 판정 통과)은 행 구성이 달라 수량 비교에 쓰지 않는다.

**6. 저장 위치 대응 [제안].** 작업 ID 예는 `SpExportE4d-P1OffSelfTest-T213-01`이다.

| 기존(`selftest.sh`) | 제안 |
| --- | --- |
| `app/Engine/.build`(otf-dev 빌드) | 쓰지 않음. T211 `otf-dev`를 읽기 전용으로 실행 |
| `app/.build/test-work/fixtures`(생성) | 읽기 전용 원본(해시 검사 뒤 `cp -c`만). 생성하지 않음 |
| `app/selftest-work/outside-probe.txt` | `Results/<ID>/outside-probe.txt` |
| `app/selftest-work/run-<UTC>/` | `Results/<ID>/run/`(지우지 않음) |
| `last-*.json` | 쓰지 않음. 결과는 run 폴더와 `Results/<ID>/` 기록 |
| DerivedData | 새로 만들지 않음(재사용 검사가 실패하면 중지) |

- 외부 run 폴더 방식은 2026-11-23 실행에서 이미 동작했다 [이력]. 샌드박스 앱은 `open`으로 넘긴 폴더만 접근하고, 상위 폴더의 `outside-probe.txt`로 거부를 확인한다.
- 앱 컨테이너(내부 디스크, 위 번들 ID)에는 레이아웃 suite 설정과 내보내기 임시 파일이 생긴다. 임시 파일은 검사가 지운다(`export.tempDirsRemoved`). 컨테이너는 관리 예산 밖이므로 실행 전후 크기만 기록한다.

**7. 저장공간·자원 추정 [관측·제안].**
- **현재 관리 산출물:** 19,926,012 KiB(약 19.0 GiB)다. 조기 중지 39.25 GiB 미만이다(`storage-budget.sh` 판정 OK). `/Volumes/Data`(APFS) 여유는 약 687 GiB다. 보관본은 따로 약 23.8 GiB다(이번에 측정, 예산 밖).
- **이번 실행 증가 예상:** 약 70 MiB.
  - run 폴더 약 66 MiB: 2026-11-23 기록 65.7 MiB = 원본 복제 약 38 MiB + `out` 약 32 MiB. `du`는 APFS 복제도 할당으로 센다.
  - 기록·sampler 약 1–2 MiB.
  - 일시 최대는 약 +40 MiB로 본다(취소된 내보내기 임시 파일).
  - 새 빌드를 하면 DerivedData 약 0.37 GiB가 더해진다(T192 측정치). 새 fixture를 생성하면 약 38 MiB가 더해진다.
- **메모리:** 앱 RSS 이력은 약 0.2 GiB다(task 171). 컴파일이 없으므로 컴파일러 한도는 적용 대상이 없다. 작업 프로세스 합계 조기 중지 2.7 GiB / hard 3 GiB, memory pressure, 관측 상실 중지는 그대로 적용한다.
- **시간:** 앱 약 32초(이력), 판정 수십 초, 앱 제한 300초다.

**8. 플래그 꺼짐 실행 계약 [제안].**
- **허용 인수:** 정확히 `-OTFLayoutSuite dev.ontheframe.test.layout -OTFSelfTest`만 쓴다(`selftest.sh`, 2026-11-23과 같음).
- **금지 인수:** 하나라도 앱 argv에 있으면 중지한다.
  - P1·P2: `-OTFProductionPreviewP1`, `-OTFPreviewDiagnostics`.
  - 증명·parity: `-OTFSharedPlaybackProof`, `-OTFSharedFrameProof`, `-OTFP1ReaderParity`, `-OTFPreviewL1`, `-OTFFullPreviewParity`.
  - 합성기: `-OTFCompositorPilot`, `-OTFCompositorPreviewDiagnostic`, `-OTFCompositorDiagVideoOutput`, `-OTFSpectrumParityCompositor`.
  - 기타: `-OTFForceDirect`, `-OTFEnableImageImport`, `-OTFWindowLifecycleTrace`, `-OTFLayoutReset`(기준 실행과 같게 두기 위해), 그 밖의 `-OTF*` 진입 인수.
- **환경 변수:** 실행기 환경에 `OTF_*` 변수가 있으면 중지한다. 앱은 `open`으로 시작하므로 셸 환경을 넘겨받지 않는다. `open --env`는 쓰지 않는다.
- **실행 중 확인:** 시작한 앱 PID가 다음 세 조건을 모두 만족하는지 확인하고 기록한다. 하나라도 어긋나면 중지한다.
  - 실행 파일 경로가 T192 번들이다.
  - 시작 시각이 run 시작 뒤다.
  - 인스턴스가 1개다.
  - 같은 PID의 `ps -o args`를 기록해 위 인수 계약을 확인한다.
- **판정 해석:** 실행 결과로 P1 경로가 쓰였는지 관측할 수 없다(진단이 꺼져 있음). 그래서 플래그 꺼짐의 근거는 소스 조건(§0.40.4)과 기록한 argv다. 이 검사는 P1 경로를 실행하지 않는다.

**9. guard 절차 [제안].**
- **P0 사전 점검.** 하나라도 실패하면 NOT_RUN으로 기록하고 실행하지 않는다.
  - Git: 루트, 브랜치 `feature/spectrum-effects`, HEAD `f5b42093…`, 상태가 기준(수정 12 + untracked 4)과 같다.
  - 소스: 후보 10/10이 T211과 같다. 추적 Swift가 T211 snapshot과 같다. 설정 파일이 T192 기록과 같다.
  - 앱: 실행 파일·dylib 해시, strict 서명, entitlement.
  - 판정기·fixture: `otf-dev` 해시가 같다. fixture 25개가 기준 해시와 같다.
  - 환경: 실행 중인 OnTheFrame 0개, `/Volumes/Data` APFS 마운트, `otf_budget_check` OK, 여유 공간, run 폴더 없음, `OTF_*` 환경 0.
- **P1 준비.** `Results/<ID>/`, `outside-probe.txt`, `run/sources`를 만들고 25개를 `cp -c`로 복사한다. 원본 해시를 기록한다.
- **P2 실행 1회.**
  - `open -n -W -a <T192 앱> <run> --args <허용 인수>`로 실행한다.
  - sampler는 0.5초 간격으로 다음을 기록한다: PID 정체, RSS(앱 + otf-dev 합계), memory pressure, 관리 예산.
  - 결과가 300초 안에 없으면 정체를 확인한 그 PID만 TERM으로 끝내고 INCOMPLETE로 기록한다. 재시도하지 않는다.
- **P3 판정.**
  - 행 판정: 행 62개, 이름 집합이 2026-11-23 기록과 같은지, `sandboxContainer = true`인지 본다.
  - `otf-dev verify <run>`(T211 바이너리)를 실행하고 원래 종료 코드와 전체 출력을 보존한다.
- **P4 사후 점검.**
  - 소스·앱·판정기·fixture 해시가 그대로인지 확인한다.
  - Git 상태가 같은지, 앱 프로세스가 없는지 확인한다.
  - 저장공간과 컨테이너 크기를 기록하고 `manifest.sha256`을 만든다. run 폴더는 지우지 않는다.

**10. 판정 기준과 중지 조건 [제안].**
- **PASS_FLAG_OFF_APP_SELFTEST** — 다음을 모두 만족할 때만이다.
  - 행 62/62가 통과하고 이름 집합이 기준과 같다.
  - `otf-dev verify` 종료 코드가 0이고 `pass = true`다(export·timed 모두 PASS).
  - 앱이 300초 안에 스스로 종료했다.
  - guard 중지가 없고, 인수·환경 계약과 사후 무결성을 충족했다.
- **FAIL** — 행 실패나 verify 실패가 하나라도 있으면 FAIL이다. 실패 항목과 detail을 보존하고 재실행하지 않는다. ROADMAP §S.6의 "간헐 자체 검사 실패"와 겹칠 수 있으므로, 재실행 여부는 소유자가 결정한다.
- **INCOMPLETE** — 행 수가 다르거나(예: hardlink 실패로 61), 시간이 초과됐거나, 결과 파일이 없을 때다.
- **NOT_RUN** — 사전 점검이 실패한 경우다.
- **RUNNER_ERROR** — 결과 파일을 읽지 못한 경우다. 파일은 보존한다.
- **중지 조건:** 정본 자원 조건, 관측 상실, 다른 OnTheFrame 실행, 금지 인수·환경 발견, 예상 밖 쓰기 경로(저장소 안 `.build`·`selftest-work` 변화). 사후 점검에서 저장소 안 무시 경로의 크기·mtime이 바뀌었으면 기록하고 보고한다.

**11. 범위 경계와 남은 위험.**
- PASS라도 P1/P2 수락, 플래그 꺼짐 회귀 **전체**의 충족, Release 동작, 원본 충실도의 근거가 아니다. 이 검사는 두 레인 레거시 시작의 가져오기·편집·내보내기·대기열 경로만 본다. 자막, Spectrum, 이미지, 여섯 레인, 다른 자체 검사(`*-test.sh` 약 40개)는 들어 있지 않다.
- 2026-11-23 이후 바뀐 앱 소스(P1·계측·parity 하네스)는 플래그가 꺼져 있으면 실행되지 않는 분기가 대부분이다. 다만 `ProjectStore`의 설치 경로 기록(`legacyFlagDisabled`)과 종료 훅은 꺼진 상태에서도 지나간다. 회귀 신호는 바로 이 부분이다.
- 레이아웃 suite를 초기화하지 않는다(기준과 같게). 컨테이너에 남은 이전 값이 영향을 줄 수 있다.
- 내보내기 판정은 1080p 전체 화면 fixture라 알려진 가장자리 크기 조정 실패와 겹치지 않는다(가설). 4개 실패는 그대로 열린 항목이다.
- 실행 중 자동 UI 경고창이 뜨므로, 소유자는 실행 동안 Mac 조작을 피해야 한다.

**12. 필요한 소유자 승인.**
1. 작업용 실행기와 기록을 `Results/<ID>/`에 만드는 것(저장소 소스·`selftest.sh`·guard는 바꾸지 않음).
2. T192 앱, T211 `otf-dev`, 기존 fixture의 읽기 전용 재사용.
3. 앱 실행 1회와 `otf-dev verify` 1회.
4. (조건부) 재사용 검사가 실패했을 때: guarded DEBUG 빌드 1회(T192와 같은 명령, 새 ID), 또는 외부 폴더에 fixture 새로 생성. 각각 별도 승인이다.
5. (대안, 비권고) `selftest.sh`를 그대로 실행하려면 저장소 안 쓰기와 guard 없는 `swift build`를 승인해야 한다.

**유지:** 알려진 화소·색 실패 4개, R-51/D-052 원본 충실도 요구(미충족), 수명 주기·자원 감사 항목, D-020과 내보내기 개선 백로그, E4-d NO-GO, 공개 Spectrum Export 차단, P1/P2 수락 보류. 단언 기록·Reader 지속 시간 조사는 다시 열지 않는다.

### 0.41 플래그 꺼짐 앱 자체 검사 회귀 (task 213, 2026-12-02) [PASS_FLAG_OFF_APP_SELFTEST]

근거 구분: **[앱 관측]** 앱이 쓴 결과, **[판정기]** `otf-dev verify`, **[이력]** 2026-11-23 기록, **[미검증]**. 소유자 승인(2026-12-02)으로 §0.40 계약을 실행했다.

**실행 횟수:** 앱 실행 1회, `otf-dev verify` 1회. 빌드, 컴파일, fixture 생성, 재시도, 소스·`selftest.sh`·guard 변경, 정리는 없었다. 증거는 `Results/SpExportE4d-P1AppSelfTest-T213-01/`(manifest `f04b062a…`, 116개)다.

**사전 점검(PASS).**
- **Git:** 기준 상태와 같다.
- **소스:** 후보 10/10, T211 snapshot, frozen V3.2, T192 설정 파일이 기록과 같다.
- **T192 runtime gate:** 소스 snapshot 줄 하나만 실패했다(예상된 결과). 실행기는 차이가 정확히 task 204 시험 파일 4개이고 그 해시가 T211 후보와 같을 때만 이 실패를 허용한다. 실제로 그 조건이 충족됐다.
- **앱:** 실행 파일 `20d60ee7…`, dylib `2c1eb886…`, strict 서명 통과.
- **판정기:** `otf-dev` `5cdc49dd…`, 생성 시각이 T211 실행 창 안이다.
- **fixture:** 25개가 2026-11-23 실행 원본과 같다.
- **환경:** APFS, `OTF_*` 환경 0, 실행 중인 앱·컴파일러·빌드 프로세스 0, memory pressure 정상, 예산 OK, hardlink 가능.

**앱 실행 [앱 관측].**
- 명령: `open -n -W -a <T192 앱> <run> --args -OTFLayoutSuite dev.ontheframe.test.layout -OTFSelfTest`.
- 실제 argv는 실행 파일 경로와 위 인수 두 개뿐이다(정확히 일치). 시작 시각은 run 시작 뒤, 인스턴스는 1개, 앱 환경에 `OTF_*`는 없다(이름만 기록).
- 앱은 28.4초에 스스로 종료했다. open 종료 코드 0, 종료 개입 불필요, 앱 트리 RSS 최대 210.6 MiB, guard 중지·충돌 보고서는 없다.
- **결과 62/62 통과.** 행 이름과 순서가 2026-11-23 목록과 같고, `sandboxContainer = true`다.
- 분류별: 샌드박스 4, 가져오기·probe 13(29.97·25·VFR 시각 분석 포함), 편집 11, 프리뷰·빈틈 4, 내보내기 23, 정리·순서 7.
- **로그:** `dev.ontheframe.app` 오류·fault 줄은 0이다. Apple 프레임워크에서 오류 68줄과 fault 1줄이 나왔다(CoreAudio 분석, 거부 fixture·실패 주입과 맞는 CoreMedia 오류, sandbox 안 AppIntents 연결). 개별 원인은 확인하지 않았고 비교할 이력 로그도 없다.

**판정기 [판정기].**
- `otf-dev verify <run>`: 종료 코드 0, **OVERALL PASS**, 행 62 PASS / 0 FAIL.
- **export.mp4:** 235/235 프레임, 경계 5개 일치, 끝 빈틈 90프레임, onset 7개 최대 오차 0.
- **timed.mp4**(29.97 fps·VFR 원본): 378/378 프레임, 경계 27개 일치, onset 15개 최대 오차 0.
- 공통: 1920×1080 avc1, AAC 48 kHz 2채널. 실행 2.6초, RSS 최대 52.3 MiB.
- 이 판정기가 이 후보에서 실행된 것은 처음이다. 2026-11-23 실행은 판정기를 돌리지 않았으므로 프레임 판정의 이력 일치는 주장하지 않는다.

**사후 점검.**
- 앱, 판정기, 원본 fixture(정확히 25개), 후보, snapshot, 설정 모두 그대로다.
- Git 상태가 실행 전과 같고, 남은 프로세스는 없다.
- 관리 저장공간 증가는 78,648 KiB(약 77 MiB)로 예상 범위 안이다. 실행 뒤 합계는 20,004,780 KiB다.
- 앱 임시 위치는 `/Volumes/Data/.TemporaryItems/…`였고 남은 것은 없다.

**사고(작업자 실수, 판정과 무관).** 실행이 끝난 뒤 첫 사후 점검 명령이 `eval` 안의 `cd` 때문에 엉뚱한 폴더에 기록 파일을 썼다. 원본 fixture 폴더에 1개, 저장소 루트에 8개(untracked)다. 삭제하지 않고 모두 증거 폴더의 `incident-misplaced-postcheck/`로 옮겼고(`INCIDENT.txt`), 절대 경로로 고친 `post213.zsh`로 다시 점검했다. 남은 흔적은 fixture 폴더의 디렉터리 mtime뿐이다.

**판정: PASS_FLAG_OFF_APP_SELFTEST.** 이 판정은 두 레인 레거시 시작의 가져오기·편집·프리뷰 계획·내보내기·대기열·샌드박스 경로에 한한다.

**미검증으로 남는 것:**
- 여섯 레인 UI, 자막, Spectrum, 이미지, P1 켜짐, 그 밖의 `*-test.sh` 자체 검사.
- Release 동작(R3는 따로 충족).
- 전체 앱 회귀, P1/P2 수락, R-51 충족은 주장하지 않는다.

**검증 인프라 백로그(제안, 미승인 — 정본 `selftest.sh`의 결함, §0.40.2):**
1. guard 없는 `swift build`. 실패를 `|| true`가 가리고, 저장소 안 오래된 `otf-dev`로 조용히 대체될 수 있다.
2. 저장소 안 `.build`·`selftest-work`에 쓴다(외부 볼륨 정책과 어긋남).
3. 판정 뒤 run 폴더를 자동으로 지운다.
4. 시간 초과 때 앱을 남기고, 다른 OnTheFrame 실행을 확인하지 않는다.
5. 행 수·행 이름 목록을 확인하지 않는다(결과가 짧아도 판정이 통과할 수 있음).
6. 실행 인수·환경 검사가 없다.
7. README 102행의 `last-verify-result.json` 기록이 현재 상태와 맞지 않는다.

같은 결함 유형이 다른 `*-test.sh`에도 있는지는 조사하지 않았다.

**유지:** 알려진 화소·색 실패 4개, R-51/D-052 미충족, 수명 주기·자원 감사 항목, D-020과 내보내기 백로그, E4-d NO-GO, 공개 Spectrum Export 차단, P1/P2 수락 보류.

**다음(제안): P1/P2 수락 검토(문서 작업, 실행 없음).** §0.29의 수락 준비 표를 task 197–213 증거로 갱신한다.
- 차단 항목이던 "플래그 꺼짐 회귀"는 Engine(211, 제한된 판정)과 앱 자체 검사(213)로 일부 충족됐다. 나머지 자체 검사는 실행하지 않았다.
- Release 격리는 R2 로컬 검증 전용 통과, R3는 충족이다.
- 소유자가 판단할 항목: 드문 취소 NOT_EXERCISED, L-4, Reader 시간 범위 공백, 종료 뒤 활동·CIContext 해제와 `outstanding=1` 감사, 알려진 실패 4개와 R-51의 관계, 추가 자체 검사 범위.
- 이를 소유자 결정 목록으로 정리한다.

### 0.42 P1/P2 기술 수락 검토 (task 214, 2026-12-02) [검토·결정 대기]

**근거와 범위.** 근거는 **[관측]** 보존 증거와 **[가정]** 확인하지 않은 전제로 나눈다. 이번 작업은 조사와 문서 작성뿐이며, 실행·빌드·시험·앱 실행은 하지 않았다.

**결론 요약.** 이 절은 최종 P1/P2 수락을 선언하지 않는다. P1/P2 수락은 **PENDING**이다.

**증거 확인 [관측].**
- 후보 10/10이 일치하고 Git 상태는 기준 그대로다.
- 보존 manifest 14개를 다시 검증했다: T169, T171, T172, T176, T180, T190, T193, T194, T197, T198, T199, T200, T211, T213.
  - 불일치는 T199의 `.DS_Store` 하나뿐이다. 이미 기록된 Finder 메타데이터 문제다.

**task 213 검토.**
- **판정:** PASS_FLAG_OFF_APP_SELFTEST를 검증 범위 안에서 유효한 증거로 본다.
  - 앱 결과(62/62)와 verify 출력이 생긴 뒤에야 사고가 일어났다.
  - 사고 때 잘못 쓰인 파일은 증거 폴더 밖이었다.
  - 사후 점검은 절대 경로로 다시 해서 모두 OK였다.
- **사고:** 원본 fixture 폴더 1개, 저장소 루트 8개에 기록 파일이 잘못 쓰였다.
  - 삭제하지 않고 옮겨서 복구했다. fixture 25개는 해시가 그대로다.
  - 남은 흔적은 fixture 폴더의 디렉터리 mtime이다(내용 변화 없음).
  - 원본 폴더를 읽기 전용으로 다룬다는 원칙의 **절차 위반**이었다. 그래서 앞으로 실행기는 "절대 경로만 쓰고, 사후 점검도 스크립트로 한다"를 요건으로 둔다(제안, E 묶음).
- **수락 여부:** task 213의 수락은 소유자 결정 1번이다.

#### A. 갱신한 P1/P2 수락 표 (§0.29 A 대체, 과거 판정 보존)

분류 기호는 다음과 같다.
- **V** VERIFIED_WITHIN_SCOPE
- **I** INCOMPLETE
- **N** NOT_EXERCISED
- **B** BLOCKED
- **D** 소유자 승인이 있어야 하는 이월(DEFERRED)

| # | 요구사항 | 근거(이력 → 현재) | 분류 | 단계 |
| --- | --- | --- | --- | --- |
| A1 | Engine 적격성·거부·어댑터·명령 복사, 렌더 = Normalizer | 162, 164, 169: **62/62**. 211에서 P1 62/62 재통과 | V | P1 |
| A2 | 플래그 꺼짐이면 선택 작업 없음 | 단위 시험, 171 `legacyFlagDisabled` 14건 | V | P1 |
| A3 | 플래그 꺼짐 기존 시험 통과 | §0.29 NOT_VERIFIED → **211**: Engine 전체 684/684 실행, M 502+알려진 실패 4, 제한된 판정 / **213**: 앱 자체 검사 62/62 + export·timed 판정. 나머지 앱 자체 검사 약 40개는 미실행 | **V(범위) + I(나머지)** | P1 |
| A4 | 설치 경로·fallback | 171: P1 38건, SD601 `unsupportedPrimaries`, 혼합 fallback | V | P1 |
| A5 | 실행 중 편집·재생 | 166, 171 소유자 조작 | V(두 세션, 이 Mac) | P1 |
| A6 | 요청 수명·취소(관측된 경로) | 171: 11,673건 = 반환, 취소 373회 | V | P2 |
| A7 | 드문 취소(취소 중 수락, 재진입, provablyEntered, 늦은 수락·완료, 오래된 선택 폐기) | 장부 결정적 시험만 있음(보조 증거) | **N** | P2(§15 P2 기준 "늦은 완료 미반영" 포함) |
| A8 | 활성 P1 종료 | 172: 분리 시점 2,512건 반환 | V(분리 시점까지) | P2 |
| A9 | 분리 뒤 활동·해제, 189 `outstanding=1` | 관측할 수 없는 구간 | I → D(195 이월 승인) | P2 → 감사 |
| A10 | CIContext 해제와 L-4 비용 | 측정 없음 | I(해제) / **N(L-4)** | P2 기준(L-3·L-4 측정) |
| A11 | L-3 취소 정지 | 171: 최대 2.97 ms | V | P2 |
| A12 | SD709 anchor parity | 176, 180, 184, 189, 193 MATCH, 같은 해시 | V(SD709 한 장면, 추가 출력 부착) | P1 |
| A13 | mono09 직접 픽셀 parity | 190, 194: 8/8 MATCH, 출력 순서 CONSISTENT. **전체 판정 INCONCLUSIVE 보존** | V(anchor 없음) | P1 |
| A14 | mono09 Reader 시간 범위 | 조사 종료 | I(공백, 다시 열지 않음) | P1 한계 |
| A15 | Release 격리 | §0.29 NOT_VERIFIED → 197 Release 빌드(임시 한도), **198 R2_PASS_LOCAL_VERIFICATION_ONLY** | **V(로컬 검증 산출물)** | P1 |
| A16 | Release 제품 동작 | §0.29 NOT_VERIFIED → **199+200 R3 충족**(소유자 조작) | **V(로컬 산출물, 이 Mac)** | P1 |
| A17 | 화면 표시·overlay·Export parity | 범위 밖 | N | P4–P6 |
| A18 | 원본 충실도 R-51/D-052 | 확립되지 않음 | B(v1.0 관문, 미충족) | 제품 |
| A19 | E4-d 제품 수락, 공개 Spectrum Export | 제품 gate | B | P7 |
| A20 | 물리적 화면 표시 시각 | 관측 없음 | N | P4–P6(F1·A-010) |

**변화.** §0.29의 P1 차단 요소 세 개(A3·A15·A16)는 모두 **범위 안에서 충족**됐다. 다만 A3의 나머지 앱 자체 검사와 A15·A16의 배포 산출물은 해당하지 않는다.

**P1 기술 수락 판단에 필요한 것.** 남은 것은 차단 요소가 아니라 **소유자의 명시적 판단 항목**이다:
- A3에서 미실행 범위를 어떻게 다룰지
- A7
- A10의 L-4
- A14 표기

**P2.** §15 P2 기준 가운데 "늦은 완료 미반영(A7)"과 "L-4 측정(A10)"이 충족되지 않았다. 그래서 **P2 검증은 미완료**다.

#### B. 묶음별 평가

| 묶음 | 항목 | 분류 | 비고 |
| --- | --- | --- | --- |
| A 수명 주기 | 드문 취소 | N | 자연 재생에서 발생하지 않았다. 강제 재현에는 DEBUG 하네스 설계·실행 승인이 필요하다(§15 P2 "V3식 시나리오 확장") |
| | 189 `outstanding=1` | I → D | task 189 하네스 실행에서만 나왔다(INCOMPLETE_EVIDENCE). 원인 미확인 |
| | 분리 뒤 활동·종료 deinit | I → D | 172는 분리 시점까지만 관측했다 |
| | CIContext 수명·L-4 비용 | I / N | 편집마다 새로 만들어진다. 비용 측정은 P2 기준이다 |
| B 시간 | Reader 지속 시간 조사 | 종료(195) | 다시 열지 않는다 |
| | Reader 시간 범위 | I | 공백으로 보존한다 |
| | 물리적 화면 표시 | N | AVPlayerLayer 출력은 관측하지 않았다 |
| C 회귀 | 두 레인 레거시 앱 자체 검사 | V(213) | 가져오기·편집·내보내기·대기열·샌드박스 |
| | 여섯 레인·자막·Spectrum·이미지·기타 자체 검사 | N | P1 꺼짐 상태에서도 미실행이다. 213 이후 바뀐 앱 소스는 대부분 플래그 뒤 분기다[소스]. 그 밖의 경로가 바뀌지 않았다는 것은 [가정]이다 |
| | P1 켜짐 회귀 | N | §15 P3 정의(같은 묶음을 플래그 켬으로) |
| D 충실도 | 가장자리 실패 3개 | B(필수 해결) | 211 값이 그대로다 |
| | 표기 없는 SD 색(Y 14·Cb 8) | I(독립 기준·D6/D-041 대기) | |
| | R-51/D-052 | B(미충족) | 범주 8개 승인, 증거 0 |
| | E4-d·공개 Export | B | NO-GO, 차단 |
| E 인프라 | 213 사고 | 복구됨, 절차 위반 기록 | 재발 방지 요건(제안) |
| | 프레임워크 오류·fault 로그(213, 69줄) | 미분류 | 앱 subsystem은 0줄. 기준 로그가 없다 |
| | `selftest.sh` 결함 7개 | 백로그(제안) | §0.41 |
| | hard 한도 독립 강제 없음 | 감사 항목(197 발견) | 강제 방법 또는 문구 정정 중 소유자 결정 |

#### C. 소유자 결정 목록

| # | 결정 | 근거·한계 | 권고 | 근거 요약 |
| --- | --- | --- | --- | --- |
| 1 | task 213 수락과 사고 처리 | 62/62 + verify PASS, 사고는 결과 생성 뒤·증거 폴더 밖, 복구 완료 | **수락 + 재발 방지 요건 기록** | 판정 데이터가 오염되지 않았다 |
| 2 | A3 범위: 211+213으로 P1 "플래그 꺼짐 기존 시험"을 충족했다고 볼지 | 나머지 앱 자체 검사 미실행 | **조건부 충족**. 나머지는 P3 회귀(꺼짐/켬)에서 실행하는 조건 | 같은 묶음을 P3에서 두 번 돌리면 중복이 줄어든다 |
| 3 | A7 드문 취소 | 자연 재생 0회, 장부 시험만 있음 | **P1: 한계로 표기하고 수락. P2: 미완료 유지**(강제 재현 하네스는 별도 승인) | 설계상 필수 안전 장치(§0.2-11)라 면제하지 않는다 |
| 4 | A10 L-4 측정 | 측정 0 | **P2 미완료 유지.** P3 전 측정 1회(제안) | §15 P2 수락 기준이다 |
| 5 | A9·A10 해제·`outstanding=1` | 195에서 감사로 이월 | **이월 유지**. v1.0 메모리 감사 gate에 연결 | 이미 승인된 이월이다 |
| 6 | A14 Reader 시간 범위 공백 | 조사 종료 | **P1 수락 기록에 명시 한계로 표기** | 다시 열지 않는다 |
| 7 | P1 기술 수락 형태 | 아래 선택지 | **선택지 2** | — |
| 8 | P3 진입 조건 | §D | 아래 최소 선행 조건 승인 | — |
| 9 | 인프라 백로그 | `selftest.sh` 7개, hard 한도, 사고 재발 방지 | **백로그 등록만**(구현은 별도 승인) | 지금은 실행기 계약으로 피할 수 있다 |

#### 수락 선택지 [제안]

1. **P1·P2 모두 보류.** A7·L-4를 측정한 뒤 함께 판단한다.
   - 장점: 위험이 가장 낮다.
   - 단점: P3 진입이 늦어진다.
2. **(권고) P1 조건부 기술 수락 + P2 미완료 유지.**
   - P1은 A1–A6·A8·A11–A16의 범위 안 증거로 수락한다.
   - 한계 A3(나머지)·A7·A13 INCONCLUSIVE·A14를 수락 기록에 명시한다.
   - P2는 A7·L-4 때문에 열어 둔다.
   - P3 진입은 P2 완료 또는 아래 최소 선행 조건을 충족한 뒤로 한다.
3. **P1·P2 조건부 수락.** A7·L-4를 이월 항목으로 둔다.
   - 위험: §15 P2 기준을 사실상 면제하게 된다.
   - 생명주기 결함이 P4(overlay)·P5(Export) 뒤에 발견되면 비용이 커진다.
   - 권고하지 않는다.

**조건부 기술 수락의 위험.**
- 드문 취소 경로 결함은 실제 사용의 빠른 편집·seek에서 늦게 드러날 수 있다.
- item마다 CIContext를 만드는 비용(L-4)은 긴 편집 세션에서 메모리·지연 문제로 커질 수 있다.
- 두 레인 회귀만으로는 여섯 레인 제품 경로를 보증하지 못한다.
- 어떤 선택지도 E4-d, 공개 Export, R-51, 알려진 실패 4개를 바꾸지 않는다.

#### D. P3 최소 선행 조건 [제안]

1. **P1 기술 수락 결정(결정 7).** P1 코드를 커밋할지는 별도 결정이다. 지금은 커밋하지 않은 변경이다.
2. **P2 처리 결정.**
   - 권고: P3 전에 L-4 측정 1회(guarded DEBUG 앱 실행, 계측 켬, 편집 반복 중 item 생성 시간·RSS 기록).
   - 드문 취소는 하네스 설계 승인 뒤 측정하거나 명시적 이월 중에서 고른다.
3. **P3 회귀 계약 승인.**
   - Engine 전체: 211 계약.
   - 앱 자체 검사 묶음: §0.29 D 표. 213 방식의 외부 실행기를 쓰고 묶음마다 기대 행 수를 둔다.
   - 플래그 꺼짐/켬 두 번. 알려진 실패 4개는 예상 실패로 고정한다.
4. **실행기 요건.** 절대 경로, 증거 삭제 없음, 정본 `selftest.sh` 그대로 실행 금지(백로그가 해결되기 전까지).

P3는 시험만 하는 단계라 소스 변경이 없다. P3 진입은 P4 이후 또는 E4-d 진행을 뜻하지 않는다.

#### E. 가장 작은 다음 작업 [제안]

**task 215 — L-4 측정 설계(문서 작업만).**
- 기존 `-OTFPreviewDiagnostics` 계측으로 무엇을 잴 수 있는지 읽기 전용으로 확인한다. 대상: item 생성 시점과 RSS, 합성기 생성 수.
- CIContext 생성 비용을 계측 없이 잴 수 있는지 판단한다.
- 실행 1회 계약과 판정 기준(기록만 남길지, 기준값을 둘지)을 제안한다.
- 소스 변경이 필요하다는 결론이 나오면 그 사실만 보고한다.

이 작업은 결정 2·4를 판단할 근거가 된다. 결정 7(선택지 2)은 이 작업과 독립적으로 내릴 수 있다.

**유지:** D-020 변경 없음, E4-d NO-GO, 공개 Spectrum Export 차단, P1/P2 수락 PENDING, R-51/D-052 미충족, 알려진 화소·색 실패 4개, 수명 주기·자원 감사 항목.

### 0.43 P1 조건부 기술 수락과 L-4 측정 설계 (task 215, 2026-12-02) [결정 기록 · 측정 설계 제안]

**근거 표기**
- **[결정]** 소유자 승인(2026-12-02)
- **[소스]** 읽기 전용 소스 확인
- **[이력]** 보존 증거
- **[제안]** 아직 승인되지 않은 절차
- **[가정]** 확인하지 않은 전제

이번 작업은 조사와 문서 작성만이다. 구현, 빌드, 타입 검사, 시험, 앱 실행은 하지 않았다.

#### A. 소유자 결정 [결정]

**단계 상태**
- **P1: CONDITIONALLY_ACCEPTED_TECHNICAL**
- **P2: INCOMPLETE**
- **P3: NOT_STARTED**

**task 213 수락**
- task 213을 두 레인 레거시 범위 안에서 수락한다(PASS_FLAG_OFF_APP_SELFTEST).
- 사고 기록, 복구 기록, 재발 방지 요건을 보존한다.

**P1 수락에 붙는 명시 한계**
- **A3:** 나머지 앱 회귀는 P3로 미룬다. P3에서 플래그 꺼짐과 켜짐을 모두 실행한다.
- **A7:** 드문 취소 시나리오는 NOT_EXERCISED다.
- **A13:** mono09 직접 픽셀 비교는 8/8 일치했지만, 전체 판정은 INCONCLUSIVE다.
- **A14:** Reader 시간 범위는 UNRESOLVED다.
- 물리적 화면 표시는 미검증이다.

**조건부 수락이 허용하지 않는 것**
- 제품에서 P1 활성화(P1은 계속 DEBUG 실행 인수로만 켜진다)
- 공개 Export
- Release 배포
- 최종 제품 수락
- P1 코드 커밋(이것은 별도 결정이다)

과거 판정은 바꾸지 않는다.

**P2 남은 요건**
- A7(드문 취소, §15 P2 기준인 "늦은 완료 미반영" 포함)과 L-4(측정)가 남아 있다.
- 이 둘은 면제하지 않았다.

**감사 이월(task 195 승인, 유지)**
- 분리 뒤 활동
- 종료 시 합성기 해제
- task 189 `outstanding=1`
- 독립적인 CIContext 수명 확인

이 항목들은 v1.0 필수 수명 주기·메모리 감사 gate(DECISIONS.md "v1.0 메모리 누수·긴 길이 안정성 점검", Instruments)에 연결한다. 이월은 검증도 면제도 아니다.

#### B. 기존 L-4 계약 [소스·이력]

**L-4 원문 (§8)**
> CIContext 생성 비용. 편집마다 새 item이 생기므로 normalizer와 CIContext도 매번 새로 만들어진다. 비용과 메모리는 P2에서 측정한다. 인스턴스 사이 공유는 L-1의 격리 원칙과 충돌하므로, 측정 전에는 도입하지 않는다.

**관련 기준**
- **§15 P2 수락 기준:** "L-3·L-4 측정".
- **§18:** 재생 중 RSS, 편집 직후 item 교체 시간, L-3·L-4를 측정한다.
- **§19:** CPU·GPU·메모리 비용은 측정되지 않았다(L-4).

**수치 기준:** 정해진 것이 없다. 따라서 L-4의 수락 조건은 "비용(시간)과 메모리를 측정해 기록하는 것"이다. 측정 결과는 "인스턴스 공유가 필요한가"라는 소유자 판단의 근거로 쓴다. 이 절은 수치 기준을 새로 만들지 않는다.

#### C. 기존 계측으로 측정할 수 있는 것 [소스]

`-OTFPreviewDiagnostics`가 켜졌을 때 기존 코드가 남기는 기록은 다음과 같다.

- **`SharedFramePreviewCompositor.init`**
  - `compositor created id t=` 로그를 남긴다.
  - 시각은 `DispatchTime.now().uptimeNanoseconds`(단조 시계)다.
- **`compose()`**
  - 첫 요청에서 `SourceColorNormalizer()`를 지연 생성한다. CIContext는 이 생성자 안에서 만들어진다.
  - 생성이 **끝난 뒤의** 시각만 `diagNormalizerCreatedAt`에 남긴다. 시작 시각은 없다.
- **분리·해제 시점**
  - `compositor detached(reason)`·`released` 줄에 생성 시각, normalizer 생성 시각(또는 "never created"), 장부 카운터를 남긴다.
  - 렌더 시간은 남기지 않는다.
- **`ProjectStore`**
  - `installed item=… t=`(설치 직후)와 `item detach reason=… t=`(교체 직전)를 남긴다.
  - 재구성 **시작** 시각과 P1 선택 소요 시간은 남기지 않는다.
- **RSS**
  - 앱 안에는 RSS 측정이 없다.
  - 외부 실행기의 0.5초 `ps` 표본만 있다(프로세스 트리 RSS).

| 측정 대상 | 기존 계측으로 | 비고 |
| --- | --- | --- |
| CIContext 초기화 지연(직접) | **불가** | 생성 앞뒤를 재는 경계가 없다 |
| normalizer 생성 지연(직접) | **불가** | 끝 시각만 있다 |
| 첫 렌더·지연 초기화(Core Image·Metal 첫 사용) | **불가** | 렌더 시간을 기록하지 않는다 |
| 합성기·normalizer 생성 수 | **가능** | created 줄 수, released 줄의 normalizer created/never |
| item 생성·교체 시각 | **부분** | 설치 시각과 분리 시각만 있다. 재구성 시작부터 설치까지는 잴 수 없다 |
| 생성 전후 프로세스 RSS | **부분** | 0.5초 표본이라 생성 순간을 분리해 볼 수 없다 |
| 반복 교체 때의 자원 추세 | **부분** | 표본 RSS 추세와 생성·해제 수의 일치 여부 |
| GPU·IOSurface 메모리 | **불가** | RSS에 다 잡히지 않는다 [가정] |

**과거 관측 [이력, 이번에 읽기 전용으로 재분석]**
- 대상: task 171 세션 B(P1 켬, 소유자 조작 1089초).
- 합성기 38개 모두 생성됐고, 38개 모두 normalizer가 만들어졌다.
- 합성기 생성부터 normalizer 생성 완료까지의 간격: 최소 9.1 ms, 중앙값 22.4 ms, 최대 62.2 ms.
  - 이 간격에는 첫 요청이 올 때까지의 대기, 첫 요청의 접근자 처리, `SourceColorNormalizer()`(CIContext와 색 공간 생성)가 모두 섞여 있다.
  - 그래서 **CIContext 비용의 증거가 아니다.**
- 프로세스 트리 RSS는 125–216 MiB 범위였다(0.5초 표본).
- 진단 id는 주소에서 만들어서 재사용될 수 있다. 세션 B에서 6개 id가 중복됐다. 따라서 분석할 때는 id가 아니라 줄 순서로 짝을 지어야 한다.

**결론:** 기존 계측만으로는 L-4의 "비용"을 따로 떼어 낼 수 없다. 메모리는 프로세스 수준에서 대략적으로만 볼 수 있다.

#### D. 필요한 최소 추가 DEBUG 계측 [제안, 구현 안 함]

모든 추가 계측은 `#if DEBUG` 안에 두고 `SharedFramePreviewDiagnostics.isEnabled`일 때만 동작한다. Release와 플래그 꺼짐 동작은 바뀌지 않는다.

**필수**
- **D1: normalizer 생성 경계.**
  - `compose()`에서 `SourceColorNormalizer()` 호출 바로 앞뒤의 시각을 잰다.
  - 그 소요 시간을 합성기 요약에 넣는다.
- **D2: 렌더 시간.**
  - 합성기마다 첫 렌더와 두 번째 렌더의 소요 시간(`normalizer.render` 앞뒤)을 잰다.
  - 이후 렌더는 최대·합계·횟수로 요약한다.
  - 첫 렌더와 이후 렌더를 비교하면 지연 초기화 비용을 따로 볼 수 있다.
- **D3: CIContext 생성 자체.**
  - `SourceColorNormalizer.init` 안의 `CIContext(options:)` 앞뒤를 잰다.
  - DEBUG 전용 정적 기록 또는 반환값으로 D1 요약에 넣는다.
  - Engine 파일 1곳을 바꿔야 한다.

**선택**
- **D4:** `ProjectStore` 재구성 시작 시각을 남긴다. 그러면 item 교체 지연을 계획부터 설치까지 집계할 수 있다.
- **D5:** 합성기 생성 시점과 normalizer 생성 직후에 프로세스 `phys_footprint`(task_info)를 기록한다. 이렇게 하면 RSS 표본의 0.5초 한계를 보완한다.

**규모와 위험 [가정]**
- 예상 규모는 Engine 2개 파일(약 15–30행)이다. D4·D5를 넣으면 더 늘어난다.
- 바꾸면 새 guarded DEBUG 빌드가 필요하다.
  - T192 빌드는 컴파일러 RSS가 최대 1232 MiB였다(한도 1280 MiB, 여유가 작다).
  - 저장공간은 약 0.37 GiB가 더 든다.
- 렌더 경로에 시계 호출이 추가되는 관찰자 효과가 생긴다. 다만 진단이 켜졌을 때만이다.

#### E. 측정 절차 [제안]

**선택지**
- **M1(빌드 없음): T192 앱 재사용**
  - 기존 진단만 쓴다.
  - 얻을 수 있는 것: 합성기·normalizer 수, 설치·분리 간격, 표본 RSS 추세.
  - **L-4를 충족하지 못한다**(직접 비용이 없다). 기록용 예비 측정일 뿐이다.
- **M2(권고): D1–D3을 구현하고 guarded DEBUG 빌드 1회 뒤, 격리 세션 1회**
  - M1의 관측을 모두 포함하면서 직접 비용까지 잰다.

**M2 세션 계약**

*산출물과 입력*
- **앱:** 새 guarded DEBUG 빌드. task 192와 같은 명령에 새 ID를 쓴다. 실행 전에 소스 지문과 바이너리 해시를 연결해 기록한다.
- **fixture(격리 사본, 읽기 전용 원본):** T171 사본을 쓴다.
  - `SD709.mp4`(`5f82fe02…`, P1 적격)
  - `SD601.mp4`(`af41d4d7…`, P1 부적격. 같은 세션 안의 기존 경로 대조군)
  - 선택: `09-monochrome.mp4`(`794f2c1d…`)

*실행 인수*
- 사용: `-OTFLayoutReset -OTFLayoutSuite dev.ontheframe.test.l4-<ID> -OTFProductionPreviewP1 -OTFPreviewDiagnostics`
- 금지: `-OTFEnableImageImport`, 증명·parity·합성기 실험 인수, stack 표본 수집. 표본 수집은 task 166에서 오디오 끊김이 의심된 원인이다.

*측정 경계와 시계*
- 시계는 `DispatchTime` uptime 나노초(단조 시계)다.
- 직접 비용은 D3(CIContext), D1(normalizer), D2(첫 렌더와 두 번째 렌더)로 잰다.
- 집계 값은 따로 보고하며, 직접 비용과 섞지 않는다.
  - 설치 간격
  - 합성기 생성 → normalizer 생성 간격

*초기화 구분*
- **콜드:** 프로세스에서 첫 번째 합성기. 이것을 따로 기록한다.
- **반복:** 두 번째 이후 합성기. 분포(최소, 중앙값, 최대)로 기록한다.
- 렌더도 합성기마다 첫 렌더와 이후 렌더를 구분한다.

*조작(소유자, 고정 대본)*
1. SD709 프로젝트를 정지 상태로 두고 편집과 Undo를 10번 반복한다.
2. 재생 중에 같은 조작을 10번 반복한다.
3. SD601 클립에서 5번 반복한다(대조군, P1 합성기 없음).
4. 정상 종료한다(Don't Save).

조작마다 item 교체가 한 번 일어난다. 대본 횟수는 기록용이며 기준값이 아니다.

*필수 관측*
- 합성기마다: 생성 시각, D1·D2·D3, 해제 시각
- 생성 수 = 해제 수(종료 때 분리 포함)
- normalizer 생성 수와 P1 설치 수의 일치
- 설치 기록과 경로(SD709 `sharedFrameP1`, SD601 `legacyIneligible`)
- RSS 시계열(0.5초)과 반복에 따른 추세
- 이상 징후 0
- 종료 기록

*판정*
- **L-4_MEASURED_RECORD:** 위 관측이 모두 있고, 수가 일치하고, guard 중지가 없을 때다. 수치 기준은 없다.
- **INCOMPLETE:** 관측이 하나라도 빠졌을 때다.
- 결과의 해석은 소유자가 정한다. 비용이 공유 도입을 정당화하는지, 그대로 두는지를 판단한다.

*자원 guard*
- 정본 값: 앱 트리 RSS 2.7/3 GiB, memory pressure, 관리 저장공간 39.25 GiB
- 세션 상한 1200초
- 마감 뒤에는 검증한 PID만 TERM, 그다음 KILL한다
- 재시도하지 않는다
- 증가 예상: 기록 수 MiB와 빌드 약 0.37 GiB

*증거*
- `Results/<ID>/`에 `app-log.txt`(log stream, 실행 전부터 종료 1초 뒤까지), `rss-samples.txt`, `launch-command.txt`, 신원·argv 기록을 둔다.
- 분석 스크립트와 결과표를 둔다.
- `manifest.sha256`을 만든다. 자기 자신과 `.DS_Store`는 빼고, 절대 경로 실행기로 만든다.

*한계*
- 시계 호출과 로깅이 관찰자 효과를 낸다.
- GPU·IOSurface 메모리는 RSS에서 일부만 보인다.
- RSS는 0.5초 표본이다(D5가 없으면).
- 이 Mac 한 대, SD709 한 장면에서의 결과다.
- 소유자 조작 속도가 결과에 영향을 준다.
- Instruments 수준의 할당 추적은 v1.0 메모리 감사로 미룬다.
- 측정 결과가 L-1 격리 원칙이나 설계를 바꾸지 않는다.

**바이너리 재사용 가능성**
- T192 앱(`20d60ee7…`/`2c1eb886…`, 이번에 해시 재확인)에는 기존 진단 문자열이 들어 있다(`normalizer/CIContext`, `compositor created`, `installed item=` 확인).
- 그래서 M1에는 재사용할 수 있다.
- M2에는 D1–D3이 없으므로 새 빌드가 필요하다.

#### F. P3 선행 조건 계약 [결정]

**선행 조건**
- P1 조건부 기술 수락(완료)
- **P3 실행 전 L-4 측정**
- 남은 P2 요건(A7, L-4 결과의 해석)의 명시적 처리 결정
- 승인된 플래그 꺼짐/켬 회귀 계약
- 실행 전 별도 소유자 승인

**Engine 회귀:** task 211의 제한된 Engine 회귀 계약을 그대로 쓴다. `OTF_*` 5개, 실행마다 새 빈 폴더를 쓰고, 알려진 실패 4개와 2.25× 기록 예외를 둔다.

**앱 자체 검사 요건**
- 검증된 외부 저장소 격리 실행기
- 묶음마다 명시적인 기대 목록(행 수와 이름)
- 산출물·fixture 무결성
- 절대 경로만 사용, 증거 보존
- guard 없는 빌드와 오래된 실행 파일로의 대체 금지

**알려진 실패 4개의 처리**
- 4개는 계속 보이게 둔다.
- `XCTExpectFailure`, 예상 실패 표식, 단언 억제, 제외, 허용 오차 완화를 **추가하지 않는다**.
- 알려진 실패 구분은 보고 단계에서만 한다.

#### G. 검증 인프라 백로그 [결정: 등록만, 구현 안 함]

- **G1:** task 213 작업 폴더 사고 재발 방지. 실행기와 사후 점검은 스크립트로 하고 절대 경로만 쓴다. `eval`·`cd` 조합을 금지한다.
- **G2:** 정본 `selftest.sh` 결함 7개(§0.41).
- **G3:** 분류하지 않은 프레임워크 오류·fault 로그(213에서 69줄). 기준 로그를 수집하고 분류할 방법이 필요하다.
- **G4:** 컴파일러 hard 한도를 따로 강제하는 장치가 없다는 문서와의 불일치(task 197 발견).

다음 백로그는 그대로 유지한다: 내보내기 범위 UX·성능 백로그(§0.34), 재생 헤드 자동 스크롤(제안).

#### H. 가장 작은 다음 작업 [제안]

**task 216 — L-4 DEBUG 계측 D1–D3 구현(소스만, 컴파일 없음)**
- 범위: `SharedFramePreview.swift`, `SourceColorNormalizer.swift`. DEBUG·진단이 켜졌을 때만 동작한다.
- 소스 검사와 `git diff --check`를 한다.
- 그 뒤 순서는 다음과 같다. 각 단계마다 별도 승인이 필요하다.
  - task 217: guarded DEBUG 빌드 1회
  - task 218: M2 격리 세션 1회(소유자 조작)

**필요한 승인**
- 소스 변경 승인(DEBUG 계측)
- D4·D5 포함 여부
- M1 예비 측정을 할지(권고하지 않음. 비용 근거가 되지 못한다)

**유지:** P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, D-020 변경 없음, E4-d NO-GO, 공개 Spectrum Export 차단, R-51/D-052 미충족, 알려진 실패 4개, 수명 주기·자원 감사 항목. 면제한 수락 기준은 없다.

### 0.44 L-4 DEBUG 계측 구현 (task 216, 2026-12-06) [구현 · 미컴파일 · 미실행]

**근거 표기**
- **[승인]** 소유자 승인(2026-12-06): §0.43 M2 계측 D1–D5 구현, 소스와 문서만
- **[소스]** 이번에 바꾼 소스와 읽기 전용 확인
- **[정적]** 컴파일 없이 한 검사
- **[가정]** 확인하지 않은 전제
- **[제안]** 승인되지 않은 다음 절차

**컴파일, 타입 검사, 빌드, 시험, 앱 실행, fixture 생성, 저장공간 정리, guard 변경, 스테이징, 커밋, push는 하지 않았다.** 아래 코드는 컴파일된 적이 없다.

#### A. 사전 확인 [소스]

- 저장소 루트, 브랜치 `feature/spectrum-effects`, HEAD `f5b42093ba4c3e2ef3c8f661d9d0b10b07c72373`(기대값과 일치).
- 작업 트리는 기준과 같았다(수정 12개, untracked 4개 = `.claude/settings.json`과 P1 후보 3개).
- 후보 10개가 T211 `candidate.sha256`과 10/10 일치했다. 추적 Swift 327개가 T211 `source-snapshot.sha256`과 불일치 0이었다.
- `SourceColorNormalizer.swift`는 변경 전 HEAD와 같았다(`e566f16f…`).

#### B. 바뀐 파일과 해시 [소스]

| 파일 | 변경 전 SHA-256 | 변경 후 SHA-256 | 행 | 변경 |
| --- | --- | --- | --- | --- |
| `E/SharedFramePreview.swift`(untracked 후보) | `e1fa5a085ce81410b25c8f2d85a2e1c2a61ca891ccd2a73325c64f949009a4e0` | `9a1da6d04390999ca769a5f45766ece23e3ff85819ef468a088371a4ca4fa7f1` | 841 → 1000 | +161 / −2 |
| `E/SourceColorNormalizer.swift`(추적) | `e566f16f3f033c5a2fbb8b02db0267a296972c025d33e2f5699b53b5bbda2bb2` | `daca8afde6d278577ee22fedb977b91465fabd6b39415c32bafa79fb7d877aa6` | 175 → 187 | +12 / −0 |
| `app/OnTheFrame/ProjectStore.swift`(추적, 기존 소유자 변경 위) | `52c6a21c09ef13db78823fad251ff123bd5124a3308d2281233ed887951c2845` | `14591bd16efce3da87e513d35b0acabad07f7665d9446472f9f1f588c8039648` | 4053 → 4073 | +20 / −0 |

- `E/SharedFramePreview.swift`의 −2는 기존 DEBUG 줄 두 개를 바꾼 것이다.
  - `diagnosticsLog`의 잠금 구간에서 비용 기록도 함께 읽는다.
  - normalizer 생성 완료 시각을 지역 상수에 받아 `diagNormalizerCreatedAt`과 D1 끝 시각에 같은 값으로 쓴다. 기록되는 의미(생성 직후 시각)는 같다.
- 나머지 후보 7개(`OnTheFrameApp.swift`, `P1PreviewReaderParity.swift`, Engine 시험 5개)와 시험 기대값·허용 오차·실패 보고 계약은 바꾸지 않았다. `XCTExpectFailure`는 추가하지 않았다.

#### C. D1–D5 구현 상태 [소스]

| 항목 | 상태 | 위치 | 경계 |
| --- | --- | --- | --- |
| D1 normalizer 생성 | **구현** | `SharedFramePreviewCompositor.compose` | `try SourceColorNormalizer()` 호출 바로 앞 → 반환 직후. 던지면 `defer`가 실행되는 시각이 끝이다(실패 시도로 기록) |
| D2 렌더 | **구현** | 같은 곳 | `normalizer.render(layers:into:)` 호출 바로 앞 → 반환 직후(던지면 `defer` 시각, `ok=false`). 합성기마다 첫 번째·두 번째 호출을 따로, 그 뒤는 개수·최소·최대·합계 |
| D3 CIContext 초기화 | **구현** | `SourceColorNormalizer.init` | `CIContext(options:)` 초기화 호출 하나의 앞뒤. D1 안에 들어 있다 |
| D4 item 재구성 | **구현** | `ProjectStore` 재구성 경로 | 재구성 결정(`Task` 생성 직전) → 계획 반환 → P1 선택 반환 → `replaceCurrentItem` 직후 |
| D5 물리 footprint | **구현** | `SharedFramePreviewDiagnostics.physicalFootprint()` | `task_info(TASK_VM_INFO)`의 `phys_footprint`, 바이트 |

D4·D5는 넓은 구조 변경 없이 넣을 수 있었으므로 빼지 않았다.

#### D. 측정 경계와 단위 [소스]

**시계와 단위**
- 시계는 모두 기존 `SharedFramePreviewDiagnostics.now()`(`DispatchTime` uptime 나노초, 단조)다. 시간 값은 모두 나노초 정수(`…Ns`, `…T`)다.
- 메모리 값은 모두 바이트 정수다(`footprintBytes`).
- 시간 차는 같은 시계의 두 값의 차(`&-`)다.

**D1 normalizer 생성**
- `normalizerInitNs`에는 D3(CIContext 초기화), 작업 색 공간과 BT.709 대상 색 공간 생성, D3 계측용 시계 호출 두 번이 들어 있다.
- 첫 요청의 대기, 접근자 처리, provenance 검사, 출력 버퍼 할당은 들어 있지 않다. task 215 §C의 "합성기 생성 → normalizer 생성" 간격과 다르다.
- 기록·로그·footprint 수집은 끝 시각 뒤 `defer`에서 한다(구간 밖).
- 생성이 성공한 시도의 값만 `normalizerInitNs`에 남는다. 실패 시도는 개수로 센다.

**D2 렌더**
- `renderNs`는 `SourceColorNormalizer.render` 호출 하나다. 여기에는 Core Image 그래프 구성과 `CIContext.render(_:to:bounds:colorSpace:)`가 들어 있다.
- provenance 검사, 출력 버퍼 할당(`newPixelBuffer`), 세대 재검사, 완료 호출은 들어 있지 않다.
- 첫 번째 렌더에는 Core Image가 미뤄 둔 장치·파이프라인 준비가 들어 있을 수 있다. 그래서 첫 번째와 두 번째를 비교하면 지연 초기화 비용을 짐작할 수 있다. 이것은 추론이며, 어느 비용이 어디서 생기는지 분리해 증명하지는 않는다 [가정].
- `CIContext.render`가 GPU 작업 완료까지 기다리고 반환하는지는 확인하지 않았다 [가정]. 기다리지 않는다면 `renderNs`는 제출 비용만 잰다.
- 렌더된 뒤 세대 재검사에서 취소된 요청(결과 버림)과 실패한 호출도 시간을 재서 센다.

**D3 CIContext 초기화**
- `ciContextInitNs`는 `CIContext(options:)` 초기화 호출만이다.
- **CIContext 전체 수명 비용이 아니다.** 지연된 장치 준비(첫 렌더 안), 캐시·중간 버퍼, 해제 비용은 들어 있지 않다.
- 값은 `SourceColorNormalizer`의 DEBUG 전용 저장 속성 `diagContextInitNanos`로 전달된다. 진단이 꺼져 있으면 nil이다.
- DEBUG S1 합성기(`SourceNormalizedComposition.swift`)와 하네스도 같은 생성자를 쓴다. 진단이 켜져 있으면 그쪽에서도 값이 계산되지만 아무도 읽거나 기록하지 않는다.

**D4 item 재구성**
- 시작: 덮어쓰기 전용 빠른 경로(overlay-only)를 지난 뒤, 재구성 `Task`를 만들기 직전(main actor).
- `planNs`: 시작 → `CompositionPlanner.plan` 반환.
- `selectNs`: 계획 반환 → `SharedFramePreview.select` 반환. P1 플래그가 꺼졌거나 영상이 없으면 `none`이다.
- `startToInstallNs`: 시작 → `player.replaceCurrentItem(with:)` 반환 직후.
- 이 구간에는 다음이 섞여 있다: main actor 대기, DEBUG 시험 지연 훅(일반 실행에서는 없음), 이전 item의 분리 진단(기존 task 167 로그 + 이번 L-4 요약, footprint 수집 1회 포함).
- **설치된 재구성만 기록한다.** 오래된 결과로 버려진 재구성과 실패한 재구성은 기록하지 않는다. 기존 기록은 그대로 남는다(P1 선택 단계의 `stale P1 selection dropped` 진단 줄).
- 설치 뒤 seek 완료와 첫 프레임 표시는 들어 있지 않다.

**D5 물리 footprint**
- 수집 시점은 다음 여섯 종류다(분리와 해제는 각각 요약을 남긴다).
  - 합성기 생성
  - normalizer 생성 성공 직후
  - 첫 렌더 직후
  - 합성기 분리·해제 요약
  - 재구성 시작 직전
  - 재구성 설치 직후
- 모두 시간 구간의 끝 뒤나 시작 전에 수집한다. D4의 설치 쪽 footprint는 `installedT` 뒤다.
- 실패 처리: 커널 호출 실패는 `unavailable(kr=<kern_return_t>)`다. 응답 크기가 `phys_footprint`를 담기에 짧으면 `unavailable(count=<n>)`이다. 예외나 trap은 없다.
- **프로세스 전체 값이다.** 합성기, CIContext, GPU 할당 어느 하나의 몫으로 돌릴 수 없다. GPU·IOSurface 메모리는 일부만 반영될 수 있다 [가정]. 연속 표본 수집은 없다. 외부 0.5초 RSS 표본은 그대로 별도 증거다.

#### E. 진단 이벤트 형식 [소스]

모든 새 줄은 기존 로거(subsystem `dev.ontheframe.app`, category `p1`, `info`, 모든 값 `.public`)로 쓰고 `l4 `로 시작한다. 기존 task 167·169 줄(`compositor created`, `compositor <stage>`, `event[i]`, `installed item=`, `item detach`, `detach compositor=`)의 형식과 의미는 바꾸지 않았다.

| 줄 | 시점·스레드 | 필드 |
| --- | --- | --- |
| `l4 compositor created` | 합성기 `init`, 기존 `compositor created` 바로 뒤(AVFoundation 스레드) | `seq id createdAt footprintBytes` |
| `l4 normalizer` | 생성 시도마다(최대 4번까지 줄로, 그 뒤는 개수만), 합성기 큐 | `seq id attempt ok startT endT normalizerInitNs ciContextInitNs footprintBytes` |
| `l4 render` | 합성기마다 첫 번째·두 번째 렌더 호출 뒤에만, 합성기 큐 | `seq id index(1·2) ok startT endT renderNs footprintBytes`(두 번째는 `none`) |
| `l4 compositor summary` | 기존 `compositor detached(…)`·`released` 줄과 그 `event[i]` 줄 바로 뒤 | `stage seq id createdAt t normalizerInitNs ciContextInitNs normalizerInitAttempts normalizerInitFailures renderCalls renderFailures firstRenderNs secondRenderNs laterRenders[count,minNs,maxNs,totalNs] footprintBytes[created,afterNormalizerInit,afterFirstRender,now]` |
| `l4 rebuild installed` | 설치된 재구성마다, 기존 `installed item=` 바로 뒤(main) | `generation item path startT plannedT selectedT installedT planNs selectNs startToInstallNs footprintBytes[start,installed]` |

값이 없으면 `none`이다. `laterRenders`의 합계는 개수와 함께 읽는다. 렌더 수가 2 이하이면 최소·최대는 `none`이다.

**상관 관계**
- **`seq`(새 필드):** 진단이 켜졌을 때 합성기마다 받는 프로세스 고유 순번이다(1부터, `OSAllocatedUnfairLock`). task 171 B에서 관측된 주소 기반 `id` 재사용 문제를 해결한다. 객체 식별(`ObjectIdentifier`)이나 제품 동작은 바꾸지 않는다.
- **기존 줄과의 짝:** `l4 compositor created`는 같은 `id`와 기존 줄의 `t`와 같은 값인 `createdAt`을 가진다. 분리·해제 요약도 `createdAt`을 가진다. 그래서 `(id, createdAt)`과 `seq`로 짝을 짓는다. 줄 순서에 기대지 않는다.
- **item 쪽:** `generation`이 저장소 안에서 단조 증가한다. `item` 16진수는 주소 기반이라 재사용될 수 있다. `item detach` 줄에는 세대가 없으므로 그 줄과 합성기 요약의 짝은 여전히 줄 순서(분리 줄 바로 뒤의 합성기 줄)로 짓는다. 합성기가 어느 item에 속하는지는 이번에도 직접 기록하지 않는다(합성기는 item을 모른다).

#### F. DEBUG·플래그 꺼짐 격리 [정적]

- 새 코드는 모두 `#if DEBUG` 안에 있다. Release 컴파일에서 `compose`, `SourceColorNormalizer.init`, 재구성 경로는 변경 전과 같은 문장이다.
  - 추가된 줄 193개 각각이 `#if DEBUG` 영역 안에 있음을 스크립트로 확인했다. 결과는 `SharedFramePreview.swift` 161/161, `SourceColorNormalizer.swift` 12/12, `ProjectStore.swift` 20/20이다. `#if`/`#endif` 수는 세 파일 모두 같다.
- **진단이 꺼진 DEBUG:**
  - 모든 새 작업이 기존 상수 `SharedFramePreviewDiagnostics.isEnabled`(실행 인수 `-OTFPreviewDiagnostics`) 검사 뒤에만 실행된다. 시계, `task_info`, 잠금, 로그, 순번이 모두 그렇다.
  - 남는 것은 상수 비교, 크기가 고정된 빈 기록 구조체 하나(합성기마다), nil 저장 속성 하나(normalizer마다)다.
  - Engine 시험 프로세스에는 이 인수가 없으므로 시험 경로도 같다 [가정: 시험 실행으로 확인하지 않음].
- P1 활성화(`-OTFProductionPreviewP1`, `-OTFSharedPlaybackProof` 배제), 적격성, `resolve`·`deliver`·장부, 렌더 수식, CIContext 옵션, 인스턴스 사이 비공유는 바뀌지 않았다. 새 활성화 경로는 없다.

#### G. 스레드 안전과 관찰자 효과 [소스·정적]

**동기화**
- 비용 기록(`diagCost`)은 합성기의 기존 `NSLock`으로 보호한다. 쓰기는 합성기 큐에서 하고, 읽기는 분리(main)와 해제 때 한다.
- 이 잠금은 이미 `compose`에서 요청마다 `renderContext`를 읽을 때 잡는다. 진단이 켜졌을 때만 렌더마다 한 번 더 잡고, 첫 렌더에는 두 번 더 잡는다. 잡는 구간은 정수 갱신뿐이며, 렌더·완료 호출·로그 중에는 잡지 않는다.
- 장부의 `NSCondition`과 동시에 잡지 않는다(`diagnosticsLog`는 장부 보고를 먼저 읽고 놓은 뒤 이 잠금을 잡는다).
- 순번은 합성기 생성 때 한 번 쓰는 별도 `OSAllocatedUnfairLock`이다.
- 재구성 쪽은 main actor 안의 지역 상수뿐이다. 새 `await`가 없으므로 취소·세대 검사·교체 순서가 같다.
- 렌더 결과, 완료 호출 순서, 취소 경로는 바뀌지 않는다. `defer`는 결과 값을 바꾸지 않고, 오류는 그대로 바깥 `catch`로 간다.

**한도**
- 기록은 고정 크기 스칼라뿐이다. 프레임별 저장은 없다.
- 줄 수는 합성기마다 상수 개다: 생성 1, normalizer 최대 4, 렌더 2, 단계 요약마다 1. 재구성마다 1줄이다.

**관찰자 효과(진단이 켜졌을 때만)**
- 렌더마다 시계 2회와 잠금 1회가 더해진다.
- 첫 두 렌더는 완료 전에 로그 1줄(첫 번째는 `task_info` 1회도)이 더해져 첫 프레임 전달이 그만큼 늦어진다.
- normalizer 생성 직후 `task_info`와 로그 1줄이 첫 렌더 앞에 더해진다.
- D4 구간에는 이전 item 분리 진단(이번 요약과 `task_info` 포함)이 들어 있다.
- `task_info` 자체 비용은 재지 않았다 [가정: 마이크로초 단위].

#### H. 정적 검증 결과 [정적]

- **역적용 대조**
  - 이번 편집을 스크립트로 되돌린 사본의 SHA-256이 변경 전 값과 정확히 같았다. `SharedFramePreview.swift`는 `e1fa5a08…`, `ProjectStore.swift`는 `52c6a21c…`다.
  - `SourceColorNormalizer.swift`는 HEAD와 diff로 대조했다.
  - 따라서 의도한 편집 밖의 변경은 없다.
- **괄호 균형:** 추가 줄의 `(`/`)`와 `{`/`}`가 균형이다. `ProjectStore.swift`와 `SharedFramePreview.swift` 전체의 `(`/`)` 차이 2는 변경 전에도 있던 것이다(문자열 리터럴 안).
- `git diff --check`: 출력 없음, 종료 0.
- 컴파일러 검사는 하지 않았다. 다음은 **컴파일 위험 [가정]**이며 task 217에서 드러난다.
  1. `mach_task_self_`(C 전역 변수) 참조가 `-strict-concurrency=complete`·Swift 5 모드에서 동시성 **경고**를 낼 수 있다. 이것은 DEBUG에 새로 생기는 경고다. 오류는 아니다.
  2. `OSAllocatedUnfairLock.withLock`의 `@Sendable` 클로저 추론
  3. `MemoryLayout<task_vm_info_data_t>.offset(of: \.phys_footprint)`의 키 경로 추론
  4. `defer` 안에서 DEBUG 지역 변수 참조
  5. `Logger` 보간 타입(UInt64·Int·Bool·String)

#### I. 남은 위험과 미검증 [가정]

- 컴파일, 경고 수, 바이너리 포함 여부, 런타임 값, 로그 형식이 실제로 나오는지는 모두 미검증이다.
- D3가 CIContext 비용의 작은 부분일 수 있다. 지연 준비는 D2 첫 렌더에서만 간접적으로 보인다.
- `CIContext.render`의 동기성은 미확인이다.
- footprint는 프로세스 전체 값이다.
- 첫 프레임 지연에 관찰자 효과가 있다.
- 이 Mac 한 대에서만 측정한다(§0.43 E 한계 그대로).
- **수명 주기 감사 의무는 그대로다:** 분리 뒤 활동, 종료 시 해제, task 189 `outstanding=1`, CIContext 수명. 이번 계측은 CIContext 해제를 관측하지 않는다.

#### J. task 217 guarded DEBUG 빌드 계약 [제안, 미승인]

**범위**
- task 192와 같은 명령 형식으로 guarded DEBUG 빌드 1회만 한다. 새 ID는 예: `SpExportE4d-L4Build-T217-01`이다.
- 앱 실행, 시험, fixture 생성, Release 빌드는 하지 않는다. 재시도하지 않는다.

**경로**
- DerivedData: `/Volumes/Data/ON-THE-FRAME-Builds/DerivedData/<ID>`
- 결과: `/Volumes/Data/ON-THE-FRAME-Builds/Results/<ID>`
- 볼륨이 없으면 멈춘다(내부 디스크로 대체하지 않는다).

**절차 사본**
- task 192 `build192.zsh`·`sample192.zsh`·`gates192.zsh`·`postbuild192.zsh`의 사본을 쓴다. ID와 기대 해시만 바꾼다.
- guard 본문과 한도는 바꾸지 않는다: 컴파일러 1280 MiB, 트리 2.7 GiB, memory pressure, 관리 저장공간 39.25 GiB, 0.5초 표본.
- 사본 diff를 증거로 남긴다.

**사전 점검(하나라도 실패하면 빌드 전에 멈춤)**
- Git 상태가 task 216 종료 상태와 같다.
- 후보 해시
  - 이번에 바뀐 3개는 §B의 새 값이다.
  - 나머지 7개는 T211 `candidate.sha256` 값이다.
- 추적 Swift는 T211 snapshot과 비교한다. 불일치는 정확히 `SourceColorNormalizer.swift`(`daca8afd…`)와 `ProjectStore.swift`(`14591bd1…`) 두 개여야 한다.
- frozen V3.2, 설정 파일(pbxproj·entitlement·Info.plist·Package.swift·scripts), `.claude`가 기록과 같다.
- 컴파일러·색인 프로세스가 없고 메모리 압력이 정상이다.

**판정**
- BUILD SUCCEEDED, exit 0, 오류 0, guard 중지 없음
- 후보 전후 불변
- 경고를 task 192 정규화 목록(41행·고유 31종)과 비교한다.
  - task 216이 바꾼 줄에서 생긴 새 경고(예: §H의 `mach_task_self_`)는 목록으로 보고한다. 중지 조건은 아니다. 처리 방법은 소유자가 정한다.
  - 그 밖의 새 경고는 중지·보고한다.

**바이너리 확인**
- 실행 파일과 debug.dylib 해시를 소스 지문과 연결한다.
- `codesign --verify --strict`를 통과하고, entitlement가 T192와 같다.
- 문자열 `l4 compositor created`, `l4 normalizer`, `l4 render`, `l4 compositor summary`, `l4 rebuild installed`가 들어 있다.
- `task_info` import가 있다.

**증거:** 빌드 로그, RSS 표본, 경고 비교, 사전·사후 무결성, `manifest.sha256`(자기 자신과 `.DS_Store` 제외, 절대 경로 실행기).

**예상 증가:** 약 0.37 GiB(T192 측정치).

**위험**
- 컴파일러 여유가 작다(T192 최대 1232/1241 MiB, 한도 1280). 한도에 걸리면 재시도하지 않고 보고한다.

**별도 승인 대상(217에 포함하지 않음)**
- Engine 소스를 바꿨으므로 P1 표적 시험(`SharedFramePreviewTests`·`SourceColorNormalizerTests`, task 211 계약)을 다시 돌릴지
- task 218 M2 격리 세션(§0.43 E)

**유지:** P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, D-020 변경 없음, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 원본 충실도 UNFULFILLED. 알려진 픽셀·색 실패 4개, Reader 증거 공백(A14), 수명 주기 감사 의무를 그대로 둔다. L-4는 아직 측정되지 않았다(측정 0). 면제한 수락 기준은 없다.

### 0.45 L-4 계측 guarded DEBUG 빌드 (task 217, 2026-12-06) [BUILD_SUCCEEDED · 실행 없음]

**근거 표기**
- **[승인]** 소유자 승인(2026-12-06): task 216 소스 수준 수락, guarded DEBUG 빌드 1회
- **[확인]** 이번 빌드 기록과 정적 산출물 검사
- **[가정]** 확인하지 않은 전제
- **[제안]** 승인되지 않은 다음 절차

**빌드 1회만 실행했다.** 앱 실행, Engine 시험, 앱 자체 검사, 단독 타입 검사, Release 빌드, fixture 생성, 저장공간 정리, guard 변경, 소스 변경, 스테이징, 커밋, push는 하지 않았다.

#### A. task 216 수락 [승인]

task 216을 **소스 구현 수준에서** 수락했다. D1–D5 다섯 계측을 모두 유지한다. 이 수락은 런타임 동작 확인이나 L-4 측정이 아니다.

#### B. 사전 점검 [확인]

`preflight217.zsh`의 결과는 **PREFLIGHT PASS**다.

- HEAD `f5b4209`, 브랜치 그대로, staged 0. 작업 트리가 task 216 종료 상태와 같다(17줄).
- 고정 소스 11개가 모두 일치했다.
  - task 216 해시: `SharedFramePreview.swift` `9a1da6d0…`, `SourceColorNormalizer.swift` `daca8afd…`, `ProjectStore.swift` `14591bd1…`
  - 나머지 8개는 T211 값이다.
- T211 추적 Swift snapshot과의 차이는 정확히 문서화된 두 파일(`SourceColorNormalizer.swift`, `ProjectStore.swift`)뿐이다. 추적 Swift는 327개다.
- 설정·guard·문서 59개, `.claude`, frozen V3.2, T192·T211 manifest 불일치 0
- DerivedData 재사용 없음(폴더 없음)
- 외부 APFS 볼륨 정상
- 컴파일러·색인·Xcode·앱 프로세스 없음
- memory pressure 1(정상)
- 관리 저장공간 20,003,824 KiB(39.25 GiB 조기 중지 아래)

#### C. 빌드 명령과 구성 [확인]

**절차**
- `build217.zsh`·`gates217.zsh`·`sample217.zsh`·`postbuild217.zsh`는 task 192 사본이다.
- 바꾼 것은 T192 식별자(경로 ID)와 `gates192.zsh` 참조뿐이다. diff는 `copy-diff-*.txt`에 있다.
- 고정 소스 목록과 사전 점검은 별도 파일(`candidate.sha256`, `preflight217.zsh`)에 두었다.

**xcodebuild 명령(task 192와 같음)**
- `-configuration Debug -destination platform=macOS,arch=arm64 -jobs 1`
- `COMPILER_INDEX_STORE_ENABLE=NO SWIFT_ENABLE_BATCH_MODE=NO "OTHER_SWIFT_FLAGS=$(inherited) -j1"`
- `"SWIFT_ACTIVE_COMPILATION_CONDITIONS=DEBUG OTF_IMAGE_IMPORT" CODE_SIGN_IDENTITY=-`
- 번들 ID는 같고, 고유한 `-derivedDataPath`와 `-resultBundlePath`를 쓴다.
- 경로: `DerivedData/SpExportE4d-L4Build-T217-01/`, `Results/SpExportE4d-L4Build-T217-01/`

**관측된 컴파일 설정(빌드 로그):** `OnTheFrame`과 `OnTheFrameEngine` 모듈 모두 `-DDEBUG -DOTF_IMAGE_IMPORT -Onone -j1 -target arm64-apple-macos15.0`이다.

**guard(값·구현 불변)**
- 컴파일러 1280 MiB, 0.2초 예측 1536 MiB, 트리 2.7 GiB
- 컴파일러 1개, memory pressure, 관리 저장공간 39.25 GiB, 0.5초 표본
- 만료된 Release 임시 한도(task 197)는 쓰지 않았다.
- 컴파일러 hard 한도를 따로 강제하는 장치가 없다는 문서와의 불일치(G4)는 미해결 감사 항목으로 남는다.

#### D. 결과 [확인]

**판정: BUILD_SUCCEEDED**(빌드와 산출물 검사 통과)

**빌드**
- 빌드 호출 1회, exit 0, `** BUILD SUCCEEDED **`, 오류 0
- guard 중지 기록 없음, build gate OK
- 194초(10:36:26–10:39:40 UTC)

**자원**
- 컴파일러 RSS 표본 최대 1,265,232 KiB(1235.6 MiB), getrusage 최대 1,297,317,888 B(1237.2 MiB), 한도 1280 MiB
- 동시 컴파일러 최대 1개
- 트리 RSS 최대 1,893,264 KiB(1.81 GiB), 표본 359개
- 관리 저장공간 +399,940 KiB, 빌드 뒤 20,403,764 KiB. 그중 DerivedData는 387,908 KiB다.

**경고**
- 원시 41줄, 정규화 고유 31종이 task 192와 **같다**(정규화 diff 0줄).
- 위치가 달라진 것은 `ProjectStore.swift`의 2659 → 2679와 3779 → 3799 두 곳뿐이다. 경고가 붙은 소스 문장은 같다. 이동 폭 +20은 task 216 삽입(2513–2584행)이 이 두 위치보다 앞에 있기 때문이다.
- 분류: 기존 41/41, task 216 계측 관련 신규 0, 그 밖의 신규 0
- `SharedFramePreview.swift`·`SourceColorNormalizer.swift`의 경고 0
- §0.44 H에서 우려한 `mach_task_self_` 동시성 경고는 이 빌드 로그에 나오지 않았다.

#### E. 산출물 [확인 · 정적 검사만]

**해시(SHA-256)**
- 실행 파일 `c3e68ef592ab3e2e2664d466c47366cfcb9de053e9ff151e6e689a1b1b650e8c`
- debug.dylib `8f91b95ff4d36389aa8e04124d98cd760d83c26fe871459a4905d3b469bbdd55`
- `__preview.dylib` `dde7a1850ce802d1a49d47f253c2101eb031e5b4fb753f3ab1b23eba25c0a301`
- 실행 파일의 수정 시각이 빌드 시간 안에 있다(gate).
- 빌드 전 소스 snapshot(330개)과 사후 대조에서 불일치 0이다. 이것으로 소스 지문과 바이너리를 연결한다(`build-provenance.txt`, snapshot 해시 `aa438f7f…`).

**서명:** `codesign --verify --strict`를 통과했다(adhoc). entitlement는 T192와 바이트 단위로 같다: app-sandbox, user-selected read-write, app-scope bookmarks, get-task-allow.

**계측 포함 여부(`binary-content-check.txt`)**
- debug.dylib에 다음이 모두 있다.
  - `l4 ` 이벤트 5종: `compositor created`, `normalizer`, `render`, `compositor summary`, `rebuild installed`
  - 필드 키: `normalizerInitNs=`, `ciContextInitNs=`, `renderNs=`, `firstRenderNs=`, `secondRenderNs=`, `laterRenders[…]`, `planNs=`, `selectNs=`, `startToInstallNs=`, `footprintBytes`, `unavailable(`
  - task 216 심볼: `physicalFootprint`, `nextCompositorSequence`, `SharedFramePreviewCostDiagnostics`, `recordNormalizerInit`, `recordRender`, `diagnosticsNormalizerInit`, `diagnosticsRender`, `diagContextInitNanos`
- T192 dylib에는 `l4 ` 줄이 0개다.
- `_task_info`와 `_mach_task_self_`는 import돼 있다(`dyld_info -imports`). 다만 T192 dylib도 이미 import하므로 import만으로는 새 코드의 증거가 되지 않는다. 새 코드의 증거는 위 심볼이다.
- `kr=`는 15바이트 이하 리터럴이라 즉시값으로 저장되므로 문자열에 나타나지 않는 것이 정상이다.

**분석 오류 정정:** 처음 검사에서 `nm -u` 출력 형식을 잘못 가정해 import 0으로 기록했다. 같은 파일에 정정 블록을 덧붙였다. 원래 줄은 지우지 않았다.

#### F. 사후 무결성과 증거 [확인]

**사후 무결성**
- 고정 소스 11/11
- 빌드 전 snapshot 불일치 0/330
- T211 snapshot 차이는 문서화된 두 파일뿐이다.
- 설정·guard·`.claude`·frozen 불일치 0
- Git 상태는 빌드 전과 같다. `git diff --check`는 깨끗하다.
- T192 앱 해시는 그대로다.
- 컴파일러·xcodebuild·앱 프로세스가 남지 않았다.

**증거:** `Results/SpExportE4d-L4Build-T217-01/`
- 내용: 스크립트와 사본 diff, preflight, 실행 명령·환경, `build.log`, `time.txt`, RSS 표본, gate, provenance, 경고 비교·분류, 산출물 검사, entitlement, 사후 무결성, RESULT.md, `tmp/`의 nm·strings 출력
- `manifest.sha256`: 파일 90개, 자기 자신과 `.DS_Store` 제외, 절대 경로 `/usr/bin/shasum`으로 만들었다. 검증 불일치 0이다.

**구분**
- 컴파일 성공: 확인
- 산출물 유효성: 정적 검사 통과
- 런타임 동작: **미검증**(앱 실행 0)
- L-4: **측정 0**

#### G. focused Engine 회귀 권고 [제안]

task 218 전에 꼭 필요하지는 않다. 다만 P3 전에는 필요하고, task 218 전에도 하는 것을 권장한다.

**근거**
- 바뀐 Engine 코드(`compose`의 `defer`와 분기, `SourceColorNormalizer`의 DEBUG 저장 속성)는 시험 프로세스에서 진단이 꺼진 경로만 탄다. 이 경로는 상수 비교 외에는 변경 전과 같다.
- 그래서 회귀 실행은 "플래그 꺼짐 무회귀"를 확인할 뿐이다. task 218이 쓰는 플래그 켜짐 계측은 검증하지 못한다.
- 그러나 비용이 작다(task 211 계약, P1 62개 + `SourceColorNormalizerTests`). 반면 task 218은 소유자 시간이 드는 세션이다. 렌더 경로가 깨진 것이 세션 뒤에 발견되면 측정이 무효가 된다.

**선택지**
- (a) task 218 전에 표적 회귀 1회. 새 빌드가 필요하고, 비교적 작다.
- (b) P3 회귀에 포함

권장은 (a)다. 결정은 소유자가 한다.

#### H. task 218 M2 측정 세션 계약 [제안, 미승인]

**§0.43 E를 따른다.** 아래는 task 217 산출물을 반영한 보정이다.

**앱**
- T217 DEBUG 앱(위 해시)만 쓴다.
- 실행 직전에 다음을 재확인한다: `app-binary.sha256`, debug.dylib 해시, `codesign --verify --strict`, 고정 소스 11/11, 빌드 전 snapshot 불일치 0. 이것은 `otf_runtime_gate`를 쓴 방식이다.
- 오래된 실행 파일로 대체하지 않는다.

**fixture:** T171 격리 사본을 읽기 전용으로 쓴다. 실행 전에 해시를 확인한다.
- SD709 `5f82fe02…`(P1 적격)
- SD601 `af41d4d7…`(대조군)
- 선택: 09-monochrome `794f2c1d…`

**실행 인수**
- 정확히 `-OTFLayoutReset -OTFLayoutSuite dev.ontheframe.test.l4-T218 -OTFProductionPreviewP1 -OTFPreviewDiagnostics`
- 금지: `-OTFEnableImageImport`, 증명·parity·실험 인수, stack 표본 수집
- argv를 기록하고 대조한다.

**기록**
- `log stream --level info --predicate 'subsystem == "dev.ontheframe.app" AND category == "p1"'`를 실행 전부터 종료 1초 뒤까지 수집한다.
- 0.5초 프로세스 트리 RSS 표본을 함께 남긴다.
- 실행 명령, 신원, argv를 기록한다.

**조작:** 소유자가 고정 대본(§0.43 E)대로 한다.
1. SD709 정지 상태에서 편집과 Undo를 10번
2. 재생 중 10번
3. SD601에서 5번
4. 정상 종료(Don't Save)

**분석(스크립트, 사전 고정)**
- `seq`로 짝 짓기
  - `l4 compositor created` 수 = 기존 `compositor created` 수
  - `(id, createdAt)`이 모두 대응한다.
  - `seq`마다 분리·해제 요약이 있고, 종료 분리를 포함한다.
- 수의 일치
  - `l4 normalizer ok=true` 수 = 렌더가 있었던 P1 합성기 수
  - P1 설치 수(`l4 rebuild installed path=sharedFrameP1`)와 합성기·normalizer 생성 수의 관계를 기록한다. SD601은 `legacyIneligible`이며 P1 합성기가 없다.
- 값의 보고
  - D3, D1, D2(첫 번째·두 번째, 이후 개수·최소·최대·합계): 콜드(`seq=1`)는 따로, 반복은 최소·중앙값·최대로
  - D4: 경로별 `planNs`·`selectNs`·`startToInstallNs` 분포
  - D5: 바이트 원값과 차이. `unavailable` 수를 센다.
  - D5는 프로세스 수준이며 CIContext 몫으로 돌리지 않는다.
- 이상 징후 0, 종료 기록, 미완료 0을 확인한다.

**판정**
- **L-4_MEASURED_RECORD:** 위 관측이 모두 있고, 수가 일치하고, guard 중지가 없을 때. 수치 기준은 없다.
- **INCOMPLETE:** 하나라도 빠졌을 때
- 해석(공유 도입 여부)은 소유자가 정한다.

**guard·한도**
- 앱 트리 RSS 2.7/3 GiB, memory pressure, 관리 저장공간 39.25 GiB
- 세션 상한 1200초. 마감 뒤에는 검증한 PID만 TERM, 그다음 KILL한다.
- 재시도하지 않는다.
- 증가는 기록 수 MiB 정도로 예상한다.

**증거:** `Results/SpExportE4d-L4Session-T218-01/`, `manifest.sha256`

**한계(§0.43 E와 §0.44 I 그대로)**
- 관찰자 효과(첫 두 프레임 지연)
- `CIContext.render`의 동기성 미확인
- footprint는 프로세스 전체 값
- 이 Mac 한 대
- 조작 속도의 영향

**유지:** P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, D-020 변경 없음, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 원본 충실도 UNFULFILLED. 알려진 픽셀·색 실패 4개, Reader 증거 공백(A14), 수명 주기 감사 의무를 그대로 둔다. L-4는 측정되지 않았다. 면제한 수락 기준은 없다.

### 0.46 focused Engine 회귀와 저장공간 검토 (task 218, 2026-12-06) [PASS_FOCUSED_ENGINE_REGRESSION · 정리 없음]

**근거 표기**
- **[승인]** 소유자 승인(2026-12-06)
- **[확인]** 이번 실행 기록
- **[가정]** 확인하지 않은 전제
- **[제안]** 승인되지 않은 다음 절차

**실행한 것과 하지 않은 것**
- 실행: 표적 Engine 시험 1회만.
- 하지 않음: 소스·시험 변경, 재시도, 전체 Engine 회귀, 앱 빌드·실행, Release 빌드, 삭제·이동·압축, guard 변경, 스테이징, 커밋, push.

#### A. 소유자 결정 [승인]

- **task 217 수락:** 빌드와 정적 산출물 검사(BUILD_SUCCEEDED)를 수락했다. 런타임 검증은 아니다.
- **번호 변경:** L-4 런타임 측정(이전 제안 task 218)은 **task 219**로 번호를 바꾸며, 별도 승인이 필요하다.
- **예방적 저장공간 관리 기준(관리 산출물, 할당 크기 기준)**
  - 30 GiB 미만: 정상 운영
  - **30 GiB:** 정리 후보 조사를 시작한다.
  - **35 GiB:** 소유자가 정리 후보를 검토한다.
  - **39.25 GiB:** 기존 guard가 중지한다(변경 없음).
  - 이 기준은 guard를 바꾸지 않는다. 자동 삭제도 허용하지 않는다.
  - 보관본(`ON-THE-FRAME-Archives`)은 계속 예산 밖이며, 예산을 맞추려고 지우지 않는다.

#### B. 시험 범위 [확인]

- **목록:** task 211이 확립한 P1 시험 62개다.

  | 시험 클래스 | 개수 |
  | --- | --- |
  | `SharedFramePreviewTests` | 41 |
  | `SourceColorNormalizerTests` | 6 |
  | `ProductionContentSafetyTests` | 4 |
  | `ProductionContentPlannerTests` | 1 |
  | `ExportEndToEndTests` | 7 |
  | `SpectrumExportEligibilityTests` | 3 |

- **중복 제거:** `SourceColorNormalizerTests`는 이미 62개 안에 있어 따로 더하지 않았다.
- **목록 근거:** T211 `expected-tests.txt`의 부분집합이며 이름이 정확히 같다. 시험 파일은 T211 이후 바뀌지 않았다(해시 확인).
- **필터(사전 고정):** `^OnTheFrameEngineTests\.(SharedFramePreviewTests|SourceColorNormalizerTests|ProductionContentSafetyTests|ProductionContentPlannerTests|ExportEndToEndTests|SpectrumExportEligibilityTests)/`

#### C. 실행 계약 [확인]

**실행기**
- `run218.zsh`는 task 211 `run211.zsh`의 사본이다. diff는 `copy-diff-run.txt`에 있다. 명령·플래그는 같고, 위 필터만 더했다.
  - `swift test --package-path app/Engine --build-system native -c debug`
  - `--scratch-path DerivedData/SpExportE4d-L4EngineRegression-T218-01`
  - `--jobs 1 --no-parallel -Xswiftc -j1 -Xswiftc -disable-batch-mode --disable-index-store --disable-swift-testing`
- sampler는 `sample211.zsh` 사본이다. 식별자만 바꿨다.

**환경**
- 모든 `OTF_*`를 지운 뒤 이 목록이 읽는 **세 개만** 설정했다: `OTF_DERIVED_DATA`, `OTF_ENGINE_TEST_ROOT`(새 빈 폴더), `OTF_IND_FIXTURES`(SD709 `5f82fe02…`, SD601 `af41d4d7…` 해시 확인).
- `OTF_MODEL03_RUN`·`OTF_STILL_PROBE_RUN`은 이 목록 밖의 시험만 읽으므로 설정하지 않았다.
- `OTF_DIAG_FOLLOWUP`·`OTF_S1_OUT`(선택 기록)도 설정하지 않았다.
- `-OTFPreviewDiagnostics`가 없으므로 L-4 진단은 꺼져 있다.

**고정 기준**
- 고정 소스 11개는 task 217 값이다.
- 추적 Swift 327개는 T211 snapshot에 문서화된 task 216 해시 두 개를 반영한 것이다.

**사전 점검(`preflight218.zsh`): PASS**
- Git 상태 17줄이 task 217 시작과 같다. staged 0.
- 설정·guard·`.claude`·frozen V3.2, T192·T211·T217 manifest 불일치 0
- T217 실행 파일 `c3e68ef5…`·debug.dylib `8f91b95f…`, T192 앱이 그대로다.
- scratch 폴더 없음(재사용 없음), 외부 APFS 정상, 관련 프로세스 없음, memory pressure 1

#### D. 결과 [확인]

**판정: PASS_FOCUSED_ENGINE_REGRESSION**

**시험**
- 호출 1회, exit 0, 157초
- `Executed 62 tests, with 0 failures`
- 시험별 집계: 62/62 통과. 빠짐·예상 밖·건너뜀·중복은 모두 0이다.
- 클래스별 결과: SharedFramePreview 41, SourceColorNormalizer 6, ProductionContentSafety 4, ProductionContentPlanner 1, ExportEndToEnd 7, SpectrumExportEligibility 3 — 모두 통과
- T211(62/62 통과)과 시험별로 같다.

**경고:** 고유 27종이 T211 집합과 같다(신규 0). SwiftPM의 `--build-system native` 폐지 예고는 T211처럼 컴파일 경고에서 뺐다.

**자원**
- 컴파일러 RSS 표본 최대 742.9 MiB, getrusage 756.2 MiB(한도 1280)
- 동시 컴파일러 최대 1개, 트리 최대 842.2 MiB
- guard 중지 없음
- 관리 저장공간 20,403,400 → 20,831,776 KiB(+428,376)

**사후 무결성**
- 고정 소스 11/11, 추적 Swift·문서·Git 상태 불변
- T217·T192 산출물과 T217 manifest 불변, fixture 불변

**관측:** T217 DerivedData의 할당 크기가 오늘 앞선 측정의 387,908 KiB에서 387,388 KiB로 줄었다.
- 그 폴더에 T217 빌드 종료보다 새로운 파일은 없다.
- 기록된 해시도 모두 일치한다.
- 따라서 내용 변경 없이 할당 집계만 달라진 것으로 판단한다. 원인은 확인하지 못했다.

**증거:** `Results/SpExportE4d-L4EngineRegression-T218-01/`, `manifest.sha256` SHA-256 `55299b6fa9c573898a3253579cae5aaf17c784260c3cbfc52b8d2d9cae91d127`(101개, 불일치 0)

**한계**
- **진단 꺼짐 경로만 확인했다.** DEBUG 진단 켜짐 계측 경로는 다루지 않는다.
- 전체 Engine 수락이 아니다. task 211의 제한된 판정이 그대로다.
- 알려진 실패 4개는 이 목록 밖에 있으며 바뀌지 않았다.
- L-4 런타임 검증이 아니다. **L-4는 측정 0이다.**

#### E. 저장공간 검토(읽기 전용) [확인]

**세 가지 수치의 구분**
- **파일 시스템:** `/Volumes/Data` 전체 976,557,744 KiB(931.3 GiB), 실행 뒤 여유 689,043,792 KiB(657.1 GiB)
- **관리 산출물:** 실행 뒤 20,831,776 KiB(19.87 GiB) → **30 GiB 미만, 정상 운영**
  - 외부 DerivedData 7.0 GiB, 외부 Results 8.5 GiB
  - 저장소 안 `app/.build` 1.57 GiB, `app/Engine/.build` 0.88 GiB, `app/selftest-work` 0.28 GiB
  - experiments 산출물 1.6 GiB
- **보관본(예산 밖):** 24,941,656 KiB(23.8 GiB)
- **컴파일러·프로세스 메모리**(디스크와 별개): §D의 RSS

**정리 후보(소유자 검토 필요, 아무것도 지우지 않았다)**
- 전체 목록은 `cleanup-candidates.md`에 정확한 절대 경로와 함께 있다.

| 범주 | 대상 | 크기 | 재현성·의존성·보존 제한 |
| --- | --- | --- | --- |
| A | 대체된 Xcode 앱 빌드 9개(T155·T170·T175·T179·T183·T188·G3-05·T196·T197)의 중간 산출물: `SDKExplicitPrecompiledModules`, `Build/Intermediates.noindex`, `ModuleCache.noindex`, `SDKStatCaches.noindex` | 2,681,088 KiB | 캐시는 재생성할 수 있다. 빌드별 목적 파일은 **재현할 수 없다**(커밋하지 않은 후보 소스가 남아 있지 않다). `Build/Products`(과거 런타임 증거의 앱, T197 R2/R3 산출물)는 남긴다. 지우면 그 빌드의 소스 수준 기호화를 잃는다 |
| B | Engine 회귀 scratch T201·T203 head·T203 cand·T205·T207의 `ModuleCache`와 `*.build` | 1,411,732 KiB(ModuleCache만은 854,728) | `*.xctest`와 `otf-dev`는 남긴다. task 209가 T201·T205 번들을 직접 다시 실행했고 2.25× 기록 공백은 미해결이다. ModuleCache만 지우는 쪽을 권장한다 |
| C | 저장소 안 `app/.build`, `app/Engine/.build` | 2,568,632 KiB | guard 없이 만든 과거 빌드다(최신 파일 2026-10-27·11-29). task 212에서 지적한 오래된 `otf-dev`로 조용히 대체될 위험의 원천이다. 의존 여부는 소유자가 확인해야 한다 |
| D | T160–T211 증거 폴더의 `test-work` 9개(manifest 제외) | 383,712 KiB | 알려진 실패의 출력이 들어 있을 수 있다. 증거 가치가 정해지지 않았으므로 가장 낮은 우선순위다 |

- 1차 합계는 약 6.72 GiB다.
- 2차 후보 약 1.16 GiB: T192·T217 중간 산출물, T211·T218 scratch 중간 산출물. task 219가 끝날 때까지는 유지한다.

**보호(후보 아님)**
- 모든 앱 빌드의 `Build/Products`(T192·T217 명시)
- T211 `otf-dev`(`5cdc49dd…`)와 모든 `*.xctest`
- 모든 Results 증거(manifest, 원시 로그, 비교 출력, 스크립트)
- IndColor fixture와 T171 격리 fixture
- `experiments/*/artifacts`(E3-1 10분 내보내기 포함)
- `app/selftest-work`(T213 fixture 출처를 이번에 재확인하지 않았다)
- 보관본, 저장소와 소유자 프로젝트·미디어

**문서상 처리:** 관리 기준을 app/README 자원 절에 옮기지 않았다. README는 guard·설정 지문 목록(T192 `pre-config-guards.sha256`)에 들어 있어, 바꾸면 이후 사전 점검 기준이 함께 바뀐다. 결정은 DECISIONS에 기록했고, README 동기화는 **제안**으로 남긴다.

#### F. task 219 M2 측정 세션 계약 [제안, 미승인]

**§0.45 H를 task 219로 옮긴다.** 보정 사항은 다음과 같다.

- **ID:** `SpExportE4d-L4Session-T219-01`, layout suite `dev.ontheframe.test.l4-T219`
- **앱:** T217 앱. 실행 직전 `otf_runtime_gate`에 해당하는 검사를 한다: 실행 파일 `c3e68ef5…`, dylib `8f91b95f…`, 서명, 고정 소스 11/11, T217 snapshot 불일치 0, frozen V3.2, `runtime` 폴더 없음.
- **fixture:** T171 증거 폴더의 사본(SD709 `5f82fe02…`, SD601 `af41d4d7…`, 선택 09-monochrome `794f2c1d…`)을 T219 Results 폴더로 **복사해서** 쓴다. T171 증거는 손대지 않는다. 복사 전후 해시를 대조한다.
- **사전 점검 기준:** Git 상태는 task 218 종료 상태다(문서 4개 수정 포함, 소스 불변). 문서 해시는 새로 기록한다.
- 실행 인수, 기록(`log stream`, 0.5초 RSS), 고정 대본, 분석, 판정(L-4_MEASURED_RECORD / INCOMPLETE), guard(트리 2.7/3 GiB, pressure, 39.25 GiB, 1200초, 검증한 PID만 TERM 다음 KILL, 재시도 없음), 한계는 §0.45 H와 같다.
- **저장공간:** 증가는 수 MiB로 예상한다. 관리 기준상 정상 구간이다.

**유지:** P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, D-020 변경 없음, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 원본 충실도 UNFULFILLED. 알려진 픽셀·색 실패 4개, Reader 증거 공백(A14), 수명 주기 감사 의무, task 211의 제한된 전체 회귀 판정을 그대로 둔다. G4는 미해결 감사 항목이다. L-4는 측정되지 않았다. 면제한 수락 기준은 없다.

### 0.47 L-4 M2 런타임 측정 세션 (task 219, 2026-12-06) [L-4_MEASURED_RECORD · 검토 항목 있음]

**근거 표기:** [승인] 소유자 승인, [확인] 이번 실행 기록, [소유자] 소유자 관찰, [추론] 기록에서 끌어낸 판단, [제안] 미승인

**실행한 것과 하지 않은 것:** 앱 실행 1회만 했다. 빌드, 소스 변경, 추가 시험, 재시도, stack 표본 수집, fixture 생성, 정리·삭제, 스테이징·커밋·push는 하지 않았다.

#### A. 소유자 결정 [승인]

- task 218 표적 회귀(62/62 PASS)를 수락했다.
- task 217 앱을 그대로 쓰는 M2 세션 1회를 승인했다. README 동기화는 보류, 정리 후보는 삭제하지 않고 유지한다.
- **실행 전 절차 수정:** 1초 fixture는 반복 수동 편집에 맞지 않으므로 다음과 같이 나눴다.
  - SD709·SD601 fixture: 경로 선택과 콜드 초기화 관찰만(편집 없음)
  - 소유자가 고른 긴 영상: 반복 측정(정지 10회, 재생 10회)
  - 대조군(정지 5회): 후보 영상이 모두 P1 적격으로 예측돼 SD601 fixture를 쓴다.

#### B. 실행 전 점검 [확인]

- 고정 소스 11/11, 추적 Swift·Git 상태가 task 218 종료와 같음, staged 0
- T217 실행 파일·debug.dylib 전체 해시, `codesign --verify --strict`, entitlement, runtime gate 통과
- 설정·guard·`.claude`·frozen V3.2, T171·T192·T211·T217·T218 manifest 불일치 0
- fixture 사본(SD709·SD601)과 소유자 영상 사본의 해시가 원본과 같다. 원본은 읽기만 했다.
- **매체 적격성 예측:** 읽기 전용 검사기(`check-media219.py`)가 CoreMedia 형식 확장(`avmediainfo --formatextensions`)과 배치 규칙으로 P1 적격성을 예측한다.
  - 첫 판은 오디오 트랙 형식 설명까지 세어 모두 legacy로 잘못 예측했다. 영상 트랙만 보도록 고쳤고, 고친 판은 SD709·SD601에서 T171 실제 경로와 같았다.
  - 소유자 후보 3개(1920×1080 H.264, 29.97 fps, BT.709 태그, 제한 범위, 회전 없음, 약 241–263초)는 모두 P1 적격으로 예측됐다.
  - 주 영상은 가장 긴 후보(약 263초)로 정했다. 이름과 해시는 증거 폴더에만 둔다.

#### C. 세션 [확인]

- 앱 1회 실행. argv가 계약과 정확히 같고, 인스턴스 1개였다.
- 소유자 종료, 917초(상한 1200초). guard 중지 없음, 충돌 보고 없음, 남은 프로세스 0
- 트리 RSS 최대 221,328 KiB(표본 1,590개)
- **실제 경로(로그):** SD709 `sharedFrameP1`, SD601 `legacyIneligible`(unsupportedPrimaries, SMPTE_C), 주 영상 `sharedFrameP1`
- **절차 차이 [소유자]:** 파일 선택 창에서 미디어를 고를 수 없었고 경로 붙여넣기도 되지 않았다. 그래서 A1·A2·B1은 미디어 목록으로 가져온 뒤 타임라인으로 끌어왔다. 타임라인에 직접 놓기는 되지 않았다. 측정 대상(항목 재구성)은 바뀌지 않는다.

| 단계 | 내용 | 소유자 보고 | 설치(로그) |
| --- | --- | --- | --- |
| A1 | SD709 열기 | 이상 없음 | P1 1 |
| A2 | → 1프레임, ⌘N, SD601 열기 | 이상 없음 | legacy 1 |
| B1 | 주 영상 열기 후 정지 상태 ⌘K/⌘Z | 10회, 이상 없음 | 열기 P1 1 + P1 24 |
| B2 | 재생 중 ⌘K/⌘Z | 10회(제외 0), **누를 때마다 잠깐 검은 화면** | P1 22 |
| B3 | SD601 정지 상태 ⌘K/⌘Z | 5회, **누를 때마다 잠깐 검은 화면 뒤 정상** | legacy 13(배치 1 + 편집 12) |
| C | ⌘Q, 저장 안 함 | 이상 없음 | 종료 분리 1 |

#### D. 측정값 [확인]

단위는 ms다. 원시 ns·바이트 값은 증거의 `analysis/per-compositor.tsv`, `analysis/rebuilds.tsv`에 있다.

| 항목 | 콜드(seq 1, SD709) | 반복(seq 2–48, 주 영상) |
| --- | --- | --- |
| D3 `CIContext(options:)` 초기화 호출 | 24.772 | n=47, 최소 14.960, 중앙값 15.624, 최대 18.303 |
| D1 normalizer 초기화(D3 포함) | 24.794 | n=47, 최소 14.970, 중앙값 15.635, 최대 18.312 |
| D2 첫 렌더 호출 | 11.447 | n=47, 최소 3.107, 중앙값 3.475, 최대 6.998 |
| D2 두 번째 렌더 호출 | 4.943 | n=22, 최소 1.686, 중앙값 2.936, 최대 5.480 |
| D2 세 번째 이후(집계) | 없음 | 합성기 22개, 1,240회, 최소 0.962, 최대 2.989, 평균 1.424(중앙값은 집계상 없음) |

- D1과 D3의 차이는 약 0.01–0.02 ms다. normalizer 초기화 시간은 사실상 CIContext 초기화 호출이다.
- **D4 재구성(시작→설치):** P1 n=48, 최소 19.748, 중앙값 36.050, 최대 90.005(주 영상 첫 열기). legacy n=14, 최소 20.279, 중앙값 28.153, 최대 42.689. 계획 단계가 대부분이고, 선택 단계는 P1 중앙값 0.267, legacy 0.272다.
  - 단계별 중앙값: B1(정지) 38.092, B2(재생) 25.414, B3(legacy 정지) 25.195
- **D5 phys_footprint(프로세스 전체 바이트):** 표본 268개, 사용 불가 0. 범위는 약 94.1–222.2 MiB다.
  - 정규화기 초기화 직후→첫 렌더 직후 증가: 중앙값 36,667,392바이트(약 35 MiB), 48개 모두 비슷
  - 합성기 생성→정규화기 초기화 직후: 중앙값 -34,398,280바이트. 이전 합성기 해제 등 프로세스 전체 변화가 섞여 CIContext 몫으로 해석할 수 없다.
  - 설치 시점 값: B1 약 175–178 MiB, B2 약 214–219 MiB, B3 약 140–176 MiB
  - 두 번째 렌더 줄의 `footprintBytes=none`(23개)은 설계상 표본을 뜨지 않는 자리이며 사용 불가로 세지 않는다.

#### E. 대조 [확인]

- 합성기: 기존 생성 48 = l4 생성 48 = 분리 48 = 해제 48. seq 1–48이 끊김 없이 이어지고 `(id, createdAt)`이 모두 대응한다.
- normalizer 48개 모두 성공(시도 1회). 렌더가 있었던 합성기 48개와 같다.
- 렌더 호출 1,311 = 로그 기록 71(첫 48 + 두 번째 23) + 집계 1,240. 실패 0
- 원장: outstanding 0, admitted = returned, unknownTerminalReturns 0, eventsDropped 0
- 설치 62(P1 48 = 합성기 48, legacy 14), 항목 분리 62(교체 58, 빈 타임라인 3, 종료 1). legacy 분리 14는 `compositor=none`이다.
- 편집 명령 기록(trace `editCommand`) 62 = 설치 62

#### F. 판정 [확인·추론]

**L-4_MEASURED_RECORD.** 필수 관측이 모두 있고, 승인된 단계를 소유자가 마쳤고, P1·legacy 실제 경로를 확인했다. 수명 주기 기록이 맞고, 증거 무결성이 유지됐고, guard 중지가 없다. 수치 기준은 없으며 성능 수락이나 P2 수락이 아니다.

**검토 항목(판정을 바꾸지 않는 열린 사항)**
1. **설치 수가 소유자 회차의 2배보다 많다.** B1 24(기대 20), B2 22(기대 20), B3 편집 12(기대 10). 추가 편집 명령이 있었지만 계약상 KeyTrace가 꺼져 있어 어떤 키였는지는 알 수 없다. 소유자는 눈으로 확인한 회차만 셌다.
2. **편집할 때마다 잠깐 검은 화면 [소유자].** B2(P1, 재생)와 B3(legacy, 정지) 모두에서 보고됐다. 소유자 보고상 P1 고유 현상이 아니다. 원인은 확인하지 않았다. 세션 도중 소유자가 계속 진행을 택했다.
3. **B2 재생 상태 [추론].** 키를 누를 때의 재생 여부는 소유자 관찰이다. 렌더 기록으로 보면 B2 합성기 22개 중 20개가 세 번째 이후 렌더를 가졌다(재생). 2개는 그렇지 않았다.

**한계**
- 시계 호출과 로깅의 관찰자 효과가 있다.
- 초기화 호출 시간은 CIContext 수명 전체 비용이 아니다.
- 렌더 호출 시간은 GPU 완료를 확인한 값이 아니다.
- phys_footprint와 RSS는 프로세스 전체 값이며 CIContext 메모리로 분리되지 않는다.
- 해제 기록이 맞는다고 누수가 없다는 증명은 아니다.
- 이 Mac 한 대, 세션 1회, 영상 1개다. 소유자 조작 속도가 결과에 영향을 준다.

**증거:** `Results/SpExportE4d-L4Session-T219-01/`, `manifest.sha256` SHA-256 `80b0735a2eb45d2f95c1f5da5991f6c96fce5c91423fabb98b9b5840ff2e3843`(52개, 불일치 0). 관리 저장공간은 약 20.18 GiB(정상 구간)이고, 증거 폴더가 약 323 MiB(소유자 영상 사본 296 MiB 포함)다.

**사후 무결성:** 고정 소스 11/11, 추적 Swift·문서·Git 상태 불변, 설정·guard·`.claude`·frozen 0, 보호 manifest 5개 불일치 0, T217 실행 파일·dylib·서명 불변, fixture·소유자 영상 사본과 원본 불변, 남은 프로세스 0

#### G. 남은 P2 요구와 소유자 결정

- **해석(소유자 결정):** 콜드 약 25 ms, 반복 약 16 ms의 CIContext 초기화와 첫 렌더 후 약 35 MiB 증가가 재구성마다 반복된다. 공유 도입이 정당한지, 지금 구조를 유지할지는 소유자가 정한다. 이 기록은 자동 기준이 아니다.
- P2 수락에 남은 것: L-4 결과의 소유자 해석, 수명 주기 감사 의무, A7 드문 취소 요구, Reader 증거 공백(A14), 알려진 픽셀·색 실패 4개
- **[제안] 가장 작은 다음 작업:** 편집 때 잠깐 보이는 검은 화면을 읽기 전용으로 진단한다. 이번 로그와 소스만 쓰고, 실행·빌드는 하지 않는다. P1·legacy 공통인지, 항목 교체 순서에서 생기는지 확인한다. 추가 설치 수의 원인도 함께 정리한다.

**유지:** P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, D-020 변경 없음, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 원본 충실도 UNFULFILLED. 알려진 픽셀·색 실패 4개, A7 드문 취소 요구, Reader 증거 공백(A14), 수명 주기 감사 의무, task 211의 제한된 판정을 그대로 둔다. G4는 미해결 감사 항목이다.

### 0.48 프리뷰 검은 화면과 초과 재구성 조사 (task 220, 2026-12-06) [읽기 전용 조사 · 원인 추정]

**근거 표기:** [승인] 소유자 승인, [확인] 소스·증거로 확인, [추정] 근거 있는 가설, [제안] 미승인

**한 것과 하지 않은 것:** 소스와 보존 증거만 읽었다. 소스 변경, 계측, 컴파일, 빌드, 시험, 앱 실행, fixture 생성, 미디어 변경, 정리·삭제, 스테이징·커밋·push는 하지 않았다. 조사 기록은 `Results/SpExportE4d-PreviewBlackout-T220-01/`(manifest `5666b94d…`)에 있다.

#### A. 소유자 결정 [승인]

- task 219를 **L-4_MEASURED_RECORD**로 수락한다. 검토 항목 3개와 측정 한계를 그대로 둔다.
- **CIContext 비공유 구조를 유지한다.** 공유와 성능 최적화는 미룬다. L-4 측정 완료는 수락했지만 성능 수락은 별개(PENDING)다.
- 검은 화면과 초과 설치를 조사한다. 파일 선택 문제는 별도 UX 결함 후보로 등록한다.

#### B. 초과 설치 대조 [확인]

- **명령과 설치가 1:1이다.** 편집 명령 기록(`cancelPendingPress` → trace `editCommand`, commit·undo·redo·삭제가 편집 직전에 부름) 62 = 설치 62. 설치마다 앞선 명령이 정확히 하나 있고(20–92 ms 앞), 명령 없는 설치·설치 없는 명령·오래된 재구성 버림은 모두 0이다. 재생·정지(Space)로 생긴 설치도 0이다.
- **P1 설치는 자르기와 되돌리기를 구분할 수 있다.** 자르기 뒤 항목은 instruction 2개, 되돌린 항목은 1개다.

| 단계 | 기대 | 관측 | 초과 | 순서 | 분류 |
| --- | --- | --- | --- | --- | --- |
| B1 | 20 | 24 | +4 | 자르기·되돌리기가 번갈아 12쌍 | 확인: 완결된 편집 쌍 2개가 더 있음 |
| B2 | 20 | 22 | +2 | 번갈아 11쌍 | 확인: 완결된 편집 쌍 1개가 더 있음 |
| B3 | 10 | 12 | +2 | legacy는 instruction 수 기록 없음, 시간상 6쌍 | 추정: 쌍 1개가 더 있음 |

- 초과 8개는 **앱이 실제로 실행한 별개의 편집 명령**이다. 한 명령이 두 번 재구성한 것이 아니다.
- **어떤 키·메뉴에서 왔는지는 귀속할 수 없다**(KeyTrace 꺼짐). 다시 실행(⌘⇧Z)도 instruction 2로 기록돼 자르기와 구분되지 않는다. 소유자가 추가 명령을 냈다고 단정하지 않는다.
- **증거와 맞지 않는 가설:**
  - 명령 하나의 중복 재구성
  - 재생 전환에 따른 재구성
  - 한 키의 이중 전달이나 자동 반복. 같은 프레임의 두 번째 자르기는 실패해 설치 없는 명령이 남았을 것이고, 두 번째 되돌리기는 교대 순서를 깨거나 타임라인을 비웠을 것이다. 둘 다 관측되지 않았다.
- 시간 메모(귀속 아님): B1 첫 간격 1.83·2.35초 뒤 약 0.3/0.85초 리듬. B2에 자르기→되돌리기 0.82초(지시 1초 미만) 한 번과 8.2초 간격 한 번이 있다.

#### C. 검은 화면 소스 추적 [확인·추정]

**경로(P1·legacy 공통)**
1. `commit()`/`undo()` → `pauseForEdit()`
2. `timelineChanged()` → generation 증가
3. 비동기 작업: 계획 → (P1이면 선택) → 새 `AVPlayerItem` → `player.replaceCurrentItem(with:)`
4. 재생 헤드로 정확 탐색 → `appliedGeneration` 적용 → `releaseStillIfDue`

**덮개가 없다 [확인]**
- 이전 화면을 유지하는 무대(stage)는 변형만 바뀐 편집(`stillRebuild`)과 변형 끌기 끝에서만 쓴다. 자르기·되돌리기는 `beginStill`을 부르지 않는다.
- 프리뷰 보기·무대·캔버스의 바탕은 검정이다. 무대의 목적은 주석대로 "새 항목이 표시될 준비가 될 때까지 마지막 화면을 유지해 검정이 비치지 않게" 하는 것이다.

**이전 측정 사례 [확인, app/README §18, 2026-10-11]**
- 무대 없이 항목을 바꾸던 이전 변형 경로에서 4 ms 표본 검사가 빈 화면(무대 없음, `isReadyForDisplay` 거짓)을 51–52/321–324개 셌다.
- 고칠 때 무대를 변형 편집에만 적용했다. 자르기·되돌리기는 그 자체 검사(`EditFixSelfTest`) 대상이 아니다.

**T219 시간 [확인, P1만]**
- 교체 뒤 합성기 생성은 -1~-0.3 ms(교체 호출 안)다.
- normalizer 시작: B1 +28–31 ms, B2 +31–64 ms
- 첫 렌더 끝: B1 중앙값 +48.6 ms(47.5–51.7), B2 중앙값 +68.7 ms(50.2–83.8)
- 첫 화면은 첫 렌더 끝보다 먼저 보일 수 없다. 실제 표시(`isReadyForDisplay`, 화면 출력)는 기록하지 않았다. **검은 화면 지속 시간은 측정하지 않았다.**
- legacy는 프레임 이벤트가 없어 시간 근거가 없다.

**공통과 경로별 [추정]**
- 공통: 덮개 없는 항목 교체
- P1에만 있는 것: 항목마다 합성기와 CIContext 초기화(D1 약 15.6 ms)와 첫 렌더(약 3.5 ms)가 이 구간 안에 들어간다. 구간을 늘릴 수는 있지만 만들지는 않는다.
- legacy에서도 검은 화면이 보고됐으므로 P1 고유 원인이 아니다.

**가장 가능성 높은 원인 [추정]**
- 새 항목이 표시 준비될 때까지 덮개 없이 검정 바탕이 보이는 교체 구간이다.
- 소스로 확인한 메커니즘과 이전 측정 사례가 근거다.
- T219에서는 준비 시각·빈 화면 표본을 기록하지 않아 증명하지 못했다.

**증거 공백**
- B1(P1 정지, 약 48 ms)에서는 이상 보고가 없었는데 B3(legacy 정지)와 B2는 보고됐다. 지각, 주의, 장면 내용 등 이유를 증거로 가릴 수 없다.

**회귀 주의(교정 설계 시)**
- 무대는 재생 헤드 원본 프레임을 디코딩해야 하며, 무대가 뜨기 전에는 항목을 바꾸지 않는다(편집 반영 지연이 늘 수 있음).
- 무대 그림은 합성기와 색·경계가 조금 다르다(채널 차 최대 8).
- 탐색 정착 계약(무대 상태를 정착 조건에 포함)과 A-010 프레임 0 문제와 엮인다. 이 조건들을 흔들지 않아야 한다.

#### D. L-4 해석 [확인·추정]

- 초과 설치는 실제 편집 명령이다. 피할 수 있는 내부 재구성이 D1/D3 횟수를 부풀렸다는 증거는 없다.
- 자르기·되돌리기는 영상 입력을 바꾸므로 자막 전용 갱신 경로를 쓸 수 없다. 편집마다 전체 재구성 1회가 현재 설계다.
- 설치 시점 footprint는 단계 안에서 일정한 범위에 머물렀다(B1 24회 동안 약 175–178 MiB). 세션 안의 누적 증가는 보이지 않았지만 누수가 없다는 증명은 아니다.
- CIContext 공유는 공통 검은 화면 메커니즘을 없애지 않는다(legacy도 검정). **비공유 유지**, 공유·최적화는 미룬다.

#### E. 파일 선택 UX 결함 후보 [확인·추정, 원인 미지정]

- **소유자 보고:** 파일 선택 창에서 미디어를 고를 수 없었고, ⌘⇧G 경로 붙여넣기도 되지 않았다. 미디어 목록 가져오기 → 타임라인 끌기로 우회했다.
- **로그 [확인]:**
  - 20:22:07.888 `open requested fromRecent=false`. 이것은 **프로젝트 열기** 창이다(`.ontheframe`만 고를 수 있어 미디어는 설계상 선택 불가). 20:22:08.896에 취소됐다.
  - 20:22:10부터 두 번째 `NSOpenPanel`이 떠 있었다(종류 기록 없음).
  - 20:23:36 가져오기가 성공했다(files=1).
- **가설(미검증):**
  1. 가져오기 대신 프로젝트 열기 창에 들어갔다.
  2. 경로 이동 시트의 붙여넣기가 다른 이유로 막혔다.
- 가져오기 재설계로 넓히지 않는다.

#### F. 다음 작업 [제안, 미승인]

**우선순위:** ① 검은 화면(사용자에게 보이고 P1·legacy 공통) ② 파일 선택 UX(우회 가능) ③ 초과 설치(앱 결함 증거 없음. 다음 실행에서 KeyTrace로 귀속 가능)

**task 221 제안 — 검은 화면 재현 자체 검사 추가(DEBUG 자체 검사 코드와 문서만, 빌드·실행 없음)**
- `EditFixSelfTest`의 기존 4 ms 빈 화면 표본 정의(`!isShowingStill && !(isReadyForDisplay && currentItem != nil)`)를 그대로 쓴다.
- 생성 fixture에서 자르기·되돌리기를 정지 상태와 재생 중, P1 대상과 legacy 대상에 대해 각각 N회 실행한다.
- 기록: 빈 표본 수, 교체 수, 교체 → `isReadyForDisplay` 참까지의 시간
- 제품 경로는 바꾸지 않는다.
- 수락 기준
  - 컴파일 없이 소스 리뷰로 범위 확인
  - 이후 별도 승인으로 guarded 빌드 1회 + 자체 검사 1회
  - 판정: REPRODUCED(빈 표본 > 0)이면 원인 확인, NOT_REPRODUCED면 가설 재검토
  - 결과 전에 교정을 확정하지 않는다.
- 이후 교정 후보(별도 승인): 자르기·되돌리기에도 마지막 화면 덮개를 쓴다(무대 확장 또는 현재 화면 보존). 회귀 계약은 기존 `B.inspectorNoBlank`·`B.dragNoBlankNoReplacement` 유지, 탐색 정착·A-010 비악화, 편집 반영 지연 측정이다.

**소유자 조작 시험이 다시 필요할 때**
- 실제 영상은 이번과 다른 것을 쓰고, 통제 비교에는 고정 fixture를 함께 쓴다.
- 귀속이 필요하면 `-OTFKeyTrace`를 계약에 넣는다.

**유지:** P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, L-4 MEASURED_RECORD, L-4 성능 수락 PENDING, D-020 변경 없음, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED. 알려진 픽셀·색 실패 4개, A7, A14, 수명 주기 감사 의무, G4를 그대로 둔다. 저장공간 기준(30 조사 / 35 소유자 검토 / 39.25 guard)도 유지한다.

### 0.49 Split/Undo 빈 화면 재현 자체 검사 구현 (task 221, 2026-12-06) [DEBUG 자체 검사 구현 · 미컴파일 · 미실행]

**근거 표기:** [승인] 소유자 승인, [소스] 이번에 쓴 소스, [제안] 미승인

**한 것과 하지 않은 것:** DEBUG 자체 검사 소스와 문서만 바꿨다. 컴파일, typecheck, 빌드, 시험, 앱 실행, fixture 생성, 미디어 변경, 정리·삭제, 스테이징·커밋·push는 하지 않았다. 제품 동작은 바꾸지 않았다. **재현은 아직 하지 않았고, 원인도 확정하지 않았다.**

#### A. 소유자 결정 [승인]

- task 220 조사 결과를 수락한다. 검은 화면 원인은 **UNCONFIRMED**로 둔다.
- 초과 재구성 조사는 종료한다. 명령 귀속은 계속 알 수 없음으로 둔다.
- CIContext 비공유를 유지한다. 파일 선택 UX는 별도 백로그로 둔다.

#### B. 바뀐 파일 [소스]

| 파일 | 변경 | SHA-256 |
| --- | --- | --- |
| `app/OnTheFrame/BlankReproSelfTest.swift` | 새 파일(미추적), 전체가 `#if DEBUG` | `056635e82ebb6e12cb875dba845f211718c0990fdb8f449350d8806b70fc543c` |
| `app/OnTheFrame/OnTheFrameApp.swift` | DEBUG 진입 분기 4줄(기존 `#if DEBUG` 자체 검사 분기 안, `-OTFEditFixTest` 바로 뒤) | 이전 `f639f6d8…` → `0ca70a3b0d400a71d8c4dacbacb4aef68550bc219be2860da2dd59de399728de` |

- **고정 소스 11개 중 `OnTheFrameApp.swift` 하나의 기준 해시가 바뀐다.** 나머지 10개는 그대로다. task 222 빌드의 고정 소스 목록은 이 새 해시를 쓴다.
- Xcode 대상은 폴더 동기화 그룹이라 프로젝트 파일 변경이 없다.
- `ProjectStore.legacyTwoLaneEntryPoints`에는 넣지 않았다. 목록 주석대로 새 시험은 기본 여섯 레인 제품 경로를 쓴다.
- `EditFixSelfTest`, `ProjectStore`, 제품 경로, 기존 기대값은 바꾸지 않았다.

#### C. 실행 방식과 명령 경로 [소스]

- **활성화:** `open -n -W -a OnTheFrame.app <폴더> --args -OTFBlankReproTest -OTFProductionPreviewP1`
  - P1 플래그가 꺼져 있으면 모든 작업을 NOT_RUN으로 기록하고 끝낸다.
  - `-OTFPreviewDiagnostics`를 켰는지도 기록한다. 기본 계약은 꺼짐이다(관찰자 효과를 피하기 위해).
- **입력:** `<폴더>/sources/br-SD709.mp4`(P1 적격), `br-SD601.mp4`(legacy, unsupportedPrimaries)
- **출력:** `<폴더>/blankrepro-result.json`을 쓰고 앱을 끝낸다.
- **명령 경로:** ⌘K(키 코드 40), ⌘Z(6), Space(49)를 `LaneSelfTest.key`로 앱 이벤트 큐에 보낸다. 메뉴 단축키·KeyRouting·`commit`/`undo`·`pauseForEdit` 경로를 그대로 탄다.
  - 앱을 활성화할 수 없을 때는 `LaneSelfTest.directKey`처럼 같은 저장소 동작(`splitAtPlayhead`, `undo`, `togglePlay`)을 부른다. 작업마다 `inputMode`로 기록한다.
- **준비 단계에 쓰는 것:** 선택(`select`)과 위치(`seek`)만 쓴다. 타임라인을 직접 바꾸지 않는다.
- 재생 상태 작업은 실제 재생 중에 명령을 보낸다. 그 뒤 앱이 재생을 멈추는 것(pause-for-edit)은 바꾸지 않는다.

#### D. 재현 행렬과 횟수 [소스]

| 경로 | 상태 | 작업 | 횟수 |
| --- | --- | --- | --- |
| P1 | 정지 | Split | 5 |
| P1 | 정지 | Undo | 5 |
| P1 | 재생 | Split | 5 |
| P1 | 재생 | Undo | 5 |
| legacy | 정지 | Split | 5 |
| legacy | 정지 | Undo | 5 |
| legacy | 재생 | Split | 5 |
| legacy | 재생 | Undo | 5 |

- **기대 목록:** 측정 작업 40개(조합 8개 × 5)
- **횟수 근거:** T219 대조군 5회, `EditFixSelfTest` B의 작은 고정 반복(이동 8회)과 같은 규모다. 최악 시간은 작업마다 0.2 + 5 + 0.3초로 제한된다.
- **반복 1회:** Split 하나를 잰 뒤, 그 Split이 실제로 적용됐을 때만 Undo 하나를 잰다(적용되지 않았으면 Undo는 NOT_RUN).
- **정지 상태:** 클립을 선택하고 프레임 60·105·150·195·240(반복마다 하나)으로 이동한다. 적용·준비를 기다린 뒤 측정한다.
- **재생 상태:** 프레임 30에서 Space를 누른다. 실제 재생(`isPlaying`, `timeControlStatus == .playing`, rate > 0)을 300 ms 이상 확인한 뒤 측정한다. Undo 앞에서도 다시 재생한다.

#### E. 표본과 관측 경계 [소스]

- **빈 표본 정의(기존과 같음):** `!isShowingStill && !(isReadyForDisplay && currentItem != nil)`. 무대가 없고 준비가 안 됐거나 항목이 없는 경우를 센다.
  - 4 ms 주 실행 루프 타이머로 표본을 뜬다. 작업마다 원시 표본을 최대 3,000개 보관한다.
- **창(사전 고정)**
  1. 사전 창 200 ms
  2. 명령
  3. 완료 조건까지(제한 5초): generation 증가, `appliedGeneration == generation`(탐색 완료 포함), 무대 없음, 준비됨, 현재 항목이 명령 전 항목과 다름
  4. 사후 창 300 ms
- **작업마다 기록하는 것**
  - 기대·전·후 렌더링 경로
  - 명령 시점 재생 상태(`timeControlStatus`, rate, 사전 창 동안 진행한 미디어 시간)
  - 명령 전후 generation·appliedGeneration, 항목 교체 수(`itemReplacements`), 버린 오래된 재구성 수
  - 클립 수와 작업 효과
  - 단조 시각: 사전 창 시작, 명령, 항목 교체(KVO), 적용, 완료, 끝
  - 표본 수, 빈 표본 수(사전 창과 명령 뒤를 따로), 가장 긴 연속 빈 표본과 그 표본 간 길이, 첫·마지막 빈 표본 시각
  - 표본 간격 최소·중앙값·최대, 무대 표본 수, 준비 KVO 순서, 항목 KVO 변경 수
  - 교체 → 준비 지연(KVO 기준과 표본 기준), 원시 표본 배열
- **이전 화면과 혼동하지 않는 규칙:** 준비 상태는 교체 뒤 한 번 거짓으로 관측되고 그 뒤 새 항목이 현재일 때 참이 된 경우에만 새 항목 것으로 본다(`newItemReadyConfirmed`). 그렇지 않으면 지연을 기록하지 않는다.
- **한계**
  - 표본 수로 검은 화면 지속 시간을 계산하지 않는다.
  - `isReadyForDisplay`는 표시 준비의 대리 지표이며 물리 화면 출력이 아니다.
  - 주 스레드가 막히면 표본 간격이 벌어진다(50 ms 초과는 창 불완전).
  - P1 합성기 취소 이벤트는 이 검사가 보지 못한다(`-OTFPreviewDiagnostics` 로그에서만).

#### F. 판정 [소스]

- **작업별**
  - **REPRODUCED:** 사전 조건이 유효하고 명령 뒤 빈 표본이 1개 이상이다. 사전 조건은 경로 일치, 요청 상태 일치(재생이면 실제 재생과 미디어 진행 0.1초 이상, 정지면 rate 0), 사전 창 빈 표본 0, 명령 전 정착이다. 보조 문제는 `flag:`로 함께 남기며 관측한 빈 화면을 숨기지 않는다.
  - **NOT_REPRODUCED:** 사전 조건이 유효하고, 창이 완전하고, 빈 표본이 0이다. 창이 완전하다는 것은 다음이 모두 맞는다는 뜻이다: 시간 제한 안 완료, 최대 간격 ≤ 50 ms, 표본·이벤트 잘림 없음, 효과 적용, 교체 1, generation +1, 오래된 재구성 0, 교체 KVO 있음, 새 항목 준비 확인.
  - **INCOMPLETE:** 그 밖의 모든 경우(사유 목록 포함)
  - **NOT_RUN:** 준비 실패(창 없음, P1 플래그 꺼짐, 가져오기 실패, 경로 불일치)나 앞선 Split 미적용
- **조합별:** 하나라도 REPRODUCED면 REPRODUCED. 5개 모두 NOT_REPRODUCED면 NOT_REPRODUCED. 모두 NOT_RUN이면 NOT_RUN. 그 밖은 INCOMPLETE.
- 재현은 시험 인프라 실패가 아니다. 이 결과 파일은 pass/fail 검사 목록이 아니다.

#### G. 정적 검토 [소스 리뷰, 컴파일 안 함]

- **격리:** 새 파일 전체가 `#if DEBUG`이고, 진입은 명시 인수뿐이다. 진입 분기는 기존 DEBUG 분기 안에 있다. 제품 코드 호출은 기존 공개·DEBUG 접근자와 명령 처리기만 쓴다.
- **행렬:** 8개 조합 × 5가 모두 있다. 실패 시에도 작업 단위로 NOT_RUN을 남겨 목록이 빠지지 않는다.
- **명령 경로:** 키 이벤트 또는 같은 저장소 동작이다. 타임라인을 직접 바꾸지 않는다.
- **동시성:** KVO 기록기는 잠금을 쓰는 Sendable 클래스이고, 표본기는 기존 `Sampler`와 같은 타이머·`MainActor.assumeIsolated` 패턴이다. 완료 대기 클로저의 겹친 접근을 피했다(`g0`).
- **메모리:** 원시 표본 3,000개/작업, KVO 이벤트 256개/작업으로 제한한다(초과분은 잘림 수로 기록).
- **기존 기대값:** `B.inspectorNoBlank`, `B.dragNoBlankNoReplacement`, 탐색 정착, A-010, 수명 주기 검사를 바꾸지 않았다(파일 불변).
- **남은 위험**
  - Swift 5 엄격 동시성에서 새 경고가 날 수 있다. task 222에서 분류하며, 새 경고는 중지 조건이다.
  - KVO 콜백 스레드는 실행 전에 알 수 없다.
  - 항목 식별은 `ObjectIdentifier`로 한다. 새 항목이 이전 항목 해제 전에 만들어지므로 주소 재사용 위험은 낮지만 0은 아니다.
  - 재생 시작이 `waiting` 상태에 머물면 해당 작업은 INCOMPLETE가 된다.

#### H. fixture 요구와 생성 절차 [제안, 생성 안 함]

- **요구:** H.264, 640×480(1920×1080에 정수 배치), 30 fps, 8비트 4:2:0, 제한 범위, colr nclx 명시, **12초(360프레임) 이상**
  - P1용: BT.709/709/709
  - legacy용: SMPTE-C/709/601
- **절차 제안:** 기존 독립 생성기 `Results/SpExportE4d-IndColor-20261127-01/gen_ipcm.py`(stdlib만 씀)를 고치지 않고 실행한다.
  - 명령: `python3 -I -B gen_ipcm.py <새 Results 폴더>/sources br- 360` → `br-SD709.mp4`, `br-SD601.mp4`(+ 참조 yuv, reference.json)
  - 예상 크기는 약 0.65 GiB(mp4 약 167 MB ×2, yuv 약 166 MB ×2)다. 관리 기준상 정상 구간이다.
  - 생성 뒤 해시를 기록하고, `check-media219.py`로 P1·legacy 예측을 확인한다.
- 이후 소유자 수동 검증에는 이번과 다른 실제 영상과 고정 fixture를 함께 쓴다.

#### I. 다음 작업 계약 [제안, 미승인]

**task 222 — guarded DEBUG 빌드 1회**
- task 217의 절차와 명령을 그대로 쓴다. ID는 `DerivedData/SpExportE4d-BlankReproBuild-T222-01`, `Results/SpExportE4d-BlankReproBuild-T222-01`이다.
- guard: 컴파일러 1280 MiB, 예측 1536 MiB, 트리 2.7 GiB, 1 compiler, pressure, 39.25 GiB
- 고정 소스는 11개 + 새 파일 1개 = 12개이고, `OnTheFrameApp.swift`는 새 해시를 쓴다.
- 경고 비교: T217(41줄/31종)과 비교한다. `ProjectStore` 위치는 그대로고, `OnTheFrameApp.swift`에는 기존 경고가 없다. **새 파일이나 분기에서 새 경고가 나면 BUILD_SUCCEEDED_REVIEW_REQUIRED 또는 중지다.**
- 산출물 확인: 실행 파일·dylib 해시, 서명·entitlement, `-OTFBlankReproTest` 문자열과 `BlankReproSelfTest` 기호
- 재시도하지 않는다. 앱은 실행하지 않는다.

**task 223 — 격리 재현 실행 1회**
1. fixture 생성(H, 별도 승인 항목)
2. runtime gate(T222 해시·서명·고정 소스 12/12)
3. 자체 검사 실행 1회: `-OTFBlankReproTest -OTFProductionPreviewP1`(진단은 끔), 레이아웃 suite 격리
4. 감시: 0.5초 RSS, 트리 2.7 GiB, pressure, 저장공간, 상한 600초, 검증한 PID만 TERM 다음 KILL, 재시도 없음
5. 판정: 결과 JSON의 조합별 결과를 그대로 보고하고, 원시 표본을 보존한다.

- REPRODUCED는 대리 지표상 재현일 뿐 원인 확정이 아니다. NOT_REPRODUCED면 T219 소유자 관찰과의 차이를 다시 검토한다.
- 앱이 활성 상태를 유지해야 이벤트 경로가 검사된다. 실행 중에는 사용자가 다른 앱을 앞으로 가져오지 않는다. 직접 경로로 바뀌면 기록된다.

**유지:** P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, L-4 MEASURED_RECORD, L-4 성능 수락 PENDING, CIContext NON_SHARED, D-020 변경 없음, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED. 알려진 픽셀·색 실패 4개, A7, A14, 수명 주기 감사 의무, G4, 저장공간 기준을 그대로 둔다.

### 0.50 재현 자체 검사 guarded DEBUG 빌드 (task 222, 2026-12-06) [BUILD_SUCCEEDED · 실행 안 함]

**근거 표기:** [승인] 소유자 승인, [빌드] 이번 빌드의 증거, [제안] 미승인

**한 것과 하지 않은 것:** guarded DEBUG 빌드 1회와 산출물 정적 확인, 문서 갱신만 했다. 소스 변경, 별도 typecheck, 시험, 앱 실행, Release 빌드, fixture 생성, 미디어 변경, 재시도, 스테이징·커밋·push는 하지 않았다. **바이너리에 포함됐다는 것은 실행 정확성의 증거가 아니다.** 검은 화면은 재현하지 않았고 원인은 UNCONFIRMED이다.

#### A. 소유자 결정 [승인]

- task 221 구현과 정적 검토를 수락한다.
- 다음은 유지한다: 8개 조합 × 5회, 40개 작업 목록, 키 입력과 직접 호출 결과의 구분, 표본 방식과 물리 화면 한계.

#### B. 절차와 사전 점검 [빌드]

- **절차:** task 217 스크립트를 식별자만 바꿔 복사했다.
  - `build222.zsh`는 추가로 새 자체 검사 파일을 소스 스냅샷에 넣는다.
  - `preflight222.zsh`는 task 221 상태를 기대값으로 쓴다.
  - 차이는 증거 폴더의 `copy-diff-*.txt`에 있다.
- **xcodebuild 명령:** task 217과 같다. Debug, arm64, `-jobs 1`, 인덱스 끔, batch 끔, `-j1`, `DEBUG OTF_IMAGE_IMPORT`, ad hoc 서명, 같은 번들 식별자.
- **사전 점검: PASS**
  - HEAD `f5b42093`, staged 0, git 상태 18항목 일치
  - 고정 소스 12/12(새 파일 `056635e8…`, `OnTheFrameApp.swift` `0ca70a3b…`)
  - T211 대비 차이는 문서화된 3개뿐이고, T219 대비 추적 Swift 차이는 `OnTheFrameApp.swift` 하나다.
  - 설정·guard·`.claude`·frozen V3.2 불일치 0, T192·T211·T217·T219·T220 manifest 불일치 0
  - DerivedData 없음, 외부 APFS 정상, 충돌 프로세스 0, 메모리 압력 정상

#### C. 결과 [빌드]

| 항목 | 값 |
| --- | --- |
| 판정 | **BUILD_SUCCEEDED** (빌드 호출 1회, 종료 0, 오류 0, guard 중지 없음) |
| 시간 | 194초 (T217도 194초) |
| 컴파일러 RSS 최대 | 1225.7 MiB (한도 1280 MiB, T217 1235.6 MiB) |
| 트리 RSS 최대 | 1.81 GiB (한도 2.7 GiB), 컴파일러 최대 1개, 표본 376개 |
| 저장공간 | 관리 영역 +381 MiB, 합계 20.55 GiB (조기 중지 39.25 GiB, 조사 기준 30 GiB 미만) |
| 경고 | 41줄/31종. T217과 정규화 차이 0, 위치 차이 0, **새 경고 0** |

- **컴파일 포함:** `BlankReproSelfTest.swift`의 SwiftCompile이 빌드 로그에 있다(SwiftCompile 276줄, T217 274줄).
- **산출물(정적 확인)**
  - 자체 검사 문자열과 기호는 `OnTheFrame.debug.dylib`에만 있다. 확인한 것: `-OTFBlankReproTest`, `blankrepro-v1`, 판정 4종, fixture 이름, 입력 방식 표기, 빈 표본 정의, `run`·`measure`·`analyse`·`classify`·`combine`·`finish`·`startPlayback`.
  - L-4 D1–D5 계측 문자열도 유지된다.
  - 서명: strict 검증 통과(ad hoc). entitlement는 T217과 같다.
- **해시**
  - 실행 파일 `94514b1706dcb8380186fed1daeed34693d03c533cec11af98215b608a630eab`
  - debug dylib `800fc3bb6db609bbc56c38004e695ea8e621382ca831833b47df5d4e5e297f3b`
  - 소스 스냅샷 331개와 연결된다.
- **사후 무결성:** 고정 소스 12/12, 스냅샷 0/331, 보호 파일 0, manifest 0, git 상태 불변. T192·T217 앱은 보존됐다.
- **증거:** `Results/SpExportE4d-BlankReproBuild-T222-01/`. manifest는 56개 파일이며 SHA-256은 `57326554869ed6ecb40ad9752195dba5fe9ff8c140516792fcd83390515d55e1`이다.

#### D. task 223 제안 — fixture 생성과 격리 재현 실행 1회 [제안, 미승인]

1. **fixture:** 새 폴더 `Results/SpExportE4d-BlankRepro-T223-01/`의 `sources/`에 기존 생성기를 고치지 않고 실행한다.
   - 명령: `python3 -I -B gen_ipcm.py <sources> br- 360` → `br-SD709.mp4`, `br-SD601.mp4`(12초, 640×480 IPCM, colr nclx), 약 0.65 GiB
   - 해시를 기록하고 P1·legacy 적격 예측을 확인한다. 예측이 맞지 않으면 실행하지 않는다.
2. **runtime gate:** T222 실행 파일 해시와 서명, 고정 소스 12/12, frozen을 확인하고 runtime 폴더가 없어야 한다.
3. **실행 1회:** `open -n -W -a <T222 앱> <폴더> --args -OTFBlankReproTest -OTFProductionPreviewP1`(진단 끔), 레이아웃 suite는 격리한다.
   - 상한 600초, 0.5초 RSS 표본, 트리 2.7 GiB, 메모리 압력, 저장공간 감시
   - 중지 시에는 검증한 PID만 TERM 다음 KILL로 끝낸다. 재시도하지 않는다.
   - 실행 중에는 다른 앱을 앞으로 가져오지 않는다(키 입력 경로 유지).
4. **보고:** 다음을 그대로 보고한다.
   - 40개 작업과 8개 조합의 판정
   - `inputMode`(key-event / direct-store-action) 분리
   - 실제 렌더링 경로와 재생 상태 확인 결과
   - 실제 표본 간격
   - 원시 표본과 한계

**해석 규칙:** 준비 상태 기반 빈 화면 대리 지표는 물리 화면 표시의 직접 증거가 아니다. REPRODUCED는 원인 확정이 아니고, NOT_REPRODUCED는 완전한 관측 구간에서만 성립한다.

**유지:** P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, L-4 MEASURED_RECORD, L-4 성능 수락 PENDING, CIContext NON_SHARED, 검은 화면 원인 UNCONFIRMED, D-020 변경 없음, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED. 알려진 픽셀·색 실패 4개, A7, A14, 수명 주기 감사 의무, G4, 과거 회귀 판정을 그대로 둔다.

### 0.51 Split/Undo 빈 화면 자동 재현 실행 (task 223, 2026-12-06) [40/40 REPRODUCED(대리 지표) · 원인 미확정]

**근거 표기:** [승인] 소유자 승인, [실행] 이번 실행 증거, [해석] 증거에서 끌어낸 추론(확정 아님), [제안] 미승인

**한 것과 하지 않은 것**
- 한 것: fixture 생성 1회, T222 DEBUG 앱 자동 실행 1회, 결과 재검증, 문서 갱신.
- 하지 않은 것: 소스 변경, 재빌드, 재시도, 삭제, 스테이징·커밋·push, 제품 교정.

#### A. 소유자 결정과 삭제 사건 [승인]

- task 222 빌드와 정적 검증을 수락한다.
- **삭제 사건:** task 222 산출물 검사 중 작업자가 직접 만든 임시 문자열 덤프 2개(`tmp/`)를 사용 직후 지웠다. 기존 증거에는 영향이 없었다고 보고됐다.
- **재발 방지(의무):** 새로 만든 임시 덤프와 작업 증거도 지우지 않는다. 작업별 실행 스크립트에는 자동 정리 단계를 넣지 않는다.
- task 223 스크립트에는 `rm`이 없다.
- 덮어쓰기는 1건 있었다. ffprobe를 잘못 호출해 생긴 한 줄 오류 출력을 올바른 결과로 덮어썼고, 증거 폴더의 `frame-count-NOTE.txt`에 기록했다.

#### B. fixture [실행]

- 기존 생성기 `gen_ipcm.py`를 고치지 않고 1회 실행했다(`br- 360`). SHA-256은 기록값 `d15f76b5…`와 같다.
  - 21.3초, 최대 RSS 1.12 GiB, 관리 저장공간 +0.62 GiB

| 파일 | SHA-256 | 속성 | 예측 → 실제 경로 |
| --- | --- | --- | --- |
| `br-SD709.mp4` | `5b0e4e0b336eb1909878642c116fb1e53b682a233706e33be7e06ccab208951a` | 12.0초, 360프레임, H.264 Constrained Baseline 640×480, 30 fps, 4:2:0 8비트 제한 범위, BT.709/709/709 | P1 → `sharedFrameP1` |
| `br-SD601.mp4` | `1a6e4b08496cfb6e8830d0894e1411c291bd75948aac22724c50cfd9553cedff` | 같은 형식, SMPTE-C/709/601 | legacy → `legacyIneligible(unsupportedPrimaries)` |

- 생성기 부산물(참조 yuv 2개, reference.json)은 `sources/`에 보존했다.
- fixture는 읽기 전용으로 두었고, 실행 전후 해시가 같다.

#### C. 실행 [실행]

- **사전 점검·runtime gate:** PASS. 확인한 것: 고정 소스 12/12, T222 스냅샷 0/331, 실행 파일 `94514b17…`·dylib `800fc3bb…`, strict 서명, entitlement, manifest 6개, 충돌 프로세스 0, 메모리 압력 정상.
- **실행 1회**
  - `open -n -W -a <T222 앱> <증거 폴더> --args -OTFLayoutReset -OTFLayoutSuite dev.ontheframe.test.blankrepro-T223 -OTFBlankReproTest -OTFProductionPreviewP1`
  - argv는 계약과 일치했고 인스턴스는 1개였다. 진단 플래그는 끄고, KeyTrace는 쓰지 않았다.
- **결과**
  - 37.6초에 앱이 스스로 종료했고 guard 중지는 없었다.
  - 트리 RSS 최대 506 MiB, 충돌 보고 0
  - 관리 저장공간 21.17 GiB (조사 기준 30 GiB 미만)

#### D. 결과 [실행]

**세션 완전성과 입력 경로**
- 40개 작업이 모두 실행됐다. INCOMPLETE 0, NOT_RUN 0, 보조 flag 0이다.
- **40개 모두 키 이벤트 경로**로 실행됐다(direct-store-action 0). 따라서 이번 실행은 키 입력 경로 범위를 포함한다.

**행렬**

| 경로 | 상태 | Split | Undo |
| --- | --- | --- | --- |
| P1 | 정지 | REPRODUCED 5/5 | REPRODUCED 5/5 |
| P1 | 재생 | REPRODUCED 5/5 | REPRODUCED 5/5 |
| legacy | 정지 | REPRODUCED 5/5 | REPRODUCED 5/5 |
| legacy | 재생 | REPRODUCED 5/5 | REPRODUCED 5/5 |

**경로와 재생 상태**
- 모든 작업에서 실제 설치 경로가 기대값이었고, 전후가 같았다.
- 재생 작업은 명령 시점에 실제로 재생 중이었다(`playing`, rate 1, 사전 창 동안 미디어 약 0.2초 진행). 명령 뒤에는 모두 정지했다(pause-for-edit 유지).
- 정지 작업은 rate 0이었다. 정지 Split 10개 중 9개는 위치 이동(seek)이 사전 창 안에서 끝났고, 명령 전 정착 조건은 모두 충족했다.

**작업 단위 공통 관측**
- 효과 적용, generation +1, 항목 교체 1회, 버린 재구성 0
- 시간 초과·잘림·KVO 유실 0
- 새 항목에서 준비 상태가 거짓이 된 뒤 다시 참이 되는 것을 관측했다.

**빈 표본(명령 뒤)**

| | 빈 표본 수 | 가장 긴 연속 빈 표본의 표본 간 길이 | 교체 → 준비(KVO) 중앙값 | 명령 → 교체 중앙값 | 명령 → 완료 중앙값 |
| --- | --- | --- | --- | --- | --- |
| P1 (20) | 7–9 (중앙값 8) | 23.6–32.2 ms | 36.2 ms | 23.4 ms | 75.6 ms |
| legacy (20) | 2–4 (중앙값 3) | 4.2–12.0 ms | 17.9 ms | 22.9 ms | 75.2 ms |

- **빈 표본 224개 모두 같은 형태다:** 새 항목이 현재 항목이고 `isReadyForDisplay`가 거짓이다.
  - 항목 없음 0, 무대 0, 사전 창 빈 표본 0
  - 첫 빈 표본은 교체 후 3.6–9.1 ms에 나타났다.
- **표본 간격:** 중앙값 4.0 ms, p99 약 13 ms, 최대 28.9 ms(P1)·29.9 ms(legacy)로 유효 한도 50 ms 안이다.
- **재검증:** 원시 표본으로 빈 표본 수와 판정을 다시 계산했다. 불일치 0(`analysis/analyze223.py`).

#### E. 해석과 남은 공백 [해석]

**지지되는 가설:** task 220의 추정(덮이지 않은 `replaceCurrentItem` 틈)과 맞는 증거다.
- 편집마다 새 `AVPlayerItem`으로 바뀐다. 새 항목의 첫 프레임이 표시 준비될 때까지 준비 상태가 거짓이고, 무대가 덮지 않는다.
- 경로·상태·작업과 관계없이 항상 생긴다.
- P1에서 약 2–3배 길다. 이는 P1 합성기 첫 렌더 비용(T219/T220의 설치 → 첫 렌더 중앙값 49–69 ms)과 같은 방향이다.

**확정하지 않은 것**
1. 실제 화면에 검게 보였는지, 얼마나 오래였는지는 확정하지 않는다. 대리 지표이며 4 ms 표본으로 계산하지 않는다. 소유자가 T219에서 본 관찰과 일치할 뿐이다.
2. 준비 상태가 거짓인 동안 레이어가 검은 배경을 보이는지, 이전 프레임을 유지하는지는 직접 관측하지 않았다.
3. P1과 legacy 차이의 원인을 분해하지 않았다(합성기 준비, 첫 렌더, 디코더).
4. 짧은 640×480 IPCM fixture 한 종류만 썼다. 실제 영상과 긴 타임라인에서의 크기는 측정하지 않았다.
5. 따라서 **원인은 UNCONFIRMED**이다.

#### F. 다음 제안 — task 224 [제안, 미승인]

**가장 작은 다음 작업:** 제품 코드를 바꾸지 않는 읽기 전용 교정 설계안 작성.
- 기존 무대(still-cover)를 Split/Undo 재구성에도 쓰는 방안과, 새 항목 준비 뒤 교체(사전 준비) 방안을 비교한다.
- 비교 기준: 위험, 기존 검사(`B.inspectorNoBlank`, `B.dragNoBlankNoReplacement`, A-010, 수명 주기)에 미치는 영향, 측정 계약
- 구현과 빌드는 별도 승인이 필요하다.

**선택 항목:** 물리 화면 증거가 필요하면 화면 캡처 측정 계약을 별도로 제안한다. 화면 기록 권한이 필요하므로 소유자 결정 사항이다.

**유지:** P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, L-4 MEASURED_RECORD, L-4 성능 수락 PENDING, CIContext NON_SHARED, 검은 화면 원인 UNCONFIRMED, D-020 변경 없음, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED. 알려진 픽셀·색 실패 4개, A7, A14, 수명 주기 감사 의무, G4, 과거 회귀 판정을 그대로 둔다.

**증거:** `Results/SpExportE4d-BlankRepro-T223-01/`. manifest는 65개 파일이며 SHA-256은 `acaf0c62f4e49b839961c2e724b1ee90b0bd944ec920f0ccb535e0c7081ffff4`이다.

### 0.52 프리뷰 연속성 교정 설계 (task 224, 2026-12-06) [설계 제안 · 미구현]

**근거 표기:** [승인] 소유자 승인, [소스] 소스로 확인한 현재 동작, [측정] T219·T223 측정, [가설] 추론(확정 아님), [제안] 미승인 설계

**한 것과 하지 않은 것:** 읽기 전용 소스·증거 검토와 설계·문서 작성만 했다. 소스 변경, 계측 구현, 컴파일, typecheck, 빌드, 시험, 앱 실행, fixture 생성, 화면 기록, 삭제, 증거 덮어쓰기, 스테이징·커밋·push는 하지 않았다. **결함이 해결된 것이 아니며, 원인도 UNCONFIRMED이다.**

#### A. 소유자 결정 [승인]

- **task 223 수락:** 40/40 대리 지표 재현, 8개 조합, 관측 완전.
- **가설의 지위:** 덮이지 않은 항목 교체 틈 가설은 "지지됨, 확정 아님"으로 둔다.
- **설계 방향:** A안(기존 still-cover 재사용)을 우선한다.
- **화면 기록:** 교정 뒤 실제 영상 수동 확인까지 미룬다.
- **덮어쓰기 사건(task 223):** `frame-count.txt`의 한 줄 오류 출력을 덮어쓴 일을 사건으로 기록한다.
  - **재발 방지:** 증거 파일은 덮어쓰지 않는다. 새 결과는 새 경로에 쓴다. 이미 쓴 파일의 수정본도 새 이름으로 남긴다.
- **유지:** CIContext 비공유, 저장공간·보존 정책

#### B. 현재 still-cover 수명 주기 [소스]

이 경로는 변형 편집(정보 패널 입력, 프리뷰 끌기 놓기)에서만 쓴다. 단계는 다음과 같다.

1. **덮개 준비:** `stillRebuild(from:)` → `beginStill`
   - `InteractivePreview.begin`이 재생 헤드 프레임에 필요한 원본 프레임을 `AVAssetImageGenerator`(오차 0)로 **비동기 디코딩**한다.
   - 캐시 키는 미디어와 원본 프레임이다. 재생 헤드가 바뀌면 캐시를 비운다.
2. **세대 소유**
   - 덮개 요청 전에 `generation += 1`로 진행 중인 재구성을 버린다.
   - `stillRequest`를 늘려 늦게 온 덮개 결과를 버린다.
3. **덮개 표시**
   - `interactive.request(target)`가 목표 상태의 레이어 목록(`CompositionPlanner.layerStack`·`layerTransform`)을 만든다.
   - `PlayerNSView.showStage`가 검정 무대 위 캔버스에 레이어를 놓고, 명시 `CATransaction` 안에서 `stageLayer.isHidden = false`로 바꾼다.
4. **교체는 덮개 뒤에:** 콜백 `done(shown)` 안에서만 `timelineChanged()`를 부른다.
   - `shown`이 참이면 `stillReleaseGeneration = generation + 1`로 정한다.
   - 따라서 항목 교체(`replaceCurrentItem`)는 덮개를 그린 뒤, 비동기 계획(`await CompositionPlanner.plan`)을 거쳐 다음 실행 루프 이후에 일어난다.
5. **해제**
   - 교체 → 오차 0 탐색 완료 → `appliedGeneration = g` → `releaseStillIfDue(g, item:)` → `PlayerNSView.releaseStill(when:)` 순서다.
   - `checkRelease`는 **현재 항목이 그 항목**이고 `isReadyForDisplay`가 참일 때만 무대를 내린다. 준비 KVO가 오면 다시 확인한다.
6. **실패·교체:** 다음 경우에는 무대를 바로 내린다(`dropStill`).
   - 재구성 오류(같은 세대일 때)
   - 빈 타임라인
   - 프로젝트 교체(`replaceProject`)
   - 변경 없는 변형 놓기, Esc
7. **덮개가 없는 경우:** 이미지 타임라인, 지원하지 않는 내용, 프리뷰 호스트나 현재 항목이 없을 때는 덮개 없이 재구성한다.
   - 필요한 원본 프레임이 캐시에 없으면(`drawList` nil) `shown == false`가 되어 덮개 없이 재구성한다. 오늘 동작과 같다.

**Split·Undo·Redo 경로 [소스]:** `commit`·`undo`·`redo` → `pauseForEdit` → `timelineChanged()`가 바로 실행된다. 덮개를 쓰지 않으며, 이것이 T223에서 재현된 틈의 위치다.

- 자막 분할과, 자막·스펙트럼만 바뀐 실행 취소는 항목을 유지하는 경로(`subtitleOnlyRefreshes`)를 탄다. 교체가 없으므로 덮개도 필요 없다.

**확인된 틈과 남은 공백**
- **해제 판단의 한계 [소스]:** 해제 조건의 준비 상태는 레이어 전체의 값이다. 해제를 확인하는 순간 준비 상태가 아직 이전 항목 기준으로 참으로 남아 있는지는 코드가 보장하지 않는다.
  - [측정] T223에서는 교체 뒤 3.6–9.1 ms에 거짓으로 떨어졌고, 해제 확인은 탐색 완료(명령 뒤 약 75 ms) 뒤였다. 다만 이것은 관측일 뿐 보장이 아니다.
- **화면 적용 순서 [가설]:** 덮개를 켠 트랜잭션은 교체보다 앞선 실행 루프에서 커밋된다. 그래서 렌더 서버에서도 교체보다 늦지 않게 보일 것으로 추정한다. 실제 화면에 먼저 보였는지는 확인하지 않았다.
- **시간 상한 없음 [소스]:** 기존 경로에는 해제 시간 상한이 없다. 해제는 준비 상태·실패·교체 사건에만 의존한다.
  - 영상 트랙이 없는 항목(소리만 있는 타임라인)이면 준비 상태가 참이 되지 않아 무대가 남을 수 있다. 변형 경로에서는 도달하지 않지만 Undo·Redo 경로에서는 도달할 수 있다.
  - 이때 무대가 남으면 정지 Spectrum 준비 조건(`!host.isShowingStill`)도 막는다.
- **색·크기 일치 [가설]:** 덮개 그림은 `AVAssetImageGenerator` + Core Animation 경로라서 P1 정규화 출력과 픽셀이 같다는 보장이 없다. 짧은 시간 색이 달라 보일 위험이 있다(A-010 의무와 별개로 측정 필요).

#### C. A안과 B안 비교 [제안]

**A안 — 기존 still-cover를 Split·Undo·Redo에 재사용(권장).** 재구성 전에 목표 상태의 재생 헤드 프레임을 무대에 띄우고, 새 항목이 표시 준비되면 내린다.

**B안 — 교체 전에 새 항목을 미리 준비.**
- 사실관계 [소스·플랫폼 동작]
  - `AVPlayerLayer.isReadyForDisplay`는 그 레이어 플레이어의 현재 항목에만 해당한다.
  - `AVPlayerItem`은 한 플레이어에만 붙고, `readyToPlay`(항목 준비)는 표시 준비가 아니다.
- 따라서 화면에 보이지 않는 두 번째 `AVPlayer`와 `AVPlayerLayer`를 두고, 탐색·표시 준비 뒤 레이어를 바꾸는 이중 버퍼가 필요하다.
- `store.player`는 하나로 가정돼 있다. 시간 관찰, 끝 관찰, 자막 `AVSynchronizedLayer`, Spectrum 재생, 진단 훅이 모두 이 가정에 묶여 있어 구조 변경이 필요하다.

| 기준 | A안: still-cover 재사용 | B안: 교체 전 준비(이중 플레이어) |
| --- | --- | --- |
| 구현 범위 | 작음: 기존 함수 재사용, `ProjectStore`·`PlayerNSView`의 몇 곳 | 큼: 플레이어·레이어 이중화, 소유·관찰 전체 재배선 |
| 정확성 | 덮개는 목표 상태 프레임의 재구성(다른 렌더 경로). 해제 뒤 실제 항목 | 실제 항목의 프레임. 같은 렌더 경로 |
| 지연 | 교체 전에 원본 프레임 디코딩 1회(캐시 적중 시 0)가 더해짐. 측정 필요 | 교체가 표시 준비까지 늦춰짐. 화면은 이전 항목 유지 |
| 메모리·자원 | 재생 헤드 프레임 CGImage 몇 장 | 합성(P1 합성기와 비공유 CIContext 포함)과 디코더가 겹침. 두 항목이 동시에 살아 있음 |
| 오디오 | 영향 없음(편집 시 정지) | 숨은 플레이어 음소거와 교체 시 동기 위험 |
| 수명 주기 | 기존 세대·요청 번호·`dropStill` 재사용 | 두 플레이어의 세대·취소·해제를 새로 설계 |
| 회귀 검증 비용 | 편집 계열 자체 검사 + 재현 검사 | 재생·자막·Spectrum·끝 처리 거의 전체 |

**권장:** A안. B안은 이번 범위 밖이며, A안으로 목표를 이루지 못할 때 다시 검토한다.

참고 A2안(이전 항목에 비디오 출력을 붙여 마지막 표시 프레임을 덮개로 쓰기)은 모든 항목에 출력을 붙이는 새 장치다. 이전 세대 프레임을 유지하는 방식이라 권장하지 않는다.

#### D. 제안 변경 경계 — task 225 [제안]

**`app/OnTheFrame/ProjectStore.swift`**
1. **`splitAtPlayhead()` 클립 분할 분기만:** `commit(…, rebuild: false)`로 적용한다.
   - 타임라인이 실제로 바뀌었고 영상 입력이 바뀌었을 때만 `stillRebuild(from: timeline)`을 쓴다. 덮개를 띄울 수 없으면 기존 `timelineChanged()`로 간다.
   - 자막 분할 분기는 바꾸지 않는다.
2. **`undo()`·`redo()`:** `history` 적용 뒤, 영상 입력이 바뀐 경우만 같은 방식으로 처리한다.
   - 판정: `Self.previewVideoInputs(timeline.excludingMedia(missingUsedMedia)) != appliedVideoSnap`
   - 자막·Spectrum만 바뀐 경우는 기존 항목 유지 경로를 그대로 쓴다.
   - 이유: `stillRebuild`는 generation을 올리고 `stillReleaseGeneration`을 정하므로, 항목 유지 조건을 끄고 불필요한 교체를 만든다.
3. **`stillRebuild(from: timeline)`에 목표 상태를 넘긴다:** 디코딩 대상이 목표 상태 프레임이 되도록 하기 위함이다.
   - 함수 본문은 바꾸지 않는다. 변형 경로는 지금처럼 이전 상태를 넘긴다.
4. **영상이 없는 항목:** 재구성 적용(`appliedGeneration = g`) 시 `plan.hasVideo == false`이면 준비 상태를 기다리지 않고 무대를 내린다.
5. **덮개 중 다른 프레임으로 탐색:** `seek(to:)`가 재생 헤드와 다른 프레임으로 가고, 편집 덮개가 해제 대기 중(`stillReleaseGeneration != nil`, 끌기 아님)이면 `dropStill()` 한다.
   - 덮개 프레임이 더 이상 재생 헤드 프레임이 아니므로 정확성을 우선한다.

**`app/OnTheFrame/ContentView.swift`(`PlayerNSView`)**

6. **준비 상태 소유:** 준비 KVO가 참이 된 시점의 현재 항목을 기록한다(`readyItem`). `checkRelease`는 `readyItem === releaseItem`일 때만 내린다.
   - 교체 뒤 준비가 거짓으로 떨어지지 않고 이어지는 경우(이전 항목 기준의 참)에는 내리지 않는다. 이 경우는 아래 상한으로 정리된다.
   - 이 변경은 변형 경로에도 적용되므로 B 검사의 회귀 검증이 필요하다.

**바꾸지 않는 것:**
- `InteractivePreview`, `CompositionPlanner`, P1/legacy 선택, `SharedFramePreview`, CIContext 구성
- `pauseForEdit` 정책, 오차 0 탐색, D-020, 자막·Spectrum 타이밍
- 다른 편집 명령(삭제·이동·붙여넣기 등). 그 명령을 Undo·Redo하는 것은 Undo·Redo 경로로 덮인다.
- `BlankReproSelfTest`와 기존 시험 기대값

#### E. 세대 소유와 프레임 정확성 규칙 [제안]

- **R1 덮개 내용:** 덮개는 **목표 상태**(편집 뒤 타임라인)의 재생 헤드 프레임만 보인다. 이전 항목 화면은 잡지 않는다.
  - 목표 프레임에 필요한 원본이 없으면 덮개를 띄우지 않는다(오늘 동작으로 되돌아감).
- **R2 순서:** 교체는 덮개 표시 콜백 뒤에만 시작한다(기존 `stillRebuild` 순서 유지). 덮개가 화면에 실제로 보였는지는 검사로 확인한다(G2).
- **R3 소유:** 해제는 `stillReleaseGeneration` 이상의 세대가 적용되고(오차 0 탐색 완료), 그 세대의 항목이 현재 항목이며, 그 항목에 대해 준비 상태가 참이 됐을 때만 한다(규칙 6).
  - 관련 없는 항목이나 이전 항목의 준비 상태로는 내리지 않는다.
- **R4 대체:** 더 새 편집이 오면 generation과 요청 번호로 이전 결과를 버린다. 해제는 가장 새 세대 적용 때 한다(`g >= r`).
- **R5 실제 검정:** 빈틈이나 의도된 검정 프레임이면 덮개는 빈 레이어 목록(검정 무대)이다. 검정을 다른 그림으로 가리지 않는다.
- **R6 영원히 남지 않음:** 덮개는 다음 사건 중 가장 먼저 오는 것에서 내린다.
  - 해제 조건(R3)
  - 재구성 오류
  - 빈 타임라인이나 이미지 경로
  - 영상 없는 항목(D-4)
  - 다른 프레임 탐색(D-5)
  - 프로젝트 교체·새 프로젝트·닫기(`replaceProject`의 `dropStill`)
  - 시간 상한(R7)
- **R7 시간 상한 [소유자 결정 필요]:** 사건으로 정리되지 않는 경우(준비 상태가 끝내 오지 않는 경우)를 위한 시간 상한이 필요하다.
  - 숫자는 정하지 않는다. task 225 구현은 이 값을 이름 있는 상수 하나로 두고, 값은 소유자 결정 전까지 정하지 않는다(빌드 전 결정 필요).
  - 상한에 걸리면 무대를 내리고 DEBUG 기록에 남긴다. 검정이 보일 수 있다는 사실을 숨기지 않는다.
- **R8 재생:** 덮개 중 재생을 시작해도 내리지 않는다. 항목이 준비되면 R3로 내린다. 재생 시작 프레임과 덮개 프레임이 같은 재생 헤드이므로 정확하다. 재생 중 Spectrum 준비는 기존 `!isShowingStill` 조건에 따라 해제 뒤에 시작한다.
- **R9 앱 종료·창 닫기:** 무대는 화면 상태일 뿐 저장되지 않는다. 별도 정리는 필요 없고, 프로젝트 교체 경로는 기존 `dropStill`을 쓴다.

#### F. 위험 [가설]

- **지연:** 편집 반응이 늦어질 수 있다. 교체 전 원본 디코딩(캐시 미적중, 긴 GOP·고해상도 소스)이 명령 → 교체 시간을 늘린다. 화면은 덮개로 바로 바뀌지만 확인이 필요하다.
- **색·크기 차이:** P1 경로에서 덮개(CGImage)와 실제 항목의 색·크기가 짧게 달라 보일 수 있다.
- **자막·Spectrum:** 자막 층은 무대 위에 있고 새 항목이 `readyToPlay`가 된 뒤 묶이므로, 덮개 중 자막이 잠깐 빠질 수 있다(오늘과 같음). 정지 Spectrum은 덮개 동안 무효화되고 해제 뒤 갱신된다.
- **빠른 연속 편집:** 덮개 디코딩이 쌓이면 마지막 요청만 그린다(기존 규칙). 중간 세대 교체가 줄어들 수 있으며, 이는 의도된 대체다.
- **해제 규칙 6의 영향:** 변형 경로에도 영향을 준다. KVO 콜백 스레드가 확인되지 않아, 기록 시점의 현재 항목이 한 사건 늦을 수 있다.

#### G. 자동 검증 계약 [제안]

**G1 기존 재현 기준(그대로)**
- T223 fixture(같은 해시)와 `BlankReproSelfTest`를 바꾸지 않고 실행한다. 8개 조합 × 5 = 40, 키 이벤트 경로, 실제 경로·재생 상태, 4 ms 표본, 원시 표본 보존.
- 목표
  - 40/40 유효·완전한 NOT_REPRODUCED
  - 유효 창의 빈 표본 0
  - INCOMPLETE·NOT_RUN 0
  - 효과·항목·세대 소유 정상
- 이 검사의 완료 조건은 이미 덮개 해제(`!isShowingStill`)를 포함하므로 정의를 바꿀 필요가 없다.

**G2 덮개 순서와 과다 유지(기존 원시 표본에서 추가 분석만, 소스 변경 없음)**
- 작업마다 다음을 잰다.
  - 명령 → 첫 무대 표본
  - 첫 무대 표본과 교체 KVO의 순서(무대가 먼저여야 함)
  - 새 항목·준비·적용이 모두 참인 첫 표본 → 무대 해제 표본
- 무대 해제가 R3보다 이르면 실패다. 늦은 쪽(과다 유지)은 분포로 보고한다.

**G3 시간 비교(T223 기준선 대비)**
- 명령 → 교체, 교체 → 준비, 명령 → 적용(탐색 완료), 명령 → 덮개 해제, 명령 → 완료
- 결과는 RECORD로 남긴다. 성능 기준은 만들지 않는다.

**G4 추가로 필요한 최소 DEBUG 검사(기존 검사로는 확인 불가)**
- **정확성:** 해제 직후 현재 항목의 시각이 재생 헤드 프레임 시각과 같은지 본다. 기존 `itemCreatedHookForTest` + 비디오 출력의 `itemTime`을 쓴다.
  - T223 fixture는 모든 프레임이 같은 그림이라 픽셀로 프레임을 구별할 수 없다. 픽셀 정확성에는 프레임 번호가 그려진 fixture가 필요하다(새 생성, 별도 승인).
- **덮개 내용:** `stageSnapshot()`과 해제 직후 출력 프레임을 같은 영역 평균으로 비교한다. 결과는 기록만 하고 허용 오차는 새로 만들지 않는다.
- **오래된 덮개 방지와 빠른 연속 편집:** ⌘K, ⌘Z, ⇧⌘Z, ⌘Z를 짧은 간격으로 보낸다(정지·재생). 각 순서 끝에서 다음을 확인한다.
  - 무대 없음, `appliedGeneration == generation`
  - 클립 수가 기대값과 같음, 버린 재구성 수 기록
  - 해제 대기 세대가 남지 않음
- **덮개 중 탐색:** 해제 대기 중 다른 프레임으로 탐색하면 무대가 바로 내려가고, 최종 화면이 새 프레임인지 확인한다.
- **실제 검정·빈틈:** 재생 헤드가 빈틈에 있는 상태에서 Undo(삭제 되돌리기 등)를 한다. 덮개가 빈 레이어 목록(검정)이고 해제되는지 확인한다.
- **영상 없는 항목:** 소리만 남는 Undo에서 무대가 적용 시점에 내려가는지 확인한다.

**G5 회귀(유지)**
- `B.inspectorNoBlank`, `B.dragNoBlankNoReplacement`(EditFix), 탐색 정착·재생 의도 회귀, A-010 시간 의무, 수명 주기·취소 의무를 확인한다.
- Undo·Redo·분할을 쓰는 기존 자체 검사도 확인한다. 특히 Subtitle의 `subtitleOnlyRefreshes`, Lane, Spectrum overlay·continuity, Transform.

**해석:** 대리 지표 개선은 물리 화면 확인이 아니다. 물리 확인은 H의 수동 확인과, 별도 승인 시 화면 기록으로 한다.

#### H. 실제 영상 수동 확인 계획 [제안]

- 자동 검증(G1–G5)이 통과한 뒤에만 진행한다. 소유자의 **다른 실제 영상**(P1 적격 1개, legacy 1개, 가능하면 긴 GOP·고해상도 1개)과 고정 fixture(T223)를 함께 쓴다.
- 확인 항목
  - 정지·재생 중 ⌘K, ⌘Z, ⇧⌘Z
  - 빠른 연속 Undo/Redo
  - 빈틈 위치 편집
  - 편집 직후 보이는 프레임이 재생 헤드 프레임과 같은지
  - 색이 잠깐 달라 보이는지
- 안내는 한 단계씩 한국어로 한다.
- 화면 기록은 계속 미루며, 별도 승인과 권한 검토가 필요하다.

#### I. 최소 진행 순서 [제안]

| 순서 | 내용 |
| --- | --- |
| task 225 | D의 변경(제품 2개 파일)과 G4의 최소 DEBUG 검사 소스. 컴파일·실행 없음. R7 상수 값은 소유자 결정 |
| task 226 | guarded DEBUG 빌드 1회(T222 절차) |
| task 227 | T223 fixture로 G1–G5 실행 1회, 프레임 번호 fixture가 승인되면 함께 |
| task 228 | 소유자 실제 영상 수동 확인 |

**유지:** P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, L-4 MEASURED_RECORD, L-4 성능 수락 PENDING, CIContext NON_SHARED, 검은 화면 원인 UNCONFIRMED, D-020 변경 없음, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED. 알려진 픽셀·색 실패 4개, A7, A14, 수명 주기 감사 의무, G4(저장 감사 항목), 과거 회귀 판정을 그대로 둔다.

### 0.53 프리뷰 연속성 교정 구현 (task 225, 2026-12-07) [구현·정적 검토 · 미컴파일·미실행 · RUNTIME_UNVERIFIED]

#### A. 소유자 결정 (2026-12-06 승인)

- task 224 설계를 수락한다. **A안(기존 still-cover 재사용)을 구현**하고, B안(이중 플레이어 사전 준비)은 미룬다.
- 덮개 최대 유지 시간은 **1000 ms**다. 단조 시계로 재고, 덮개가 켜질 때 시작하며, callback이 연장하지 않는다. 안전 상한일 뿐 표시 목표나 수락 기준이 아니다.
- 강화한 해제 조건은 기존 변형(Transform) 편집 덮개에도 적용한다.
- 프레임 번호 fixture는 설계만 하고 생성하지 않는다(F).
- 새 D 번호를 만들지 않는다. **Preview correction: RUNTIME_UNVERIFIED.** 검은 화면 원인은 UNCONFIRMED로 유지한다.

#### B. 구현 (소스만, 컴파일·실행 안 함)

| 파일 | 변경 전 SHA-256 | 변경 후 SHA-256 |
| --- | --- | --- |
| `app/OnTheFrame/ProjectStore.swift` | `14591bd16efce3da87e513d35b0acabad07f7665d9446472f9f1f588c8039648` | `9431cbfc263bdc320e0de9b4eb8d6cabbad252360f488c7083f0fa6d6d326da9` |
| `app/OnTheFrame/ContentView.swift` (`PlayerNSView`) | `abb8ae85ca90005f899ed2556a746b7f1516e40c1d2d79da7ca49d4944c7f7b3` | `d4454de1919e4beaa760f88560b421eb9b03a45dc022672c28c3146cb4550df8` |
| `app/OnTheFrame/OnTheFrameApp.swift` (DEBUG 분기만) | `0ca70a3b0d400a71d8c4dacbacb4aef68550bc219be2860da2dd59de399728de` | `0ce0961d4e825f42eae37dd9f417f9753cfc1c86baf8711a4edaeb527f632505` |
| `app/OnTheFrame/CoverContinuitySelfTest.swift` (새 파일, 전체 `#if DEBUG`) | — | `e784fc0a3c953aea3924034d231728395f2cf0438e2722f74ebca8a82a0c8eea` |
| `app/OnTheFrame/BlankReproSelfTest.swift` | `056635e8…3c` | 변경 없음 |

**ProjectStore**
- `splitAtPlayhead`의 클립 분기: `rebuild: false`로 커밋한 뒤, **영상 클립을 나눈 경우만** `rebuildPreviewAfterEdit()`를 쓴다. 오디오 클립 분할은 기존 `timelineChanged()` 그대로다. 자막 분할은 기존 경로를 바꾸지 않았다.
- `undo()`·`redo()`: 마지막 `timelineChanged()`를 `rebuildPreviewAfterEdit()`로 바꿨다.
- `rebuildPreviewAfterEdit()`의 조건은 세 가지가 모두 참일 때다.
  - 편집 뒤 스냅숏이 비어 있지 않다.
  - 적용된 영상 입력(`appliedVideoSnap`)이 있고 `previewVideoInputs(snap)`과 다르다.
  - `stillRebuild(from: timeline)`이 성공한다.

  이 경우 편집 뒤 재생 헤드 프레임 덮개를 쓴다. 그 밖(자막만·Spectrum만 바뀐 편집, 덮개를 만들 수 없음)은 기존 `timelineChanged()`다. 그림을 지어내지 않는다.
- `stillRebuild`의 기존 흐름을 유지한다. 덮개를 무대에 띄운 뒤(`shown`)에 세대를 올리고 재구성하므로, **덮개 표시가 항목 교체보다 먼저**다. 띄우는 시점에 `armCoverDeadline()`을 건다.
- 재구성 Task
  - `replaceCurrentItem` 바로 뒤 `previewHost?.noteItemInstalled(item)`을 부른다.
  - 적용 시 `releaseStillIfDue(g, item:, hasVideo: plan.hasVideo)`. 영상 트랙이 없으면 즉시 `hideStill(reason: "audioOnly")`.
  - 실패 시 `dropStill(reason: "failure")`.
- 그 밖의 해제 지점
  - `seek(to:)`: 해제 대기 중 다른 프레임으로 가면 `dropStill(reason: "seek")`. 끌기 중에는 하지 않는다.
  - 이미지 경로: 대기 중 덮개를 먼저 내린다(`"image"`).
  - 빈 타임라인: `"emptyTimeline"`.
  - 프로젝트 교체(새로·열기·닫기): `"project"`.
  - 앱 종료는 창과 레이어가 함께 사라진다(별도 처리 없음, D에 기록).
- 덮개 상한 `armCoverDeadline()`
  - 무대 회차(`stageEpoch`)마다 한 번만 건다.
  - `DispatchTime.now().uptimeNanoseconds + 1_000_000_000`까지 자고, 일찍 깨면 남은 만큼 다시 잔다.
  - 깨어난 뒤 다음을 모두 만족할 때만 `dropStill(reason: "timeout")`을 부른다.
    - 자기 번호(`token`)가 아직 최신이다.
    - 같은 호스트다.
    - 무대가 보이고 같은 회차다.
    - 끌기 중이 아니다.
  - 그 밖이면 아무것도 하지 않는다. 오래된 타이머가 새 덮개를 지우지 못한다.
  - 변형 편집 커밋(`commitGesture`) 경로에도 같은 상한을 건다.
- DEBUG 전용: `testRebuildFailure`(세대별 실패 주입), `coverDeadlineArmsForTest`, `coverTimeoutsForTest`, `stillReleasePendingForTest`.

**PlayerNSView (표시 준비 소유)**
- KVO callback은 `ReadinessStamp`(lock 보호 정수 2개, `@unchecked Sendable`)로 그 시점의 **설치 회차와 순번**을 콜백 스레드에서 찍어 주 스레드로 넘긴다.
- `readinessChanged`의 처리
  - 순번이 뒤바뀐 사건은 버린다.
  - 현재 설치 회차의 사건만 반영한다.
  - 설치 뒤 준비가 거짓이었다가(설치 시점에 이미 거짓인 경우 포함) 참이 된 경우에만 `readyItem`을 그 설치 항목으로 둔다.
- `checkRelease`는 다음 세 조건이 모두 참이어야 `"ready"`로 해제한다.
  - 해제 대상 항목이 현재 항목이다.
  - `readyItem === 그 항목`이다.
  - `isReadyForDisplay`가 참이다.
- 이전 항목의 남은 "준비됨", 이전 설치의 늦은 사건, 대체된 세대로는 해제하지 않는다. callback 실행 시점의 현재 항목으로 소유를 정하지 않는다.
- `showStage`: 숨김 → 보임일 때 `stageEpoch`를 올리고 `CATransaction.flush()`로 무대 변경을 렌더 서버에 먼저 보낸다. 실제 화면 표시 순서의 보장은 아니다.
- `hideStill(reason:)`: 이유를 DEBUG 사건 기록에 남긴다.
  - 정상: `ready`.
  - 그 밖: `audioOnly`, `timeout`, `failure`, `seek`, `image`, `emptyTimeline`, `project`, `drop`.
- DEBUG `stillEventsForTest`(상한 4096)는 `show`·`install`·`readyOwned`·`release:<이유>`를 단조 시각으로 남긴다.

#### C. 유지한 것

- pause-for-edit, 재생 의도, exact seek, P1 적격 판정과 legacy 대체.
- CIContext 비공유, D-020 빈틈, 자막·Spectrum 타이밍, 자막만·Spectrum만 바뀐 편집의 항목 유지 경로.
- 실제 검정: 빈틈이면 덮개도 빈 레이어(검정)다.
- 새 실행 인수로 켜지는 제품 경로는 없다. 교정은 DEBUG·Release 공통 동작이며, 실행 확인 전이다.

#### D. 상한·복구 의미와 남은 위험

| 경우 | 동작 | 이유 |
| --- | --- | --- |
| 새 항목 표시 준비(소유 확인) | 즉시 해제 | `ready` |
| 영상 없는 항목 | 적용 시 해제 | `audioOnly` |
| 1000 ms 경과 | 해제. 남은 틈은 노출될 수 있다 | `timeout` |
| 재구성 실패 | 해제, 기존 실패 메시지 | `failure` |
| 다른 프레임 탐색 | 해제(틀린 프레임을 보이지 않음) | `seek` |
| 이미지·빈 타임라인·프로젝트 교체 | 해제 | `image` / `emptyTimeline` / `project` |
| 대체된 재구성 | 오래된 세대는 버려지고, 덮개는 최신 세대의 해제를 기다린다 | — |

위험·미확인(실행 전)
1. **준비 하강 없음:** 새 항목 설치 뒤 `isReadyForDisplay`가 한 번도 거짓이 되지 않으면 소유가 성립하지 않는다. 그러면 정상 해제 대신 1000 ms 상한으로 내려간다. T223에서는 224개 빈 표본 모두가 준비 거짓 상태였으나, 같은 동작은 확인되지 않았다.
2. **늦게 찍힌 사건:** `beginInstall` 뒤에 찍힌 이전 항목의 늦은 "준비됨"은 이론상 새 설치로 오인될 수 있다. 하강을 먼저 요구하므로 가능성은 낮다고 본다(미확인).
3. **flush 영향:** `CATransaction.flush()`가 다른 진행 중 변경도 함께 보낼 수 있다.
4. **편집 응답 지연:** 덮개용 원본 프레임 디코드(AVAssetImageGenerator)가 항목 교체 앞에 들어간다.
5. **색 차이 가능성:** 덮개(AVAssetImageGenerator + Core Animation)와 P1 출력(Core Image BT.709)의 색 경로가 다르다. S11에서 RECORD로만 잰다.
6. **자막·Spectrum 연속성:** 자막 동기 레이어는 새 항목이 `readyToPlay`가 될 때까지 다시 묶이지 않는다. Spectrum 확정 프레임도 잠깐 비어 있을 수 있다. S9·S10에서 RECORD한다.
7. **끌기 덮개 상한:** 끌기 덮개의 상한은 커밋 시점부터 잰다. 끌기 동안에는 걸지 않는다.
8. **Transform 회귀:** 변형 경로의 해제 조건이 강해졌으므로 EditFix `B.inspectorNoBlank`·`B.dragNoBlankNoReplacement` 회귀 확인이 필요하다.
9. **컴파일 경고:** strict concurrency 경고 여부는 빌드 전이라 모른다.

넓은 구조 변경 없이 위 규칙을 구현할 수 있어 중지하지 않았다.

#### E. G4 DEBUG 검사 `CoverContinuitySelfTest` (구현, 실행 안 함)

**활성화**
- `open -n -W -a OnTheFrame.app <folder> --args -OTFCoverContinuityTest -OTFProductionPreviewP1`.
- 결과는 `<folder>/covercontinuity-result.json`(`covercontinuity-v1`)이다. 원래 `BlankReproSelfTest`와 40작업 계약은 바꾸지 않았다(G1은 그것으로 따로 실행).

**입력**
- 필수: `sources/br-SD709.mp4`(P1), `br-SD601.mp4`(legacy) — T223 fixture.
- 선택: `fr-SD709.mp4`·`fr-SD601.mp4`(F의 번호 fixture), `fr-tone.wav`. 없으면 해당 검사는 `NOT_RUN` 또는 `NOT_ESTABLISHED`다.

**증거 수준 구분**
- 4 ms 표본: 덮개, 준비, 항목, 세대, 적용, 자막 묶임, Spectrum 확정, 덮개 레이어 수.
- 무대 사건: 보임, 설치, 준비 소유, 해제 이유.
- 플레이어 항목 시각: `currentTime` 대 재생 헤드.
- 디코드된 출력 프레임: 기존 `itemCreatedHookForTest`로 붙인 BGRA `AVPlayerItemVideoOutput`. 디코드 일을 더하는 관측자다.
- 물리 화면은 관측하지 않는다.

**판정**
- 판정은 PASS, FAIL, INCOMPLETE, NOT_RUN, RECORD, NOT_ESTABLISHED 중 하나다.
- 빈 표본 정의는 EditFix/BlankRepro와 같다.
- 표본 간격이 50 ms를 넘거나 표본이 잘리면 INCOMPLETE다.
- 측정값만 있는 항목(유지 시간, 노출, 색)은 RECORD이며 새 허용치를 만들지 않는다.

| 시나리오 | 내용 | 주요 판정 |
| --- | --- | --- |
| S1 | P1·legacy × 정지·재생 × Split·Undo·Redo | 덮개 표시가 설치보다 먼저, 빈 표본 0, 해제 이유 `ready`, 준비 소유 전 해제 없음, 항목 시각 = 재생 헤드 시각, 번호 fixture면 디코드 번호 = 기대 원본 프레임(아니면 NOT_ESTABLISHED), 유지 시간 RECORD |
| S2 | 빠른 ⌘K → ⌘Z → ⇧⌘Z → ⌘Z | 최종 클립 1, 덮개·해제 대기 없음, 적용 = 세대, 빈 표본 0 |
| S3 | 덮개 중 다른 프레임 탐색(재구성 400 ms 지연) | 이유 `seek`, 최종 항목 시각 = 새 재생 헤드 |
| S4 | 빈틈 위치 Undo·Redo, 번호 fixture의 검정 프레임(120–149) Split | 덮개 레이어 0(검정), 빈 표본 0, `ready`; 검정 프레임은 RECORD |
| S5 | 소리만 남는 Redo | 이유 `audioOnly` |
| S6 | 재구성 1.6초 지연 | 이유 `timeout`, 유지 ≥ 1000 ms, 이후 회복 |
| S7 | 재구성 실패 주입 | 이유 `failure`, Undo로 회복 |
| S8 | 300 ms 지연된 Split 직후 Undo(대체) | 오래된 세대 버림 ≥ 1, 이유 `ready`, 상한 0, 빈 표본 0 |
| S9 | 자막 위 Split | 해제 뒤 자막 다시 묶임; 묶이지 않은 표본 RECORD |
| S10 | Spectrum 위 Split | 확정 프레임 회복; 끊긴 표본 RECORD |
| S11 | 덮개 대 출력 색 평균(중앙 200×200) | RECORD |
| S12 | 변형 설정·되돌리기 | 이유 `ready`, 빈 표본 0 |

정적 검토로 확인한 것과 남은 한계
- 참조 API의 존재와 접근성, `@MainActor` 격리를 확인했다.
- 컴파일은 하지 않았다.
- 키 입력이 창에 닿지 않으면 기존 `LaneSelfTest.direct` 대체를 쓰고 `inputMode`에 기록한다.
- 번호 해독은 소스 `naturalSize` 기준의 맞춤(변형 없음)을 가정한다.

#### F. 프레임 번호 fixture 설계 [제안, 생성 안 함]

**형식**
- H.264, 640×480, 30 fps 상수, 8-bit 4:2:0 limited range, 12초 = 360프레임, 오디오 없음.
- 두 변형이 같은 그림을 쓴다.
  - `fr-SD709.mp4`: BT.709 태그, P1 적격.
  - `fr-SD601.mp4`: SMPTE-C / BT.601 태그, legacy.

**프레임 내용**
- 사람이 읽는 큰 숫자: 프레임 번호와 시각.
- 기계 판독 띠: 맨 위 32줄에 32 px 칸 20개.
  - 칸 0은 흰색, 칸 1은 검정이다(동기).
  - 칸 2–13은 12비트 번호다(MSB 먼저, 흰색 = 1).
  - 칸 14–17은 하위 4비트의 NOT이다.
  - 칸 18은 검정, 칸 19는 흰색이다(동기).
  - 프레임마다 유일하다. 출력(1920×1080)에서는 x = 240 + 2.25·src, y = 2.25·src다.
  - 판독은 두 동기 칸 평균의 중간값과 비교하는 상대 판정이다. 원본 값도 기록하며, 충실도 허용치가 아니다.

**의도된 검정 프레임과 빈틈**
- 프레임 120–149는 완전 검정이다(띠 없음 → 판독 nil이 기대값).
- 빈틈은 fixture가 아니라 타임라인(S4)으로 만든다.

**독립 기대표와 소리**
- `fr-expected.json`은 생성기가 따로 쓴다. 프레임 → 번호 → 시각(value/30), 검정 구간, SHA-256을 담는다. 앱 계산과 독립이다.
- `fr-tone.wav`: 12초, 48 kHz, 16-bit 스테레오, 1 kHz 사인(Spectrum·소리만 시나리오).

**코덱과 저장 공간 추정(계산값, 측정 아님)**
- 무손실·IPCM에 가까운 인코딩: 프레임당 약 460 KB × 360 ≈ 166 MB씩, 두 개 ≈ 0.33 GiB.
- 일반 고품질 H.264: 파일당 수 MB.
- wav: 약 2.3 MB.
- 띠의 칸이 커서 일반 인코딩으로도 판독될 것으로 예상하지만 미확인이다. 생성 승인 때 코덱을 정한다.
- 관리 예산(39.25 GiB, 30/35 GiB 경계) 안에서 생성한다. 생성 도구는 기존 fixture 생성 방식 안에서 고르고, 새 도구를 설치하지 않는다.

#### G. 검증 순서와 G1–G5 계약 [제안]

| 순서 | 내용 |
| --- | --- |
| task 226 | guarded DEBUG 빌드 1회(T222 절차, 새 결과 ID `SpExportE4d-CoverFixBuild-T226-01` 제안). 고정 소스 후보 목록에서 `ProjectStore.swift`·`ContentView.swift`·`OnTheFrameApp.swift` 해시가 바뀌고 `CoverContinuitySelfTest.swift`가 추가되는 것이 기대 차이다. 경고는 T222 41/31과 비교한다 |
| task 227 | 자동 검증 1회: G1(BlankRepro 40작업), G4(CoverContinuity), G5 회귀. 번호 fixture 생성은 별도 승인 시 함께 |
| task 228 | 소유자의 다른 실제 영상으로 수동 확인(한국어 단계 안내), 화면 기록은 별도 승인 |

- **G1:** T223과 같은 앱 인수·fixture에서 BlankRepro 40작업 모두 **완료된 NOT_REPRODUCED**가 목표다. INCOMPLETE·NOT_RUN이 있으면 통과가 아니다. 빈 표본 0만으로는 수락하지 않는다. G2–G4가 함께 필요하다.
- **G2 (프레임 정확성):** 해제 뒤 항목 시각 = 재생 헤드 시각이어야 한다. 번호 fixture가 있으면 디코드 번호 = 기대 원본 프레임이어야 한다. 물리 화면과는 구분한다.
- **G3 (오래된 덮개·소유):** 정상 해제 이유가 `ready`이고, 준비 소유 전 해제가 없어야 한다. 대체·늦은 사건으로 해제되지 않아야 한다. 정상 편집에서 상한 해제가 0이어야 한다.
- **G4 (덮개 연속성):** E의 S1–S12. 저장 감사 항목인 "G4 guard-enforcement"와는 별개이며, 그 항목은 미해결로 유지한다.
- **G5 (회귀):** EditFix B 검사, 탐색 정착·재생 의도, Undo·Redo·분할을 쓰는 자막·Lane·Spectrum·Transform 자체 검사, A-010 시간, 수명 주기·취소 의무.

**유지:** P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, L-4 MEASURED_RECORD, L-4 성능 수락 PENDING, CIContext NON_SHARED, 검은 화면 원인 UNCONFIRMED, **Preview correction RUNTIME_UNVERIFIED**, D-020 변경 없음, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED. 알려진 픽셀·색 실패 4개, A7, A14, 수명 주기 감사 의무, G4 저장 감사 항목, 과거 회귀 판정을 그대로 둔다.

### 0.54 프리뷰 연속성 교정 guarded DEBUG 빌드 (task 226, 2026-12-07) [BUILD_SUCCEEDED · 실행 안 함 · RUNTIME_UNVERIFIED]

**소유자 승인(2026-12-07):** task 225 구현과 정적 검토를 소스 수준에서 수락했다. 승인 범위는 guarded DEBUG 빌드 1회다. 1000 ms 덮개 상한을 유지하고, KVO·세대 소유 위험은 열린 채로 두며, 이후 G4 검증을 요구한다. fixture 생성과 실행 검증은 별도 승인(task 227) 대상이다.

**판정:** **BUILD_SUCCEEDED** — 빌드 호출 1회, 종료 0, 컴파일 오류 0, guard 중지 없음, 새 경고 0, 산출물 검사 통과. 정적 포함 확인일 뿐이며, 실행 정확성·DEBUG 꺼짐 격리·검은 화면 교정을 확인한 것이 아니다.

**절차**
- 증거는 `Results/SpExportE4d-CoverFixBuild-T226-01/`, DerivedData는 `DerivedData/SpExportE4d-CoverFixBuild-T226-01/`다. T222 스크립트를 복사했다.
- 바꾼 것은 식별자와 고정 소스 범위다.
  - 소스 스냅숏에 `CoverContinuitySelfTest.swift`를 넣었다.
  - source-git 해시에 `ContentView.swift`와 새 파일을 넣었다.
  - preflight 기대값을 task 225 상태로 맞췄다: 후보 14, git status 20, T211 차이 4, T219 대비 차이 3, manifest에 T222·T223 추가.
  - 복사본의 `rm` 줄을 없애고 프로세스 목록 파일을 보존했다.
- xcodebuild 명령, 플래그, guard 값과 구현은 T222와 같다.
- 식별자 치환이 과거 주석 4줄을 바꾼 것을 실행 전에 원문으로 되돌렸다. 첫 비교 파일은 보존하고 `copy-diff-NOTE.txt`에 기록했다.
- 실행 표시 문자열 `build222 rc=`가 남은 것은 표시만의 문제다.

**고정 소스 14개(후보):** T222의 12개에서 다음이 바뀌었다.
- `ProjectStore.swift` `9431cbfc263bdc320e0de9b4eb8d6cabbad252360f488c7083f0fa6d6d326da9`
- `OnTheFrameApp.swift` `0ce0961d4e825f42eae37dd9f417f9753cfc1c86baf8711a4edaeb527f632505`
- 추가: `ContentView.swift` `d4454de1919e4beaa760f88560b421eb9b03a45dc022672c28c3146cb4550df8`
- 추가: `CoverContinuitySelfTest.swift` `e784fc0a3c953aea3924034d231728395f2cf0438e2722f74ebca8a82a0c8eea`
- `BlankReproSelfTest.swift` `056635e8…3c`는 그대로다. 소스 스냅숏은 332개다.

**사전 확인:** PASS.
- HEAD·브랜치 일치, staged 0, git status = task 225 종료 상태(20), 후보 14/14.
- T211 차이는 문서화된 4개뿐이다. tracked Swift는 327개다.
- 설정·guard·`.claude`·동결 V3.2 불일치 0. manifest T192·T211·T217·T219·T220·T222·T223 불일치 0.
- DerivedData 없음(재사용 없음), 외부 APFS 정상, 컴파일러·빌드·앱 프로세스 없음, 메모리 압력 정상, 관리 저장공간 21.17 GiB.

**자원**

| 항목 | T226 | 한도 | T222 |
| --- | --- | --- | --- |
| 시간 | 206초 | — | 194초 |
| 컴파일러 RSS 최대 | 1225.2 MiB | 1280 MiB | 1225.7 MiB |
| 트리 RSS 최대 | 1.81 GiB | 2.7 GiB | 1.81 GiB |
| 동시 컴파일러 | 1 | 1 | 1 |
| 관리 저장공간 | 21.17 → 21.56 GiB (+400 MiB) | 39.25 GiB 조기 중지 | 20.55 GiB |

표본은 380개이고 메모리 압력은 정상이었다. 30 GiB 조사 경계보다 낮다. guard 중지는 없었다.

**경고**
- 원시 41줄, 고유 31개로 T222와 같다. 정규화 차이는 0이다.
- 위치가 바뀐 3개는 모두 `ProjectStore.swift`의 기존 코드다(2679→2744, 3799→3866, 567→569). 두 로그의 문맥 줄이 같고, task 225 코드가 아니다.
- 새 진단 수는 다음과 같다.
  - 제품 교정: 0
  - G4 DEBUG 검사: 0
  - 기타: 0
- 컴파일 경고가 없다는 것은 KVO callback 순서, 타이머 소유, actor 동작의 실행 증거가 아니다.

**산출물:** `binary-content-check.txt`, 보충 2개, `inspect/`.
- SwiftCompile 278줄(T222 276)이다. T222 대비 컴파일 소스 차이는 새 G4 파일뿐이다.
- `-OTFCoverContinuityTest`, `covercontinuity-v1`, 시나리오별 검사 이름(S1–S12)이 들어 있다. `S1` 같은 짧은 문자열은 Swift 작은 문자열이라 `strings`에 보이지 않으므로, 더 긴 이름으로 확인했다.
- G4 심볼(`run`, `Ctx.measure`, `FramePattern.decode` 등)이 있다.
- 덮개 소유·해제 심볼이 있다: `ReadinessStamp.stamp/beginInstall`, `noteItemInstalled`, `readinessChanged`, `checkRelease`, `releaseStill(when:)`, `hideStill(reason:)`, `armCoverDeadline`, `rebuildPreviewAfterEdit`, `releaseStillIfDue`, `dropStill(reason:)`, `coverRetentionLimitNs`. 해제 이유 문자열(`readyOwned`, `release:`, `emptyTimeline` 등)도 있다.
- BlankRepro 인수·스키마·심볼과 L-4 D1–D5 문자열을 유지했다.
- 모두 `OnTheFrame.debug.dylib`에만 있고 실행 파일 본체에는 0이다. T222와 같은 Debug 구조다.
- codesign strict 검증이 유효하다(ad hoc, 같은 식별자). entitlement는 T222와 같다.

| 파일 | SHA-256 |
| --- | --- |
| `OnTheFrame` | `efde50fcb1f6075db30704cccbe4cab638cc39b6ed9e1b8a4ef37423b61425dc` |
| `OnTheFrame.debug.dylib` | `a0b3ac28b33b8d8fe6961c0c2cfd42550722b198bcd38816be74b5f75f0461a9` |
| `__preview.dylib` | `dde7a1850ce802d1a49d47f253c2101eb031e5b4fb753f3ab1b23eba25c0a301` (T222와 같음) |

**빌드 뒤 무결성**
- 후보 14/14, 스냅숏 0/332. 설정·`.claude`·동결 0, manifest 7개 불일치 0.
- git status는 그대로다. T192·T217·T222 앱도 그대로 있다.
- 증거 manifest `manifest.sha256`(108개, 자기 자신·Finder 메타데이터 제외)의 SHA-256은 `584e79952e1bd9d1cca8ec6940ba0da3fc5d0a5ae9c0a33a409dd7410382979b`다.
- 지운 파일은 없다.

**남은 실행·정확성 위험:** §0.53 D의 1–9를 그대로 둔다.
- 준비 하강 없음 → 상한 해제
- 늦은 사건 오귀속
- flush 영향
- 편집 응답 지연
- 덮개와 P1 출력의 색 차이
- 자막·Spectrum 끊김
- 끌기 상한 시작점
- Transform 회귀
- 실행 시 concurrency 동작

#### task 227 제안 계약 [제안, 승인 필요]

**작업 폴더:** `Results/SpExportE4d-CoverFixVerify-T227-01/`(새 폴더, 정리·삭제 없음). 실행 앱은 T226 앱이다(`OnTheFrame` `efde50fc…`). 실행마다 runtime gate·후보·서명을 확인한다.

**fixture 준비**
1. **T223 fixture 재사용(변경 없음):** `br-SD709.mp4` `5b0e4e0b…`, `br-SD601.mp4` `1a6e4b08…`, `br-reference.json`을 새 폴더 `sources/`로 **복사**한다(이동 아님, 약 0.33 GiB). 복사 전후 SHA-256이 같아야 한다.
   - T223 폴더를 실행 폴더로 쓰지 않는다. `blankrepro-result.json`을 덮어쓰게 되기 때문이다.
2. **프레임 번호 fixture 생성 1회(§0.53 F):**
   - 출력: `fr-SD709.mp4`, `fr-SD601.mp4`, `fr-expected.json`, `fr-tone.wav`.
   - 생성기: 기존 `gen_ipcm.py`(`d15f76b5…`)는 정지 그림만 만든다. 그래서 그것을 바꾸지 않고, 같은 IPCM 방식의 **새 task 전용 생성기**(Python 표준 라이브러리만)를 증거 폴더에 둔다. 소스는 실행 전에 검토 대상이다.
   - 예상 크기는 mp4 약 167 MB × 2, 참조 yuv를 쓰면 166 MB × 2, wav 약 2.3 MB로 합계 약 0.65 GiB다.
   - 생성 직후 독립 확인을 한다: 프레임 수 360, 태그, 띠 판독(생성기와 다른 판독 코드).
   - 새 도구 설치나 FFmpeg는 쓰지 않는다.
   - 생성이 실패하면 G4의 프레임 일치는 NOT_ESTABLISHED로 두고 진행 여부를 소유자에게 묻는다.

**실행(각 1회, 재시도 없음, 세션 상한 600초, 0.5초 RSS 표본, 소유자 조작 없음)**
- G1: `open -n -W -a <T226 app> <run> --args -OTFLayoutReset -OTFLayoutSuite <새 suite> -OTFBlankReproTest -OTFProductionPreviewP1`
- G4: `open -n -W -a <T226 app> <run> --args -OTFLayoutReset -OTFLayoutSuite <새 suite> -OTFCoverContinuityTest -OTFProductionPreviewP1`
- G5: 기존 DEBUG 자체 검사 중 소유자가 고른 세션이다. 제안 범위는 `-OTFEditFixTest`(`B.inspectorNoBlank`, `B.dragNoBlankNoReplacement`), `-OTFTransformTest`, `-OTFSubtitleTest`, `-OTFLaneTest`, `-OTFSpectrumOverlayTest`이며 최대 6세션이다. 각 검사의 입력 요구와 과거 기준 판정은 실행 전 소스와 이전 증거로 확인해 보고한다.
- `-OTFPreviewDiagnostics`와 KeyTrace는 쓰지 않는다.
- 실행 전 저장공간 확인을 한다. 30 GiB에 닿으면 조사하고, 35 GiB에 닿으면 소유자 검토로 멈춘다.

**판정 계약(유지)**
- **G1:** 바뀌지 않은 T223 fixture와 원래 40작업 검사를 쓴다. 목표는 **40/40 완료 NOT_REPRODUCED, 빈 표본 0, INCOMPLETE 0**이다.
- **G2:** 덮개 활성, 소유, 해제 순서, 상한 분류, 유지 시간 분석을 본다.
  - 일반 편집에서 `timeout` 해제가 나오면 **교정 실패**다. S6 같은 의도된 상한 시나리오는 따로 본다.
- **G3:** T223 기준과 시간을 비교한다. 명령에서 완료까지, 교체에서 준비까지를 RECORD로 남긴다.
- **G4:** S1–S12를 본다.
  - 프레임 번호 증거가 없으면 프레임 일치는 **NOT_ESTABLISHED**로 남긴다.
  - 색·자막·Spectrum 회귀는 측정값이 기록됐다는 이유만으로 수락하지 않는다.
- **G5:** 기존 Preview, Transform, Seek, Subtitle, Lane, Spectrum, 재생 의도, A-010, 수명 주기 회귀 요구를 본다.
- 빈 대리 표본 0만으로는 교정을 수락하지 않는다. 물리 화면 확인은 task 228의 실제 영상 수동 확인(별도 승인)이다.

**필요한 소유자 승인**
1. T223 fixture 복사
2. 새 생성기 소스와 프레임 번호 fixture 생성 1회
3. G1·G4 세션
4. G5 세션 목록
5. 저장공간 증가(약 1 GiB 이내 예상)

**유지:** P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, L-4 MEASURED_RECORD, L-4 성능 수락 PENDING, CIContext NON_SHARED, 검은 화면 원인 UNCONFIRMED, Preview correction RUNTIME_UNVERIFIED, D-020 변경 없음, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED. 알려진 픽셀·색 실패 4개, A7, A14, 수명 주기 감사 의무, G4 저장 감사 항목, 과거 회귀 판정을 그대로 둔다.

### 0.55 프리뷰 연속성 교정 검증 (task 227, 2026-12-07) [G1 FAIL · 진행 게이트 미충족 · G4 NOT_RUN · ACCEPTANCE_PENDING]

**소유자 승인(2026-12-07 KST):** task 226 빌드와 정적 검증을 수락했다. 승인 범위는 T226 앱 재사용(재빌드 없음), T223 fixture 격리 복사, G1 1회, G2/G3 분석, 그리고 진행 게이트 통과 시에만 프레임 번호 fixture 생성 1회와 G4 1회다. 최대 앱 세션 2회, 재시도 없음. G5와 실제 영상 수동 확인은 별도 승인이다. 상태 이름은 **Preview correction: ACCEPTANCE_PENDING**으로 바뀌었다(교정 수락 아님).

**판정:** **G1 FAIL** — 바뀌지 않은 계약에서 40/40 INCOMPLETE, 키 이벤트 경로 0/40. **진행 게이트 미충족** → 프레임 번호 fixture 생성 NOT_RUN, **G4 NOT_RUN**. G5 NOT_RUN(미승인). 실제 실행: 앱 세션 1회(G1), fixture 생성 0, 재시도 0, 빌드·컴파일 0, 소스 변경 0, 삭제·덮어쓰기 0.

#### A. 사전 확인과 실행 전 정적 발견

- 사전 확인 PASS(실행 전 2회, 실행 뒤 1회 같은 결과)
  - HEAD `f5b42093`, 브랜치 일치, staged 0, git status = task 226 종료 상태(20개)
  - 고정 소스 14/14, T226 스냅숏 0/332, 설정·`.claude`·동결 V3.2 불일치 0
  - manifest T192·T211·T217·T219·T220·T222·T223·T226 불일치 0, T226 runtime gate OK
  - 실행 파일 `efde50fc…`, debug.dylib `a0b3ac28…`, codesign strict OK, entitlement = T226
  - 충돌 프로세스 없음, 메모리 압력 정상, 외부 APFS 정상, 관리 저장공간 21.55 GiB
- **계약 충돌(실행 전 발견, `g1-contract-conflict-NOTE.txt`)** [소스]
  - `BlankReproSelfTest.classify`는 generation 증가가 정확히 1일 때만 NOT_REPRODUCED를 줄 수 있다(307행).
  - 덮개 경로는 `stillRebuild`(1677행)와 덮개 callback 안의 `timelineChanged()`(2544행)에서 generation을 두 번 올린다.
  - 따라서 빈 표본이 0이어도 덮개가 뜬 작업은 INCOMPLETE가 된다. "40/40 NOT_REPRODUCED"는 덮개 품질과 무관하게 구조적으로 달성할 수 없다.
  - 소유자는 계약을 바꾸지 않고 G1을 1회 실행하기로 결정했다.

#### B. G1 — 원래 재현 검사 회귀

- **fixture:** T223의 `br-SD709.mp4` `5b0e4e0b…`, `br-SD601.mp4` `1a6e4b08…`, `br-reference.json` `f2331710…`를 `g1/sources/`로 복사했다. 복사 전후·원본 해시가 같다. T223 폴더에서는 실행하지 않았다.
- **세션:** T226 앱, `-OTFLayoutReset -OTFLayoutSuite dev.ontheframe.test.blankrepro-T227-G1 -OTFBlankReproTest -OTFProductionPreviewP1`. argv가 계약과 같고, 인스턴스 1개다.
  - 39.6초, 앱 자체 종료, 트리 RSS 최대 512,208 KiB, 압력 정상, guard 중지 없음, 크래시 0
  - PreviewDiagnostics·KeyTrace는 끈 채였다.

| 항목 | T227 | T223 기준 |
| --- | --- | --- |
| 판정 | **40/40 INCOMPLETE**, 8/8 조합 INCOMPLETE, NOT_RUN 0 | 40/40 REPRODUCED |
| INCOMPLETE 사유 | `generation delta 2` 하나뿐(40/40) | — |
| 빈 표본(명령 뒤) | **0**(모든 작업) | 224 |
| 사전 창 빈 표본 | 0 | 0 |
| 입력 경로 | **direct-store-action 40/40** | key-event 40/40 |
| 실제 경로(전후) | P1 `sharedFrameP1`, legacy `legacyIneligible(unsupportedPrimaries)`, 40/40 일치 | 같음 |
| 효과·교체·버린 재구성 | 효과 40/40, 교체 1회씩, 버린 재구성 0 | 같음 |
| 시간 초과·잘림·KVO 유실 | 0 | 0 |
| 새 항목 준비 하강·회복 | 40/40 | 40/40 |
| 재생 작업 | 명령 시점 재생 20/20, 명령 뒤 정지 20/20 | 같음 |

- **원시 표본 재검증:** 빈 표본 재계산과 판정 재계산 모두 불일치 0(`analysis/analyze227.py`).
- **키 경로 대체** [측정]
  - 앱이 한 번도 활성화되지 않았다. 앱 trace 44줄 모두 `appActive=false editorKey=false`다(T223은 `appActive=true`).
  - 그래서 `LaneSelfTest`가 직접 경로로 바뀌었다. 같은 저장소 함수(`splitAtPlayhead`·`undo`·`togglePlay`)를 부르지만 **KeyRouting은 거치지 않았다.**
  - 원인은 **UNCONFIRMED**다. 가설: 실행 몇 초 전 소유자가 다른 앱의 질문 창에 응답했고, macOS가 활성화를 거부했을 수 있다(확인 안 함). 과거 EditFix 실행에도 같은 대체가 기록돼 있다(app/README).
- **G1 요구 대조:** 40/40 NOT_REPRODUCED **미충족**, 키 이벤트 40/40 **미충족**. 경로·재생 상태·Split/Undo 효과·교체 1회·guard는 충족했다.

#### C. G2 — 덮개 소유·순서·해제 (G1 원시 표본에서)

| 관측 | 결과 | 근거 수준 |
| --- | --- | --- |
| 덮개 표시 | 40/40, 작업마다 연속 구간 1개 | 4 ms 표본 |
| 덮개가 교체 KVO보다 먼저 | 37/40 확인. **3/40 NOT_ESTABLISHED** | 표본: 첫 덮개 표본이 KVO 뒤 1.0–1.7 ms, 한 표본 간격(4.8–5.8 ms) 안 |
| 교체 시점의 덮개 | 37/40은 교체 앞뒤 표본 모두 덮개 | 표본 |
| 이른 해제 | 0/40 — 40/40에서 해제 표본이 "준비 ∧ 새 항목 ∧ 적용 = 세대" 첫 표본과 같거나 뒤 | 표본 해상도 |
| 해제 시점 항목 | 40/40 새 항목 | 표본 |
| 덮개 이후 빈 표본 | 0 | 표본 |
| 끝 상태 | 덮개 없음 40/40, 적용 = 세대 40/40, 버린 재구성 0 | 표본·카운터 |
| 상한(timeout) 해제 | **시간으로 배제** — 덮개 유지 최대 44.4 ms. 상한은 덮개 표시 뒤에 걸리고 1000 ms 뒤에만 내린다 | 표본 + 소스 |
| 해제 이유 | **NOT_ESTABLISHED** — BlankRepro는 무대 사건 기록을 내보내지 않는다 | — |
| 대체 세대·늦은 callback | **NOT_ESTABLISHED** — G1에는 빠른 연속 편집이 없다(G4 S2·S8 몫) | — |

- 3개 예외: P1 재생 Split rep1, legacy 재생 Undo rep3, legacy 재생 Split rep4. 소스 순서는 `show()` → `onItems`(무대, `CATransaction.flush`) → `done(true)` → `timelineChanged()` → 비동기 계획 → `replaceCurrentItem`이다 [소스]. 표본은 두 사건이 한 간격 안에 있어 순서를 가르지 못한다. 세 경우 모두 빈 표본은 0이다.
- **새 관측(빈 표본 아님):** 명령 뒤 덮개가 뜰 때까지 25.5–56.1 ms 동안 **이전 항목**이 표시 준비 상태로 남는다(덮개 원본 프레임 디코딩 대기). 이 fixture는 모든 프레임이 같아 내용 차이를 볼 수 없다. 프레임 정확성 영향은 G4 번호 fixture로만 확인할 수 있다.
- **해석 한계:** 빈 표본 0은 대리 지표다. 정상 해제를 빈 표본 0에서 추론하지 않는다. 물리 화면은 관측하지 않았다.

#### D. G3 — 시간 비교 (RECORD, 중앙값 ms, 범위는 `analysis/g1-analysis.txt`)

| 구간 | P1 T227 | P1 T223 | legacy T227 | legacy T223 |
| --- | --- | --- | --- | --- |
| 명령 → 교체(KVO) | 36.1 | 23.4 | 34.7 | 22.9 |
| 교체 → 준비(KVO) | 35.8 | 36.2 | 14.6 | 17.9 |
| 명령 → 적용(탐색 완료) | 43.2 | 30.5 | 40.0 | 30.8 |
| 명령 → 완료 | 94.5 | 75.6 | 81.1 | 75.2 |
| 명령 → 첫 덮개 표본 | 34.3 | — | 32.8 | — |
| 명령 → 덮개 해제 | 73.6 | — | 50.8 | — |
| 덮개 유지 | 40.1 (30.6–44.4) | — | 17.3 (13.8–21.9) | — |
| 해제 − 첫 "준비∧새 항목∧적용" 표본 | 0 (0–4.1) | — | 0 (0–0) | — |

- 명령 → 교체가 약 12 ms 늘었다. 덮개 디코딩이 교체 앞에 들어가기 때문이다(§0.53 D-4 위험의 실측).
- 명령 → 완료 증가는 P1 정지 상태가 가장 크다(중앙값 102.0 대 76.3).
- 표본 간격: 중앙값 4.0 ms, p99 13.4/14.8 ms, 최대 34.3/33.9 ms(50 ms 한도 안).
- 수치 성능 기준은 만들지 않았다.

#### E. 진행 게이트와 조건부 단계

- 게이트 조건 "G1 완전 통과"가 충족되지 않았다(40/40 INCOMPLETE, 키 경로 0/40). G2는 덮개 해제·소유의 핵심 근거(해제 이유·대체 처리)가 NOT_ESTABLISHED다.
- 따라서 **프레임 번호 fixture 생성기 작성·생성은 하지 않았고(NOT_RUN), G4 세션도 실행하지 않았다(NOT_RUN).** 두 번째 앱 세션 승인은 쓰지 않았다.
- **G4 S1–S12 전부 NOT_RUN.** 프레임 정확성, 디코드 번호 일치, 의도된 검정, 빈틈, 소리만 전환, timeout·실패 회복, 대체 세대, 색·자막·Spectrum 연속성, Transform 회귀 증거는 모두 없다(NOT_ESTABLISHED).

#### F. 실행 뒤 무결성·자원

- 사후 확인 PASS(사전 확인과 같은 항목). T223 원본 fixture·`blankrepro-result.json`(`abd95716…`)·manifest 그대로, `g1/` 복사본 그대로, 남은 앱 프로세스 0
- 관리 저장공간 22,600,064 → 22,926,536 KiB(+326,472 KiB, 약 0.31 GiB, 합계 21.86 GiB). 30 GiB 조사 경계 아래
- guard: 트리 RSS 2.7 GiB·압력·39.25 GiB·600초 모두 미도달. 컴파일러 guard는 컴파일이 없어 해당 없음
- 증거: `Results/SpExportE4d-CoverFixVerify-T227-01/`, manifest `manifest.sha256`(58개, 자기 자신·Finder 메타데이터 제외) SHA-256 `3e19ba5fde0b2e645388166ee12eaa17214d22ffc8d6872f6d4263ae63c68c23`

#### G. 다음에 필요한 소유자 결정 [제안]

1. **G1 계약 처리(택일)**
   - (a) 판정 기준 개정: 덮개 경로에서는 generation 증가 2를 기대값으로 한다(덮개가 뜨지 않은 경로는 1). 나머지 조건은 그대로다. 개정 기준을 이미 있는 T227 원시 증거에 다시 적용하는 것도 이 결정에 포함된다. 다만 키 경로 요구를 충족하지 못하므로 G1 통과가 되지는 않는다.
   - (b) `BlankReproSelfTest` 소스 변경(덮개 경로의 generation 2 허용) + guarded DEBUG 빌드. 소스 변경·빌드 승인이 필요하다.
   - (c) 현행 유지: G1을 "덮개 경로 판정 불가"로 두고 G4로 대신한다.
2. **키 경로 사전 조건(제안):** 다음 실행기는 시작 직전 `ioreg`의 HIDIdleTime이 10초 이상인지 읽기 전용으로 확인하고, 질문 창 응답 뒤 충분히 기다린 뒤 실행한다. 결과가 `mode.direct`면 해당 세션의 키 경로 요구는 FAIL로 둔다. G4(S1)도 같은 대체를 탈 수 있다.
3. **재실행 승인:** G1 1회(새 suite·새 폴더) → 게이트 → 프레임 번호 fixture 1회 → G4 1회. 이번 승인은 재사용하지 않는다(재시도 금지).

#### H. G5 회귀 계약 제안 [제안, 미승인 · G1·G4 통과 뒤에만]

**공통 전제**
- T226 앱(`efde50fc…`/`a0b3ac28…`)을 재빌드 없이 쓴다. 세션마다 runtime gate·후보 14·서명을 확인한다.
- 입력은 기존 `app/.build/test-work/fixtures`에서 해시를 확인해 복사한다. `otf-dev`는 기존 바이너리(해시 기록)를 쓰고 `swift build`를 하지 않는다. 저장소 스크립트(`scripts/*-test.sh`)는 그대로 쓰지 않는다(`swift build`·`rm -rf`·저장소 안 쓰기 포함). T223 방식의 guard 실행기를 복사한다.
- 세션마다 새 폴더와 새 layout suite를 쓴다. 600초 상한, 0.5초 RSS, 재시도 없음, 소유자 조작 없음, HIDIdleTime 사전 조건을 적용한다.

| # | 실행 인수 | 입력 fixture | 독립 판정 | 기대 결과 |
| --- | --- | --- | --- | --- |
| G5-1 | `-OTFEditFixTest` | otf-TA, otf-TB, aud-wav48s, plate-blue-1920x1080, plate-red-640x480 | `otf-dev verify-editfix` | `B.inspectorNoBlank`·`B.dragNoBlankNoReplacement` 포함 전 항목 PASS, 과거 기준과 같은 항목 수 |
| G5-2 | `-OTFTransformTest` | plate-blue-1920x1080, plate-red-640x480 | `otf-dev verify-overlay` | 과거 기준과 같은 PASS |
| G5-3 | `-OTFLaneTest` | otf-TA, otf-TB, otf-hevc | `otf-dev verify-lanes` | 과거 기준과 같은 PASS |
| G5-4 | `-OTFShortcutTest` | otf-A, otf-B | 결과 JSON | Split·Undo·Redo 키 경로 포함 전 항목 PASS |
| G5-5 | `-OTFPreviewTest` | otf-A, otf-B | `otf-dev verify-preview` | 편집 뒤 프리뷰 프레임 화면 코드 일치 |
| G5-6 | `-OTFSpectrumOverlayTest` | otf-TA, aud-wav48s | 결과 JSON | 과거 기준과 같은 PASS |
| G5-7 | `-OTFSpectrumLifecycleTest` | aud-wav48s(+ 스크립트가 준비하는 relink 입력, 승인 전 확인) | 결과 JSON | 수명 주기·취소 항목 PASS |

- **최대 7세션.** 각 검사의 과거 기준 판정(항목 수·알려진 FAIL/SKIP)과 relink 입력 준비 방식은 승인 전에 이전 증거에서 확인해 보고한다.
- **실행할 수 없는 의무**
  - 자막 회귀 `-OTFSubtitleTest`는 `OTF_SUBTITLE_DIAGNOSTICS` 별도 타깃이 필요하다. T226 일반 Debug 앱에서는 바로 종료하므로 별도 빌드 승인 없이는 NOT_RUN이다. G4 S9가 일부(자막 층 다시 묶임)를 대신한다.
  - A-010(프레임 0 불일치)은 열린 문제다. 시간 의무를 재는 기존 실행 인수를 확정하지 못했다. 승인 전 조사 항목으로 둔다.
  - 재생 의도·탐색 정착은 G5-4·G5-5와 G4 S3로 일부만 덮는다.
- 저장공간: 세션당 수십 MiB(내보내기 포함, 추정). 합계는 1 GiB 미만으로 예상하며 측정 전이다.

**유지:** P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, L-4 MEASURED_RECORD, L-4 성능 수락 PENDING, CIContext NON_SHARED, 검은 화면 원인 UNCONFIRMED, **Preview correction ACCEPTANCE_PENDING**, D-020 변경 없음, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED. 알려진 픽셀·색 실패 4개, A7, A14, 수명 주기 감사 의무, G4 저장 감사 항목(guard-enforcement), 과거 회귀 판정을 그대로 둔다. 물리 화면 확인·교정 최종 수락·P2 수락·P3 준비를 주장하지 않는다.

### 0.56 BlankRepro v2 계약과 키보드 준비 설계 (task 228, 2026-12-07) [설계 제안 · 미구현 · T227 G1 FAIL 유지]

**근거 표기:** [소스] 현재 소스로 확인한 동작, [관측] T223·T227 보존 증거, [가설] 추론(확정 아님), [제안] 미승인 설계

**소유자 승인(2026-12-07 KST):** task 227 관측을 수락했다. **T227 G1 FAIL**(40/40 INCOMPLETE, 키 경로 0/40)과 G4 NOT_RUN을 그대로 둔다. 빈 대리 표본이 224개에서 0개로 줄어든 관측도 보존한다. BlankRepro v1과 그 과거 판정(T223 40/40 REPRODUCED, T227 40/40 INCOMPLETE)은 바꾸지 않는다. 이번 범위는 읽기 전용 조사·설계·문서다. G4·G5는 G1 재검증이 성공한 뒤로 미룬다.

**한 것과 하지 않은 것:** 소스와 증거를 읽고 설계·문서를 작성했다. 분석 스크립트는 세션 임시 폴더에서만 읽기 전용으로 실행했다. 소스 변경, 계측 구현, 컴파일, typecheck, 빌드, 시험, 앱 실행, fixture 생성, 권한 변경, 화면 기록, 삭제, 증거 폴더 쓰기·덮어쓰기, 스테이징·커밋·push는 하지 않았다.

**무결성(시작 시점 확인):** HEAD `f5b42093`, staged 0, git status 20개(T226·T227과 같음). 고정 소스 14/14, T226 스냅숏 0/332. 설정·`.claude`·동결 V3.2 불일치 0. manifest T192·T211·T217·T219·T220·T222·T223·T226·T227 불일치 0(T227 `3e19ba5f…`). T226 실행 파일 `efde50fc…`, dylib `a0b3ac28…`, codesign strict OK, entitlement = T226. 실행 중인 앱 없음.

#### A. generation 의미와 소유

**A-1. 덮개 경로의 두 증가 지점 [소스]**

| 순서 | 위치 | 하는 일 | 이 세대가 소유하는 것 |
| --- | --- | --- | --- |
| #1 | `stillRebuild` 1677행 `generation += 1` | `beginStill(before)`(재생 헤드 원본 프레임 비동기 디코딩 시작) 뒤, `stillRequest += 1`·`interactive.request(target)` 앞. 주석: "진행 중인 재구성 결과는 버린다" | **아무 재구성도 소유하지 않는다(무효화 전용).** 진행 중이던 재구성 Task는 계획 뒤(`guard g == self.generation`)와 P1 선택 뒤 검사에서 버려지고, 탐색 뒤 적용(`if g == self.generation`)도 막힌다 |
| #2 | `timelineChanged` 2544행 `generation += 1` | 덮개 callback(`done(shown)`) 안에서 `stillReleaseGeneration = generation + 1` 다음에 불린다. `g = generation`으로 재구성 Task를 시작한다 | **실제 재구성 하나:** 계획 → (P1 선택) → `replaceCurrentItem` → `noteItemInstalled` → exact seek → `appliedGeneration = g` → `releaseStillIfDue(g)` |

- **순서 [소스]:** `show()`가 `onItems`(무대 표시, `CATransaction.flush`)를 부르고, 같은 실행 흐름에서 `done(true)` → callback → `timelineChanged()`로 이어진다. 항목 설치는 그 뒤 비동기 계획을 거친 다음이다. 따라서 덮개 표시와 #2는 같은 주 스레드 차례에 일어나고, 설치는 그보다 늦다.
- **해제 소유 [소스]:** `stillReleaseGeneration`은 #2의 값과 같다(`generation + 1`을 #2 직전에 계산). `releaseStillIfDue`는 `g >= r`일 때만 해제를 예약한다. `PlayerNSView.checkRelease`는 그 항목이 현재 항목이고, 설치 회차가 소유한 표시 준비(`readyItem === it`)이며, `isReadyForDisplay`가 참일 때만 내린다.
- **항목 유지 경로 차단 [소스]:** 자막·Spectrum만 바뀐 편집의 지름길은 `appliedGeneration == g - 1`과 `stillReleaseGeneration == nil`을 요구한다. 덮개 경로에서는 적용 세대가 `g0`이고 `g = g0 + 2`라서 지름길을 타지 않는다. 덮개 아래에서는 반드시 새 항목을 만든다.
- **탐색·일시정지 [소스]:** `seek(to:)`, `pause()`, `pauseForEdit()`는 generation을 바꾸지 않는다(`seekToken`만). 재구성의 exact seek가 외부 탐색에 밀려 `finished == false`여도 `g == generation`이면 적용하고 해제 조건으로 넘어간다.
- **실패·대체 [소스]:** 재구성 오류는 같은 세대일 때만 `dropStill(reason: "failure")`이다. 더 새 덮개 요청이 오면 이전 callback은 `request == stillRequest` 검사로 아무것도 하지 않는다.
- **같은 구조의 다른 경로 [소스]:** Transform 편집 덮개도 같은 `stillRebuild`를 쓰므로 +2다. 영상 입력이 바뀌지 않았거나 `stillRebuild`가 false를 돌려주는 편집(이미지 타임라인, 프리뷰 호스트·현재 항목 없음)은 `timelineChanged()`만 불러 +1이다. 오디오 클립 분할도 +1이다.

**A-2. T227 원시 표본의 전이 [관측]** — 작업마다 명령 뒤 표본의 (덮개, 항목, 세대−g0, 적용−g0) 변화를 순서대로 셌다.

| 횟수 | 전이 |
| --- | --- |
| 26 | `-old g+1 a+0` → `S old g+2 a+0` → `S new g+2 a+0` → `S new g+2 a+2` → `- new g+2 a+2` |
| 10 | `S old g+2 a+0` → … (디코딩이 첫 표본 전에 끝남) |
| 3 | `-old g+1 a+0` → `S new g+2 a+0` → …(§0.55의 순서 NOT_ESTABLISHED 3건) |
| 1 | `-old g+1 a+0` → `S old g+2 a+0` → `S new g+2 a+2` → … |

- 40/40에서 다음을 확인했다.
  - `g0 + 1`이 적용된 표본 0
  - 세 번째 항목(tag 3)·빈 항목 0
  - 새 항목은 `g0 + 2`에서만 나타남
  - 항목 교체 카운터 1(BlankRepro `itemReplacementsDelta`)
  - 버린 재구성 0
- `g+1`인 동안에는 이전 항목이 덮개 없이 표시 준비 상태로 남았다(디코딩 대기, 25.5–56.1 ms, §0.55 C).
- generation 증가 수는 항목 교체 수가 아니다. T227에서는 증가 2, 교체 1이다.

**A-3. 판단**
- **의도된 것인가 [소스]:** 그렇다. #1은 기존 Transform 덮개 설계(2026-10-11 리뷰 주석 포함)에 있던 무효화이고, task 225는 그 함수를 재사용했다.
- **필요한가 [소스 추론]:** 덮개 디코딩 대기 동안 진행 중이던 이전 재구성이 편집 전 상태의 항목을 덮개 없이 설치하는 것을 막는다. 고립된 단일 편집(T227 G1)에서는 막을 재구성이 없어 관측되는 효과가 숫자뿐이다.
- **안전한가:** 소스 검사 구조(세대 검사 3곳, 요청 번호, 설치 회차 소유)로는 오래된 설치·해제를 막는다. **실행 증거는 단일 편집에 한정된다.** 대체·늦은 callback은 T227에서 일어나지 않아 **NOT_ESTABLISHED**다. 최소 추가 검증은 G4 S2·S8과 아래 B-5의 trace다.
- **권고:** 제품 generation 의미를 바꾸지 않는다. 오래된 검사를 맞추려는 변경을 제안하지 않는다.

**A-4. 소스로 찾은 위험 [가설, 미검증]**
- **H-1 디코딩 대기 중 탐색:** `stillReleaseGeneration`은 덮개 callback에서야 정해진다. 그래서 명령 뒤 디코딩 대기(관측 25–56 ms) 중 다른 프레임으로 탐색하면 `seek(to:)`의 덮개 해제 조건(`stillReleaseGeneration != nil`)이 거짓이다. 그 뒤 뜨는 덮개는 이전 재생 헤드 프레임으로 디코딩된 그림이고, 재구성은 새 재생 헤드로 탐색한다. 해제까지 틀린 프레임이 덮개로 보일 수 있다. 기존 S3는 덮개가 뜬 뒤에 탐색하므로 이 창을 덮지 않는다.
- **H-2 디코딩 대기 중 두 번째 편집:** 새 `stillRebuild`가 `beginStill` → `finishWanted(false)`로 이전 요청의 callback을 동기로 부른다. 그 시점에는 `stillRequest`가 아직 같아서 callback이 실행된다. 타임라인이 바뀌었으므로 `timelineChanged()`가 재구성 하나를 시작하고(+1), 곧바로 새 #1(+1)이 그것을 무효화한다. 결과는 추가 계획 1회와 버린 재구성 1회이며, 오래된 설치는 세대 검사가 막는다. S2·S8의 증가 수가 작업마다 고정 +2가 아닌 이유다.
- **H-3 상한 타이머 잔존:** 해제 뒤에도 `coverDeadline`을 비우지 않는다. 1초 뒤 타이머는 `isShowingStill`·회차 검사에서 아무것도 하지 않고 끝난다(소스상 무해). 실행에서 "동작 없음"을 기록한 적은 없다.

#### B. BlankRepro v2 계약 [제안]

**B-1. v1 보존**
- `BlankReproSelfTest.swift`(`056635e8…`), `-OTFBlankReproTest`, `blankrepro-v1` 스키마, 판정 규칙을 바꾸지 않는다.
- T223·T227 결과는 그대로 둔다. T227의 40개 INCOMPLETE를 v2 규칙으로 다시 판정하지 않는다.

**B-2. v2 식별**
- 새 파일 `BlankReproV2SelfTest.swift`(전체 `#if DEBUG`)
- 실행 인수 `-OTFBlankReproV2Test`(+ `-OTFProductionPreviewP1`). v1 인수와 함께 주면 실행하지 않고 setup 오류로 남긴다.
- 결과 `<folder>/blankrepro-v2-result.json`, 스키마 `blankrepro-v2`. 입력은 v1과 같은 `sources/br-SD709.mp4`·`br-SD601.mp4`(T223 해시 고정)
- v1의 공개 도우미(`Sampler`, `describe`, `matches`, `sha256`)는 호출만 하고 v1 파일은 고치지 않는다. 키 입력·재생 시작은 v2 자체 함수로 한다(B-4·C).

**B-3. 그대로 유지하는 것**
- 8조합 × 5회 = 40작업 목록, 정지 프레임 60/105/150/195/240, 재생 시작 30
- 4 ms 표본(같은 타이머·같은 빈 표본 정의 `!isShowingStill && !(isReadyForDisplay && currentItem != nil)`), 사전 200 ms·완료 제한 5초·사후 300 ms 창, 표본 간격 50 ms 한도, 잘림·KVO 유실 검사
- 실제 경로·재생 상태 사전 조건, Split +1·Undo −1 효과, 교체 KVO, 새 항목 준비 귀속(하강 뒤 회복)
- **빈 표본이 1개라도 있으면 REPRODUCED**(교정 실패)이며, 다른 표식이 이를 가리지 않는다.

**B-4. 경로별 정확한 generation 전이(일괄 "+1 또는 +2" 허용 없음)**
- 작업마다 B-5 trace에서 **관측 편집 경로**를 정한다.

| 관측 경로 | 판정 근거(모두 trace) | 기대 전이 |
| --- | --- | --- |
| `cover` | 현재 덮개 요청 1개, 그 `done(shown: true)`, 무대 `show` 1회 | `g0 → g0+1`(원인 `stillRebuild.invalidate`) → `g0+2`(원인 `timelineChanged`). 그 밖 전이 0 |
| `stillNotShown` | 요청은 있으나 `done(shown: false)` | 기록만 한다. 이 40작업의 기대 경로가 아니므로 INCOMPLETE |
| `directRebuild` | 덮개 요청 없이 `timelineChanged` | 기록만 한다(기대 +1). 이 40작업에서는 INCOMPLETE |

- 40작업 모두의 **기대 경로는 `cover`**다(영상 클립 Split과 그 Undo는 영상 입력을 바꾸고, T223 fixture는 디코딩 가능하다).
- `cover`에서 NOT_REPRODUCED가 되려면 다음이 모두 참이어야 한다.
  1. 명령 뒤 generation 전이가 정확히 두 개이고 원인이 표와 같다. 원인이 기록되지 않은 전이가 있으면 INCOMPLETE다.
  2. `g0+1`에서 시작된 재구성 0개(무효화 전용).
  3. 재구성 시작 1개(`g0+2`), 설치 1개(`g0+2`), 버린 재구성 0, 실패 0. 적용 세대는 `g0 → g0+2`로만 바뀐다.
  4. 교체 KVO 정확히 1회(새 비nil 항목), `itemReplacements` +1. 설치 trace의 항목 = 최종 현재 항목
  5. 같은 단조 시계에서 `show.t < install.t ≤ 교체 KVO t`
  6. 그 항목의 `readyOwned` 뒤 `release:ready` 정확히 1회, 적용(`g0+2`) 뒤. 상한 걸기 1, `timeout` 0, 다른 해제 이유 0
  7. 창 유효(간격 ≤ 50 ms, 잘림 0, KVO 유실 0), 빈 표본 0
  8. C의 입력 조건 충족
- **고의 무효화와 중복 재구성의 구별:** `g0+1`에 재구성 시작 기록이 없으면 무효화다. 시작했다가 버려졌으면 중복 재구성이며, 그 작업은 INCOMPLETE(사유 `duplicateRebuild`)다.

**B-5. 결과 스키마 `blankrepro-v2`(구현 안 함)**
- **상단:** `schema`, `contractVersion: 2`, `v1Reference`(v1 파일 SHA-256), `contract`(v1 값 + `generationRule`, `inputRule: keyEventOnly`, 준비 매개변수), `fixtures`, `readiness`(C-2 결과), `session`(pid, 실행 경로, 활성·키 창 상실 사건 목록), `operations`, `combinations`
- **작업마다:** v1 필드 전부(호환), 그리고 아래 필드
  - `v1RuleOutcome`: v1 규칙으로 계산한 결과. 차이가 generation 규칙뿐임을 보이기 위함이다.
  - `expectedEditPath`, `observedEditPath`
  - `generationTransitions[{from,to,cause,tNs}]`, `invalidationOnlyGenerations`
  - `rebuilds{started[],installed[],droppedStale[{g,stage}],failed[]}`, `appliedTransitions`
  - `cover{requestId, doneShown, showNs, releaseNs, releaseReason, retentionNs, deadlineArms, deadlineFires[{acted,reason}], readinessRejections{outOfOrder,otherInstall,noDrop}}`
  - `ordering{showBeforeInstall, installBeforeKVO}`
  - `input{mode:"key-event", keyDownPostedNs, routedNs, routeConsumed, layer, readyAtCommand{active, frontmostPid, keyWindowIsEditor, editorAcceptsShortcuts}}`, `inputOutcome`
- **판정 이름:** `outcome`은 v1과 같은 REPRODUCED / NOT_REPRODUCED / INCOMPLETE / NOT_RUN이다. `inputOutcome`은 따로 KEY_EVENT_VERIFIED / ACTIVATION_FAILED / FOCUS_LOST / KEY_NOT_ROUTED로 둔다.
- **G1 v2 PASS 조건:** 40/40 NOT_REPRODUCED, 40/40 KEY_EVENT_VERIFIED, 세션 수준 실패 0, 원시 표본 재검증 불일치 0. 그 밖에는 PASS가 아니다.

#### C. 키보드 준비 계약 [제안]

**C-1. T227 관측과 공백**
- [관측] 앱 trace 44줄 모두 `appActive=false editorKey=false`(T223은 47줄 모두 `appActive=true`, 그중 46줄 `editorKey=true`). 결과 setup에 `mode.direct`. 과거 EditFix 실행에도 다른 앱이 앞에 있어 같은 대체가 일어난 기록이 있다(app/README).
- [소스] `LaneSelfTest.regainFocus`는 3초 안에 `NSApp.isActive && keyWindow === w`가 되지 않으면 **조용히** `direct = true`로 바꾼다. 이후 `key()`는 `directKey`로 같은 저장소 함수를 바로 부른다.
- [소스] 합성 키는 `NSApp.postEvent` → `sendEvent` → 로컬 감시 → `KeyRouting.route`로 간다. 편집 실행에는 `editorAcceptsShortcuts`(키 창이 편집기, 또는 앱 활성 + 주 창이 편집기, 시트·모달·알림 없음, 텍스트 초점 없음)가 필요하다. 그래서 비활성 앱에서는 키를 보내도 편집이 일어나지 않는다.
- [공백] 앱 로그는 앱 하위 시스템만 담았다. 활성화 요청 결과, 그 시점 맨 앞 앱, 거부 이유는 기록되지 않았다. **원인은 UNCONFIRMED**다.
- [가설] 실행 몇 초 전 소유자가 다른 앱(질문 창)에서 입력했고, macOS의 협조형 활성화가 요청을 받아들이지 않았을 수 있다.

**C-2. 첫 작업 전 준비 관문(제한 시간 있음, 권한 추가 없음)**
1. **실행기(앱 밖):**
   - 정확한 PID·인스턴스 1개·argv·실행 파일 해시(기존 `identity.txt` 방식)
   - 시작 직전 소유자에게 조작 중지를 안내한다. 소유자 응답 뒤 고정 대기를 둔 다음 실행한다.
   - `ioreg -c IOHIDSystem`의 HIDIdleTime을 읽기 전용으로 기록한다. **보조 증거일 뿐 준비의 증명이 아니다.**
2. **앱 안(v2):**
   - `NSApp.activate()` + `makeKeyAndOrderFront`, 고정 제한 시간(제안 10초, 값은 구현 전 소유자 결정) 안에서 다음이 **모두** 참인지 확인한다.
     - `NSRunningApplication.current.isActive`
     - `NSWorkspace.shared.frontmostApplication?.processIdentifier == 자기 pid`
     - `NSApp.keyWindow === 편집기 창`, `NSApp.mainWindow === 편집기 창`
     - 첫 응답자가 텍스트 입력이 아님, `attachedSheet == nil`, `NSApp.modalWindow == nil`, 알림 없음
     - `KeyRouting.editorAcceptsShortcuts(store) == true`
     - 실행 기록의 pid = 실행기 pid
3. **탐침 키:** 편집 상태를 바꾸지 않는 키(도구 V, 이미 선택 도구)를 실제 이벤트로 보낸다. KeyRouting trace에서 소비됐는지와 타임라인·기록이 그대로인지 확인한다.
4. **실패 처리:** 하나라도 실패하면 측정 작업을 시작하지 않는다. 40작업 모두 NOT_RUN, `inputOutcome = ACTIVATION_FAILED`로 남긴다. **직접 경로로 바꾸지 않는다.**

**C-3. 작업 중 감시**
- 활성 상실(`didResignActive`)과 편집기 창 키 상실(`didResignKey`) 알림을 시각과 함께 기록한다.
- 각 명령 직전에 C-2의 조건을 다시 읽어 `readyAtCommand`로 남긴다.
- 상실이 일어나면:
  - 그 작업은 INCOMPLETE(`FOCUS_LOST`)다.
  - 남은 작업은 NOT_RUN(`FOCUS_LOST`)이다.
  - 다시 활성화하거나 직접 경로로 바꾸지 않는다.

**C-4. 작업마다 필수 입력 증거**
- 보낸 keyDown과 같은 이벤트 시각·키 코드가 `KeyRouting.route`에서 소비됨(B-5 trace)
- 그에 맞는 편집 효과(클립 수)와 저장소 진입 기록
- 재생 작업의 Space도 같은 조건으로 확인한다.
- 세션 안 직접 경로 사용 0. v2는 `LaneSelfTest.regainFocus`·`key`를 부르지 않는다.
- 이 조건이 깨지면 `KEY_NOT_ROUTED`이며, 그 작업은 NOT_REPRODUCED가 될 수 없다.
- 손쉬운 사용·화면 기록 권한은 요청하지 않는다.

#### D. G2/G3 증거 보강 [제안]

**D-1. 보존하는 T227 결과:** 덮개 40/40, 교체 전 덮개 37/40, 3건 NOT_ESTABLISHED, 이른 해제 0, 최대 유지 44.4 ms, 해제 이유 NOT_ESTABLISHED.

**D-2. 최소 DEBUG 증거(모두 `#if DEBUG`, 같은 단조 시계, 상한 있는 링 버퍼, 버림 수 기록)**
- **ProjectStore `editTraceForTest`**
  - `gen(value, cause)`: 두 증가 지점에 원인 이름을 남긴다. 그 밖 지점에서 바뀐 값은 v2가 `unattributed`로 판정한다.
  - `cover.request(id)`, `cover.done(id, shown, current)`, `cover.releaseGen(r)`
  - `rebuild.start(g)`, `rebuild.stale(g, stage: plan|p1)`, `rebuild.install(g, item)`, `rebuild.seek(g, finished)`, `rebuild.applied(g)`, `rebuild.failure(g)`
  - `deadline.arm(epoch, token)`, `deadline.fire(token, acted, reason)`
  - `edit.enter(split|undo|redo, source)`
- **PlayerNSView:** 기존 `stillEventsForTest`(show·install·readyOwned·release:이유)에 준비 사건 거절 이유(순서 뒤바뀜, 다른 설치, 하강 없음)를 더한다.
- **KeyRouting:** `route` 결과(이벤트 시각, 키 코드, 수정 키, 층, 소비 여부)를 링 버퍼로 남긴다. `KeyTrace`·`-OTFKeyTrace`는 바꾸지 않는다.
- 이 기록은 대기 지점·순서·제품 결정을 바꾸지 않는다. Release 빌드에는 들어가지 않는다.

**D-3. 판정에 쓰는 방법**
- 순서: `show.t`와 `install.t`, 교체 KVO 시각을 직접 비교한다. 4 ms 표본 해상도에 기대지 않는다.
- 유지 시간: show → release 사건 시각
- 해제 이유: 사건 이름
- 오래된 callback 거절: `cover.done(current: false)`, `rebuild.stale`, `deadline.fire(acted: false)`, 준비 거절 이유
- 일반 편집 중 `timeout` 해제는 **교정 실패**다. 1000 ms 상한 값은 그대로 둔다.
- 물리 화면 표시는 여전히 관측하지 않는다.

**D-4. G3 비교 방법**
- T227 시간은 입력 방식(직접 경로)이 T223(키 이벤트)과 달랐다. 따라서 **T227과 T223의 차이를 모두 교정 탓으로 돌리지 않는다.** T227 값은 별도 RECORD로 남긴다.
- 비교 기준은 키 이벤트로 실행한 v2 작업과 T223의 같은 fixture·같은 표본 방식이다.
- 공통 구간만 비교한다: 명령 → 교체 KVO, 교체 → 준비 KVO, 명령 → 적용 표본, 명령 → 완료.
- v2에서만 가능한 분해는 따로 둔다: 명령 → 키 소비, 키 소비 → #1, #1 → 덮개 표시(디코딩 대기), 표시 → 설치, 설치 → readyOwned, readyOwned → 해제, 설치 → 적용.
- 조합별 최소·중앙값·최대만 보고하고 수치 기준은 만들지 않는다.

#### E. 이후 순서와 G4/G5 의존 [제안, 각각 별도 승인]

| 작업 | 내용 | 진행 조건 |
| --- | --- | --- |
| task 229 | DEBUG 전용 v2 검사와 키보드 준비 구현(아래 경계). 컴파일·실행 없음 | 이 설계 승인, 준비 제한 시간 값 결정 |
| task 230 | guarded DEBUG 빌드 1회(T226 절차, 새 결과 ID) | task 229 소스 수락 |
| task 231 | G1 v2 세션 1회 → G2/G3 분석 → (게이트) 번호 fixture 생성 1회 → G4 1회 | task 230 수락. G1 v2 PASS와 G2 필수 근거(순서·해제 이유·소유)가 있어야 fixture·G4로 간다 |

**task 229 소스 경계(제안)**
1. 새 파일 `app/OnTheFrame/BlankReproV2SelfTest.swift`(전체 `#if DEBUG`)
2. `OnTheFrameApp.swift`: DEBUG 분기 4줄(`-OTFBlankReproV2Test`)
3. `ProjectStore.swift`: D-2 trace 호출만(`#if DEBUG`, 기존 문장·순서·await 불변)
   - `stillRebuild` 증가·요청·callback
   - `timelineChanged` 증가, 재구성 Task의 시작·버림 2곳·설치·탐색·적용·실패
   - `armCoverDeadline` 걸기·발화
   - `splitAtPlayhead`·`undo`·`redo` 진입
4. `ContentView.swift`(`PlayerNSView`): 준비 거절 이유 기록(`#if DEBUG`)
5. `KeyRouting.swift`: `route` 결과 링 버퍼(`#if DEBUG`)
6. **바꾸지 않음:** `BlankReproSelfTest.swift`, `CoverContinuitySelfTest.swift`, `LaneSelfTest.swift`, 제품 generation·덮개·해제 로직, 1000 ms 상한, CIContext 구성

**선택 항목(소유자 결정)**
- (a) G4가 같은 무음 직접 경로 대체를 타지 않도록 `CoverContinuitySelfTest`에 C-2 관문을 넣는다. 넣지 않으면 G4 결과의 `mode.direct`는 키 경로 주장에 대해 INCOMPLETE로 미리 정해 둔다.
- (b) H-1을 위한 시나리오 S3b(디코딩 대기 중 탐색)를 G4에 추가한다. 넣지 않으면 H-1은 열린 위험으로 남는다.

**G4 요구 유지:** S1–S12 전부. 디코드 프레임 번호, 빠른 연속 편집, 덮개 중 탐색, 빈틈·의도된 검정, 소리만 전환, timeout·실패 회복, 대체 세대, 색(RECORD), 자막, Spectrum, Transform. 번호 fixture 설계(§0.53 F)도 그대로다.

**G5 목록과 선행 조건(§0.55 H 보완, 항목 삭제 없음)**

| 항목 | 상태 | 선행 조건 |
| --- | --- | --- |
| G5-1 EditFix(`B.inspectorNoBlank`, `B.dragNoBlankNoReplacement`) | 제안 | 기존 fixture 5개 해시 복사, 기존 `otf-dev verify-editfix`, 키 준비 관문 상태 기록 |
| G5-2 Transform / G5-3 Lane / G5-4 Shortcut / G5-5 Preview | 제안 | 같은 방식(verify-overlay·verify-lanes·결과 JSON·verify-preview) |
| G5-6 SpectrumOverlay / G5-7 SpectrumLifecycle | 제안 | 결과 JSON. Lifecycle의 relink 입력 준비 방식은 승인 전 확인 |
| 자막(`-OTFSubtitleTest`) | **PENDING_BUILD** | `OTF_SUBTITLE_DIAGNOSTICS` 진단 타깃이 필요하다(`scripts/build-subtitle-diagnostics.sh`). 별도 guarded 빌드 승인 전에는 NOT_RUN. G4 S9는 일부만 대신한다 |
| A-010 프레임 0 | **실행 계약 미확정** | 후보: 앱 `-OTFLayerDiag`(T226 앱에 포함, `scripts/layer-diag.sh` 방식) 또는 Engine 진단 시험(`OTF_PREVIEW_DIAG=1`, 컴파일 필요). 소유자가 경로를 고른다. 재현이 없다고 해결로 보지 않는다 |
| 재생 의도·탐색 정착 | 부분 | G5-4·G5-5와 G4 S3로 일부만 덮는다 |
| 수명 주기·취소 | 제안 | G5-7과 기존 감사 의무. 감사 항목을 닫지 않는다 |

- G5는 G1 v2와 G4가 통과한 뒤에만 승인 요청한다.
- 저장소 스크립트(`swift build`·`rm -rf` 포함)는 그대로 쓰지 않는다.
- 이후 실제 영상 수동 확인은 소유자의 **다른 실제 영상**으로 하고, 고정 fixture(T223·번호 fixture)는 대조용으로 유지한다.

**필요한 소유자 승인:** (1) 이 v2 계약과 판정 기준, (2) 키보드 준비 관문과 제한 시간 값, (3) task 229 소스 경계와 선택 항목 (a)·(b), (4) A-010 실행 경로 선택, (5) 자막 진단 타깃 빌드 여부(별도 작업).

**유지:** P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, L-4 MEASURED_RECORD, L-4 성능 수락 PENDING, CIContext NON_SHARED, 검은 화면 원인 UNCONFIRMED, Preview correction ACCEPTANCE_PENDING, **T227 G1 FAIL**, D-020 변경 없음, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED. 알려진 픽셀·색 실패 4개, A7, A14, 수명 주기 감사 의무, G4 저장 감사 항목(guard-enforcement 불일치 미해결), 과거 회귀 판정을 그대로 둔다. 교정 수락, 키 경로 재검증 성공, P2·P3 준비를 주장하지 않는다.

### 0.57 BlankRepro v2·키보드 준비·G4 보강 구현 (task 229, 2026-12-07) [DEBUG 소스 구현 · 정적 검토만 · 컴파일·실행 0 · ACCEPTANCE_PENDING]

**범위.** 소유자는 2026-12-07에 task 228의 조사와 설계(§0.56)를 수락했다. 승인 범위는 다음과 같다.
- 의도된 generation +2 의미를 유지한다.
- BlankRepro v1을 그대로 보존한다.
- v2 계약, 10초 키보드 준비 관문, DEBUG trace를 구현한다.
- 같은 준비 관문을 G4에 적용하고 S3b를 추가하며, H-2·H-3 검증을 강화한다.
- A-010 LayerDiag을 소스로 검토한다.

이번 작업은 DEBUG 검증 소스와 문서만 바꿨다. 컴파일, 타입 검사, 빌드, 시험, 앱 실행, fixture 생성은 하지 않았다. 따라서 "완료"는 구현과 정적 검토를 뜻하며, 컴파일 성공이나 실행 검증을 뜻하지 않는다. **T227 G1 FAIL**과 T223(40/40 REPRODUCED, 빈 표본 224)은 그대로다.

**A. 바뀐 파일 [소스]**

| 파일 | 변경 전 | 변경 뒤 | 변경 성격 |
| --- | --- | --- | --- |
| `app/OnTheFrame/BlankReproV2SelfTest.swift` | 없음 | `a01aef1b…` | 새 파일(427줄, 전체 `#if DEBUG`) |
| `app/OnTheFrame/KeyboardReadiness.swift` | 없음 | `d7f70561…` | 새 파일(253줄, 전체 `#if DEBUG`): `EditTrace`와 `KeyboardReadiness` |
| `app/OnTheFrame/OnTheFrameApp.swift` | `0ce0961d…` | `53462cce…` | DEBUG 실행 분기 4줄 |
| `app/OnTheFrame/ProjectStore.swift` | `9431cbfc…` | `95818c47…` | DEBUG trace 호출과 원인 이름 표시만 |
| `app/OnTheFrame/ContentView.swift` | `d4454de1…` | `6b3ec1c3…` | DEBUG trace 호출만(`PlayerNSView`) |
| `app/OnTheFrame/KeyRouting.swift` | `8d4c248c…` | `934a56f8…` | DEBUG trace 호출만(`route`) |
| `app/OnTheFrame/CoverContinuitySelfTest.swift` | `e784fc0a…` | `f72e2cc8…` | 승인된 G4 추가: 준비 관문, S2b, S3b, S6b, H-3 요약, S2·S8 보강 |

- **보존 확인:** `BlankReproSelfTest.swift` `056635e8…`, `LaneSelfTest.swift` `53abb06a…` 모두 그대로다. Engine 파일은 하나도 바꾸지 않았다.
- **추가만 했다는 증거:** 위 네 제품 파일(`OnTheFrameApp`·`ProjectStore`·`ContentView`·`KeyRouting`)은 삽입한 줄을 세션 임시 사본에서 거꾸로 제거하면 변경 전 해시와 정확히 같아진다. 즉 기존 문장, 실행 순서, await 경계, 동기화, 제품 상태는 바뀌지 않았다.
- **DEBUG 격리:** 새 기호(`EditTrace`, `KeyboardReadiness`, `generationReasonForTrace`, `deadlineFireDetailForTest`, `BlankReproV2SelfTest`)는 제품 파일에서 모두 `#if DEBUG` 안에서만 쓰인다. 조건부 컴파일을 줄 단위로 추적해 확인했다. trace는 자체 검사가 `EditTrace.start()`를 부를 때만 켜진다. 꺼져 있으면 `record`가 첫 줄에서 돌아가고, 기록 문자열은 `@autoclosure`라서 만들지도 않는다.

**B. v2 계약 [소스]**
- **실행:** `open -n -W -a OnTheFrame.app <folder> --args -OTFBlankReproV2Test -OTFProductionPreviewP1`
- **결과:** `<folder>/blankrepro-v2-result.json`, 스키마 `blankrepro-v2`
- **v1과 같은 것:** 40작업 목록, T223 fixture(`sources/br-SD709.mp4`, `br-SD601.mp4`), 200/300 ms 창, 5초 상한, 4 ms 표본, 50 ms 간격 한도, 빈 대리 표본 정의, 재생 0.1초 진행 조건, 효과(클립 수) 검사, 교체 1회
- **덮개 경로의 NOT_REPRODUCED 조건:** 아래가 모두 참이어야 한다. 근거는 이 작업 구간에서 command 뒤에 기록된 `EditTrace` 사건이다.
  1. generation 전이가 정확히 두 개다: `g0→g0+1 reason=stillRebuild.invalidate`, `g0+1→g0+2 reason=timelineChanged`. 원인이 없는 전이(`unattributed`)나 세 번째 전이가 있으면 위반이다.
  2. 재구성 시작, 교체 호출, 설치, 적용이 각각 `[g0+2]`다. 버림과 실패는 0이다. `g0+1`에서 시작이 있으면 `duplicateRebuild`, 설치가 있으면 `installation at g0+1`로 기록한다.
  3. 덮개 요청 1, 덮개 표시(`wasHidden=true`) 1, 표시 < 교체 호출(`rebuild.replaceCall`) ≤ 교체 KVO
  4. 해제는 정확히 `[ready]`다. timeout 해제와 timeout drop은 0, 상한 설정은 1이다. 교체 호출 ≤ 설치 항목 표시 준비 소유(`host.ready result=owned`) ≤ 해제
  5. 표본, KVO, trace 증거가 완전하다(잘림·누락 0).

  일괄적인 "+1 또는 +2" 허용은 없다. 덮개 경로가 아니면(`stillNotShown`, `directRebuild`, `unknown`) "correction path not exercised" 위반이 된다.
- **판정:** 아래 전제 조건이 모두 참이고 빈 표본이 1개 이상이면 **REPRODUCED**다. 이때 다른 위반은 모두 `flags`에 따로 남긴다.
  - 경로, 재생 상태, 사전 정착, 사전 빈 표본 0
  - 명령 전 준비 상태 참, 키 입력 확인

  모든 조건을 만족하면 **NOT_REPRODUCED**, 그 밖은 **INCOMPLETE**(`reasons`)다.
- **결과 필드:** 작업마다 다음을 남긴다.
  - `outcome`, `reasons`, `flags`
  - `inputOutcome`(KEY_EVENT_VERIFIED / ACTIVATION_FAILED / FOCUS_LOST / KEY_NOT_ROUTED / NOT_ATTEMPTED), `inputDetail`, 키 시각, 처리 층
  - 명령 전후 준비 스냅숏, 초점 사건
  - `contract`(경로, 전이, 시작·교체·설치·적용·버림·실패 세대, 시각, 해제, 상한 사건, 위반)
  - **`v1RuleOutcome`·`v1RuleReasons`**(같은 측정에 v1 `classify`를 그대로 적용한 결과)와 `v1`(v1 측정 레코드 전체, 원시 표본 포함)
  - `trace`, `traceDroppedDelta`
- **보고서 필드:** `readiness`, `sessionFailures`, v2·v1 규칙별 조합 표, 개수(`outcome.*`, `input.*`, `v1Rule.*`, `path.*`), trace 상한·총수·손실, `sessionTrace`, **`g1v2`**
- **G1 v2 PASS:** 40/40 NOT_REPRODUCED, 40/40 KEY_EVENT_VERIFIED, 세션 실패 0, trace 손실 0. 그 밖은 `FAIL`이고 이유를 함께 남긴다.

**C. v1 보존 [소스]**
- v1 파일, 실행 인수 `-OTFBlankReproTest`, 결과 파일 이름, 스키마 `blankrepro-v1`, 판정 코드는 바꾸지 않았다(`056635e8…`).
- v2는 v1을 실행하지 않는다. v1에서는 고정 상수, `Sampler`, `EventRecorder`, `analyse`, `classify`, `combine`, `matches`, `describe`, `sha256`만 읽기 전용으로 다시 쓴다.
- 과거 판정은 다시 계산하거나 바꾸지 않았다.

**D. 키보드 준비 관문 [소스]** `KeyboardReadiness`를 v2와 G4가 같이 쓴다.
- **첫 관문 `establish`:** 최대 10초 동안 50 ms마다 상태를 읽는다. 2초마다 활성화를 요청한다(`NSApp.activate()`·`makeKeyAndOrderFront`, 요청 수 기록). 다음이 모두 참이어야 한다.
  - 같은 번들 실행 인스턴스가 1개
  - 앱 활성, 맨 앞 앱의 pid가 자기 pid
  - 키 창·주 창이 편집기
  - 첫 응답자가 텍스트 입력이 아님, 시트·모달·알림 없음
  - `editorAcceptsShortcuts == true`
- **탐침:** 그다음 실제 V 키(키 코드 9)를 앱 이벤트 큐로 보낸다. KeyRouting trace에서 같은 시각·키 코드의 `result=consumed`를 확인한다. 타임라인, Undo 깊이, Redo 가능 여부가 바뀌지 않았는지도 확인한다.
- **첫 관문 실패:** 창 조건 실패는 `ACTIVATION_FAILED`, 탐침 실패는 `PROBE_FAILED`로 기록한다. v2는 40작업 모두 NOT_RUN(`ACTIVATION_FAILED`)으로, G4는 모든 시나리오를 NOT_RUN으로 둔다. 직접 저장소 호출로 바꾸는 경로는 코드에 없다.
- **키마다:** 보내기 전에 같은 조건을 다시 읽는다(스냅숏). 보낸 뒤에는 KeyRouting 처리 결과를 확인한다.
- **초점 감시:** `FocusMonitor`가 `didResignActive`와 편집기 창의 `didResignKey`를 관찰만 한다.
- **v2 실패 처리:**
  - 작업 중 초점을 잃음: 그 작업은 FOCUS_LOST, 남은 작업은 NOT_RUN(부분 증거 보존). 유효한 빈 표본은 숨기지 않는다.
  - 처리되지 않은 키(`KEY_NOT_ROUTED`): 그 작업은 INCOMPLETE, 세션은 계속한다(G1 v2는 FAIL).
- **G4 실패 처리:** 입력 실패(초점·미처리 키 모두)가 처음 생기면 `inputDegraded`를 기록한다. 이후 PASS/FAIL은 INCOMPLETE로 바뀌고 남은 시나리오는 NOT_RUN이다.
- **바꾸지 않은 것:** HIDIdleTime은 외부 실행기의 보조 증거로만 쓰고 앱은 읽지 않는다. 새 권한을 요청하지 않는다. `LaneSelfTest.regainFocus`·`key`·`directKey`, 제품 키 라우팅, 초점 조건은 쓰지도 바꾸지도 않았다.

**E. DEBUG trace 스키마 [소스]** `EditTrace.Event` 필드는 다음과 같다.
- `seq`, `t`(uptime ns, 단일 단조 시계)
- `op`(자체 검사가 정한 작업 번호, 작업 밖은 0)
- `kind`
- `gen`·`applied`(기록 순간 저장소 값)
- `epoch`(무대 회차)
- `g`(사건이 속한 세대)
- `request`(덮개 요청 번호)
- `item`(AVPlayerItem 식별자)
- `detail`(`key=value`)

| 지점 | 사건 |
| --- | --- |
| `ProjectStore` | `edit.split`·`edit.undo`·`edit.redo`(편집 진입), `edit.directRebuild`(덮개 경로 아님) |
| | `gen`(`generation.didSet`; `from`·`to`·`reason`). 원인 이름은 증가 직전에 둔다: `stillRebuild.invalidate`, `timelineChanged`, `rejectUnsupported`, `timelineChanged.imageEmpty`, `imagePreviewRebuild`. 그 밖은 `unattributed` |
| | `cover.begin`, `cover.decodeBegin`(디코딩 요청 프레임), `cover.request`, `cover.decodeComplete`, `cover.callback`(shown·현재 요청), `cover.releaseTarget`, `cover.drop`(이유), `apply.releaseCheck` |
| | `rebuild.start`, `rebuild.discard`(plan / p1Selection 단계), `rebuild.replaceCall`, `rebuild.install`(경로), `rebuild.seekDone`, `rebuild.applied`, `rebuild.failure`, `rebuild.overlayOnly` |
| | `deadline.arm`(token·epoch·due), `deadline.armSkipSameEpoch`, `deadline.fire`(token·현재 token·회차·표시·끌기·`outcome=timeout/staleToken/noop`), `deadline.timeoutDrop`; `seek.request` |
| `PlayerNSView` | `cover.show`(wasHidden·레이어 수·회차), `cover.release`(이유), `cover.hideNoop`, `cover.releaseArm`, `cover.releaseCheck`(notCurrentItem / readinessNotOwned / layerNotReady / release), `host.install`, `host.ready`(staleSeq / otherInstall / noInstalledItem / drop / noPriorDrop / alreadyOwned / owned) |
| `KeyRouting.route` | `key.route`(키 코드, 수정 키, 키 시각 비트, 층, `begin`/`consumed`/`passed`/`already`) |
| 준비 관문 | `readiness.window`, `readiness.probe`, `readiness.focusLost` |

- **연결 규칙:** 작업은 `op`, 덮개는 `request`·`epoch`, 재구성은 `g`, 항목은 `item`, 키는 키 시각 비트로 묶는다.
- **기록 위치:** 사건은 실제 전이 지점에서만 기록하고 나중에 다시 만들지 않는다. `deadline.fire`의 판단 값은 바로 아래 guard와 같은 값을 같은 차례에서 읽는다.
- **저장 한도:** 실행 전체 16,384개. 넘으면 `dropped`를 세고, 결과에 "trace loss"로 남겨 불완전 증거로 판정한다.
- **실행 맥락:** 모든 기록은 main actor에서만 일어난다.

**F. G4 목록(covercontinuity-v2) [소스]**
- **유지(기대값 그대로):** S1–S12의 시나리오와 판정
- **입력 변경:** S1·S2의 재생 시작과 정지 Space, 모든 Split/Undo/Redo가 준비 관문을 거친 실제 키로 바뀌었다. 직접 경로 대체는 없다. S12 `setTransform`은 원래 설계대로 저장소 호출이며 `NO_KEY`로 기록한다.
- **S2·S8 보강(H-2):** 각 작업 trace로 다음을 검사한다.
  - `noStaleInstall`: 교체·설치 사건의 g == 그때 generation
  - `supersededRejected`: 모든 시작이 설치·버림·실패 중 하나로 끝남. S8은 버림 ≥ 1도 요구
  - `latestCoverOwnership`: `ready` 해제 때 gen == applied
  - `noTimeoutRelease`: 일반 편집의 timeout은 FAIL
  - 전이 RECORD: 겹친 명령에는 +2 규칙을 쓰지 않는다
- **S2b(H-2, 새로):** Split 키를 보낸 뒤 trace에서 `cover.decodeBegin`을 보고, `cover.show` 전에 Undo 키를 큐에 넣는다. trace에서 Undo 진입이 첫 요청의 callback보다 먼저이고 그 callback이 `shown=false`일 때만 실행된 것으로 본다. 그 경우 위 H-2 검사와 최종 상태·빈 표본 검사를 한다. 아니면 H-2 검사는 NOT_EXERCISED다.
- **S3b(H-1, 새로):** Split 키를 보낸 뒤 `cover.decodeBegin`을 관측하면, `cover.show` 전에 다른 프레임(90 → 200)으로 탐색한다. trace에서 탐색 요청이 디코딩 시작 뒤이고 그 전에 덮개 표시가 없을 때만 실행된 것으로 본다.
  - `obsoleteCoverNotShown`: 탐색 뒤 덮개 표시가 있고 그 원본 프레임(디코딩 요청 프레임)이 마지막 탐색 대상이 아니면 FAIL
  - `finalFrameLatestSeek`: 항목 시각과 재생 헤드
  - `decodedIdentity`: 번호 fixture가 있을 때만
  - 창에 들어가지 못하면 NOT_EXERCISED다. 고정 대기는 쓰지 않는다.
- **S6b(H-3, 새로):** 편집 A의 `deadline.arm` 기록(`due`)을 기준으로, A의 상한 300 ms 전에 편집 B(Undo)를 시작한다. B의 덮개는 기존 DEBUG 재구성 지연 600 ms로 유지한다(1000 ms 상한 미만, S3·S6·S11과 같은 기존 장치).
  - A의 상한이 B 덮개가 보이는 동안 깼을 때만 실행된 것으로 본다.
  - `staleDeadlineIgnored`: 결과가 `staleToken`·`noop`이고 B에 timeout 해제가 없음
  - `newerCoverRelease`: B 해제가 `ready`, timeout 0
  - 아니면 NOT_EXERCISED다.
- **H-3 실행 전체 요약:** 모든 `deadline.fire`의 결과별 개수와, 덮개가 없을 때 깬 무해한 callback 수를 센다. 하나도 없으면 NOT_EXERCISED다. `timeoutDropsMatchOwnDeadline`은 모든 timeout drop 앞에 같은 token의 `outcome=timeout` 발화가 있어야 한다.
- **그대로 둔 요구:** 프레임 동일성, 의도된 검정 프레임, 타임라인 빈틈, 소리만, 실패, 색, 자막, Spectrum, Transform. 1000 ms 상한과 제품 시간도 그대로다.

**G. H-1/H-2/H-3 범위와 한계 [소스·가설]**
- **H-1:** 소스상 디코딩 대기 중 탐색은 덮개를 내리지 않는다(`stillReleaseGeneration`이 아직 nil). 그래서 S3b는 FAIL이 나올 수 있다. FAIL은 제품 교정 필요 여부에 대한 증거이며, 교정은 이번 범위 밖이다(별도 승인).
  - 덮개 원본 프레임은 디코딩 요청 프레임(trace)으로만 판단한다. 물리 화면은 관측하지 않는다.
  - 디코딩이 1 ms 감시 주기보다 빨리 끝나면 NOT_EXERCISED가 된다.
- **H-2:** 실제 키 두 개의 큐 순서와 디코딩 시간(T227에서 대략 25–56 ms)에 달려 있어 NOT_EXERCISED가 될 수 있다.
- **H-3:** S6b는 기존 DEBUG 재구성 지연을 써서 겹침을 만든다(제품 시간 변경 없음). 무해한 발화가 관측되지 않으면 NOT_EXERCISED로 남긴다.

**H. A-010 LayerDiag 적합성 [소스 검토]**
- **실행:** `LayerDiagSelfTest`, `-OTFLayerDiag`. T226 DEBUG 앱에 문자열이 있다. `layer-diag.sh`는 `-OTFLayoutSuite dev.ontheframe.test.layout -OTFLayerDiag`로 부른다.
- **fixture:** 생성 fixture 5개(`otf-N2997.mp4`·`otf-P25.mp4`·`otf-VFR.mp4`·`otf-F23976.mp4`·`otf-H5994.mov`, `app/.build/test-work/fixtures/`에 있음)를 `<folder>/sources/`로 복사한다.
- **측정 범위:**
  - 원래 실패한 섞인 타임라인을 `loadTimelineForTest`로 올린다(일반 재구성: 새 항목 → 교체 → 재생 헤드 0 정밀 탐색). 이를 3회 반복한다.
  - 적용을 감지한 뒤 1.5초 동안 10 ms마다 다음을 따로 기록한다: 비디오 출력의 시각 0 새 버퍼, 일시정지 상태 `AVPlayerLayer.displayedPixelBuffer()`가 바뀔 때마다. 각 프레임은 1920×1080 BGRA 원시 파일로 둔다.
  - 판정은 오프라인 `otf-dev verify-layer`가 화면 코드로 한다. 기대값은 25 fps 원본 13/30 s의 `id71#10`이다.
- **판단:** 기존 A-010 시간 의무(새 항목의 첫 정밀 탐색에서 시각 0 프레임 동일성, 출력과 앱 레이어 두 수준)를 일반 재구성 경로에서 확인하는 데는 **적합하다(조건부)**.
- **한계:**
  1. 편집 덮개 경로를 거치지 않는다. task 225 덮개 자체는 시험하지 않고, A-010 비악화만 본다.
  2. P1 플래그 인수가 없고 설치된 Preview 경로를 기록하지 않는다. P1 켜짐 실행은 인수를 더해야 하며, 섞인 fixture의 P1 적격 여부는 미확인이다.
  3. 시간 원점이 탐색 완료가 아니라 "적용 감지" 시점이다(5 ms 감시, 벽시계 `Date`). 지연은 대략값이다.
  4. 레이어 확인은 일시정지 상태만이고, 물리 화면은 관측하지 않는다.
  5. 이후 12회 재현이 없었다. 재현이 없다고 해결된 것은 아니다.
  6. `layer-diag.sh`는 `swift build`, fixture 생성 가능성, `rm -rf`를 포함한다. 현 규칙(빌드·삭제 금지)에서는 그대로 쓸 수 없고, 삭제 없는 guarded 실행기가 필요하다.
  7. `otf-dev`(2026-11-04 빌드)와 현재 Engine 소스의 대응을 확인하지 않았다(해시·출처 기록 필요).
  8. 원시 프레임이 장당 약 8 MB라 저장공간 감시가 필요하다.
- **보존:** Engine 진단 시험(`OTF_PREVIEW_DIAG=1`, 원래 실패한 `InputCompatibilityTests`, 컴파일 필요)은 대안으로 남겨 별도 승인을 받는다. LayerDiag 실행과 자막 진단 타깃 빌드는 하지 않았다(G5).

**I. 정적 검토와 남은 실행 위험**
- **확인함:**
  - v1·LaneSelfTest 불변, v2 덮개 경로의 정확한 두 전이. `commit(rebuild:false)`·`pauseForEdit`·`pause`는 generation을 바꾸지 않음을 소스로 확인했다.
  - 키 실패는 직접 경로 없이 NOT_RUN / INCOMPLETE로 분류된다.
  - trace의 단일 시계·main actor 전용·상한·손실 보고.
  - DEBUG 격리, 제품 파일은 추가만(역적용 해시).
  - G4 S1–S12 판정 코드는 그대로이며, 입력 실패 시에만 INCOMPLETE로 바뀐다.
- **위험 [미검증]:**
  1. 컴파일하지 않았다. strict concurrency complete 아래의 격리·자동 클로저·튜플 반환에서 오류가 날 수 있다.
  2. 초점 감시가 프로젝트 교체(`resetProject`·불러오기) 때 창 키 상태 변화를 잡아 세션이 멈출 수 있다(그대로 기록되며 숨기지 않는다).
  3. 인스턴스 수 조건 때문에 다른 OnTheFrame 인스턴스가 떠 있으면 ACTIVATION_FAILED가 된다.
  4. trace 기록이 측정 대상 경로에 약간의 작업을 더한다. 따라서 trace가 켜진 v2 시간과 T223 시간을 비교할 때 이 차이를 한계로 적는다.
  5. S2b·S3b·S6b는 NOT_EXERCISED가 나올 수 있다.
  6. G4 guard 강제 불일치는 미해결이다.
- **G3 비교 방법:** 키 이벤트로 실행한 v2 결과와 T223(같은 `br-` fixture, 해시는 결과에 기록)만, 공통 구간에서 비교한다. T227 시간은 입력 방식(direct-store-action)이 달라 관측 기록으로만 둔다. 수치 기준은 만들지 않는다.

**J. 갱신된 고정 목록(제안, 17개 — task 230에서 원래 적은 "16"을 보고 오류로 정정)**
- 기존 14개 중 변경 4개: `ProjectStore` `95818c47…`, `OnTheFrameApp` `53462cce…`, `ContentView` `6b3ec1c3…`, `CoverContinuitySelfTest` `f72e2cc8…`
- 새로 3개: `KeyRouting.swift` `934a56f8…`(이전 목록 밖, 변경됨), `BlankReproV2SelfTest.swift` `a01aef1b…`, `KeyboardReadiness.swift` `d7f70561…`
- 나머지 10개는 그대로다.
- T226 스냅숏 332개 중 327개는 그대로다. 다른 5개는 위 승인 파일이다.

**K. 제안: task 230 guarded DEBUG 빌드 1회**
- 현재 작업 트리를 `app/scripts/build.sh` 기본 설정으로 빌드한다.
  - DerivedData: `/Volumes/Data/ON-THE-FRAME-Builds/DerivedData/SpExportE4d-V2Build-T230-01`
  - 결과: 같은 이름의 Results 폴더
- 표준 guard를 그대로 적용한다: 컴파일러 RSS 1280 MiB, 예측 1536 MiB, 프로세스 트리 2.7 GiB, 동시 실행 1, 관리 저장공간 조기 중지 39.25 GiB(30 GiB 조사 / 35 GiB 소유자 검토).
- 빌드 전후에 17개 고정 목록(task 230에서 "16"을 정정)과 스냅숏을 확인한다.
- 바이너리 내용으로 `-OTFBlankReproV2Test`·`-OTFCoverContinuityTest`·`-OTFLayerDiag` 존재를 확인한다. 서명도 확인한다.
- Release 빌드, 시험, 앱 실행, 삭제는 하지 않는다.
- 컴파일 오류가 나면 멈추고 보고한다. 수정은 별도 승인을 받는다(소유자가 사전에 최소 수정 범위를 허용하면 그 범위만).

**L. 제안: task 231 조건부 검증**
1. T223 fixture를 격리 복사(해시 확인)한다. 소유자에게 키보드·마우스·다른 앱을 조작하지 말라고 안내한 뒤 G1 v2를 1회 실행한다.
2. G2/G3를 분석한다(trace 기반 순서·해제 이유·대체·늦은 callback 거절, T223과 키 이벤트 v2 비교).
3. 진행 게이트는 G1 v2 PASS다.
4. 통과하면 번호 fixture를 1회 생성한다(새 생성기 경로는 별도 확인).
5. G4(`covercontinuity-v2`)를 1회 실행한다.

재시도는 없다. 일반 편집 timeout 해제는 실패다. G5(A-010 경로 포함)와 자막 진단 타깃 빌드는 별도 승인이다. 그 뒤 수동 확인은 통제 fixture와 함께 서로 다른 실제 소유자 영상으로 한다.

**필요한 소유자 승인:**
1. task 229 구현 수락
2. task 230 빌드 1회와 컴파일 오류 시 처리 방식
3. task 231 순서와 게이트
4. A-010: LayerDiag(조건부 적합)을 guarded 실행기로 쓸지, Engine 진단 시험을 쓸지
5. 자막 진단 타깃 빌드(G5, 별도)

**유지:**
- P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED
- L-4 MEASURED_RECORD, L-4 성능 수락 PENDING
- CIContext NON_SHARED
- Preview 검은 화면 원인 UNCONFIRMED, Preview correction ACCEPTANCE_PENDING, T227 G1 FAIL
- D-020 불변, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED
- 알려진 화소·색 실패 4개, A7, A14, 수명 주기 감사 의무, 과거 회귀 판정을 보존한다.

### 0.91 Task 260 — 자막 Export 단계 시한·Export 활동 assertion·저장공간 조사 (2026-12-10)

*상태: 구현·자동 검증, 2026-12-10 소유자 승인으로 게시(소유자 수동 수락은 요청하지 않음).* 기준 `16d9763`. 바뀐 파일: `ExportActivity.swift`(새), `ExportService.swift`, `SubtitleExport.swift`, `T258SelfTest.swift`(DEBUG 기록), `Task260Tests.swift`(새).

*D-086 단계 시한.*
- 값: 30초(`SubtitleExport.ordinaryStageDeadline`). Spectrum 경로에는 제품 기본값이 없고 `stepTimeout`은 호출자 값이다. 기존 호출자가 모두 30초를 쓰므로 그 값을 재사용했다(불일치 기록, 새 길이 아님). `jobTimeout`은 일반 Export에 쓰지 않는다.
- 진행의 정의: 영상 큐의 원본 프레임 읽기(`copyNextSampleBuffer`)가 돌아오는 것. 시한은 개별 영상 프레임 읽기 하나에만 걸리고 돌아올 때마다 다시 시작한다. 전체 Export 시간이나 모든 파이프라인 단계를 제한하지 않으며, 전체 경과 시간은 비교하지 않는다.
- 만료: `pump.fail` → `wakeAfterFailure` → r3 `abortCompositor`(세션 소유, 한 번). 사용자 취소·대상 보호·재시도는 그대로다. 막힌 읽기에 `cancelReading`을 부르지 않는다(r1/r2 철회 유지).
- 범위 밖: 렌더 중(r3는 기다린다), writer 역압, 오디오 읽기, 마무리, 디코더·프레임워크 정지, 자막 없는 `AVAssetExportSession` 경로.

*D-087 활동.* `ExportService.exportPrepared`에서 사전 거절 뒤 `ProcessInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep)`를 잡고 `defer`로 모든 종료 경로에서 끝낸다(객체 해제 때도 한 번만). Export마다 객체가 따로라 겹친 Export가 서로의 보호를 끝내지 않는다. 시스템 잠자기 방지 비트를 뺐고 지속 설정은 없다. API 의미는 Xcode SDK `NSProcessInfo.h`로 확인했다(Apple 웹 문서는 도구에서 열리지 않았음).

*자동 검증.*
- Engine E1(계획 빌드 1): Task260Tests C0·D1·D2 통과, A1·A2 실패(해제 뒤 객체 해제를 중복 해제로 센 계수 결함, 시험이 Export가 끝난 뒤 표본을 잰 시각 결함). 실패를 보존했다.
- Engine E2(교정 1/2): Task260Tests+Task259Tests 12/12. C0 통제 시계: 3시간 분량 324001프레임이 계속 진행하면 오류 없음, 정확히 30초는 만료 안 함·30.05초는 만료(논리 시험, 실제 3시간 Export 아님). D1 제품 30초: 30.12초 실패, 임시 파일 제거, 출력 없음. D2: 시한 실패 때 기존 대상 보존, 1.5초 지연·진행 중 작업 완료, 실패, 막힌 읽기 중 취소(0.021초 뒤 종료), 재시도 동일, 원본 불변, 중복 0·미완료 0. A1·A2: 성공·취소·실패·사전 거절·겹침에서 획득 = 해제, 종료 뒤 0.
- 회귀 G1 74(6 skip) 실패 0, G2 18/18, G3 30/30, G4 18/18(재컴파일 0).
- 앱 T260-B1(`2a454c28…`, `-O`, `-Onone` 0, entitlements·bundle ID는 T259-B1과 같음): r3 7/7, 활동 획득 7 = 해제 7.
- 60초 2회, 실행 조건별 관찰(배수, w1/w2/w3): 활성화 실행 8.70·8.92/8.11·8.40/8.32·8.40, `open -g -j` 실행 8.71·8.90/8.32·8.24/8.45·8.53, 활동을 끈 `open -g -j` 대조 8.69·8.80/8.27·8.29/8.18·8.18. `-NSAppSleepDisabled`는 쓰지 않았다. 앞 화면·숨긴 창 상태가 유지되지 않았으므로 통제된 전경·배경 비교가 아니다.
- 인과 한계: runningboard가 대조 세션까지 모든 세션에서 App Nap `active:N`을 기록했다. D-087 활동 수명은 검증됐지만 성능 효과는 INCONCLUSIVE이고(App Nap 재현 측정은 유예, checkpoint 선행 조건 아님), Task 259의 느려짐과 App Nap의 연관도 관찰로 남는다. 전경 세션도 대부분 다른 앱이 맨 앞에 있었고, `-j` 세션의 창은 숨겨진 상태로 남지 않았다.

*D-088.* 읽기 전용 후보 TSV(`Results/ExportSafety-T260-ER/inventory/retirement-candidates-T260.tsv`): 165개 3.59 GiB(앱 빌드 캐시 1.90, Engine 시험 빌드 산출물 1.65, 세션 컴파일러 캐시 0.04 GiB, 그중 manifest 의존 33개). 디렉터리 digest v1은 `inv260.py`에 정의했다. 조사는 정리 승인이 아니며 정리는 승인되지 않았다.

*소유자 수동 수락.* 요청하지 않았다(보이는 동작 변화 없음). 관문 불변: E4-d NO-GO, 공개 Spectrum Export BLOCKED, P3 D-082.

### 0.90 Task 259 — r3 Export 정지 완화·G1 정정 실행·최적화 앱 재확인 (2026-12-10)

*범위.* Task 258 checkpoint(`4a96979`·`e630ced`, 게시) 뒤 미커밋 작업. 빌드: 계획 2(Engine 시험 E1, 최적화 앱 T259-B1) 사용, 교정 2 남음. G4 v3·0.5초 감시, 중지 없음.

*과거 사건·검증된 기제·전달 범위·한계를 구분한다.*
- 과거 사건(Task 257 H8): **INCONCLUSIVE 유지.** 아래 합성 재현은 그 원인을 증명하지 않는다.
- 검증된 기제(Task 258 합성 재현): 응답하지 않은 합성기 요청이 `copyNextSampleBuffer`를 막아, 같은 직렬 큐 뒤의 취소·시한 처리가 실행되지 못한다.
- r3 구현([D-084](DECISIONS.md)): `SharedFrameRequestLedger`에 `admitIfOpen`·`close`를 더했다(기존 `admit`과 P1 Preview 경로는 그대로). `ProductFrameCompositor.abortOutstandingRequests`가 ledger를 닫고 렌더 전 요청을 기존 실패 경로로 한 번 끝낸다. 렌더 중 요청은 기다리고, 닫힌 뒤 요청은 거절한다. `SubtitleExporter.Pump`는 세션 전용 큐에서 한 번만 abort를 부른다. 감시자는 오류가 생기면, `onCancel`은 취소 때 부른다. Spectrum Export의 원본 읽기에 기존 단계 시한을 적용한다. 오류 뒤 쓰기는 없다.
- Engine 검증(E1, 첫 시도 7/7): 정상 2.44초 60프레임, 지연 응답 완료, 무응답 → 시한 실패 4.22초(abortedByExport 1, 대상 파일 보호, 임시 제거), reader 실패, 막힌 읽기 중 취소(취소 뒤 0.021초에 종료), 렌더 중 시한·취소(렌더가 끝난 뒤 0.04초에 종료), 일반 자막 Export(막힌 채 5초 넘게 진행 → 취소 뒤 0.02초), 독립 Export 동시 실행 격리(B는 단독 실행과 같은 60프레임), 경쟁 24회(요청 701 = 종료 701, 중복 0, 미완료 0), 복구 뒤 성공, 원본 불변. 모든 행에서 합성기 해제 확인.
- 한계: 렌더 중 멈춘 요청은 abort가 기다린다. 디코더·프레임워크 수준 정지는 다루지 않는다. 자막 없는 `AVAssetExportSession` 경로는 대상이 아니다. 자막 Export에는 시한이 없어 취소로만 끝난다(새 시한은 제안만). R5의 A 종료 시각은 기록 시점 측정이라 실제 지연이 아니다(하네스 한계).

*G1 정정 실행.* Task 258에서 타입 검사만 한 `SharedFramePreviewTests` 정정 단정이 처음 실행돼 통과했다(G1 74개, 건너뜀 6, 실패 0). Task 258 G1 HARNESS_FAILURE는 보존한다. 회귀(E1 재사용, 컴파일 0): G2 18/18, G3 30/30, G4(자막 Export·A7·A14·T252 수명 주기) 18/18.

*최적화 DEBUG 앱 T259-B1*(`7f4b845b…`, 모든 Engine·앱 컴파일 `-O`+`DEBUG`, `-Onone` 0, entitlements는 T258-B1과 같음, 컴파일러 최대 881 MiB):
- r3 앱 확인 7/7: Spectrum·자막 Export 각각 정상 300프레임, 무응답 + 취소(취소 뒤 0.04·0.06초 종료, 출력 없음), Spectrum 무응답 + 시한 실패, 복구 뒤 성공. 중복 0, 미완료 0.
- 처리 속도(D-078): 10초 7.91–8.54×, 60초 8.59–8.91×. 60초 1차의 w3(0.90·0.47×)는 측정 앱이 비초점 상태에서 App Nap에 들어갔다는 runningboard 기록과 시각이 맞아 INCONCLUSIVE(환경)로 분류했다. 프로세스 한정 실행 인수 `-NSAppSleepDisabled YES`로 다시 잰 2차는 세 작업 모두 8.77–8.91×다. 제품 Export 코드에는 활동 assertion이 없다(제안 대상).
- D-067: render 평균 1.00–1.77 ms, p95 1.21–2.20 ms, seek p95 9.4·24.4·26.6 ms. D-080 메모리(2차): 차가운 52.9, 따뜻한 기준 241.4, 초기화 188.4, 6주기 뒤 108.4 MiB, 유지 증가 −133.0 MiB(충족). 1차 −114.0 MiB도 보존한다.
- 앱 P3 영향 회귀(parity·preview·endframe·speclife·life·switch): 첫 시도는 콘솔 잠김으로 시작하지 않았다(시도 소모 없음, 기록 보존). 잠금 해제 뒤 같은 T259-B1(`7f4b845b…`)로 실행해 12세션 230개 검사 모두 통과했다. OFF·ON: parity 55/55·55/55, preview 5/5·5/5, endframe 1/1·1/1, speclife 25/25·25/25, life 11/11·11/11, switch 15/15·18/18. ON의 선택 경로는 preview·endframe `sharedFrameP1`, parity·life `legacyIneligible`, speclife 오디오 전용(`hasVideo=false`), switch 두 경로로 T256/T258과 같다. switch 두 세션은 기존 시험과 같이 240초 세션 상한에서 끝났고 결과 파일은 완전하다. 원본 불변, 크래시 0, 남은 프로세스 0. 각 세션의 key·active 상태는 이 suite가 따로 기록하지 않는다. 합계 OFF 112/112, ON 118/118. parity ON은 `legacyIneligible`이라 새 `sharedFrameP1` Spectrum parity 범위가 아니다. 10세션은 앱이 스스로 끝났고 switch 2세션은 하네스 SIGTERM으로 끝났다(정상 자체 종료로 보지 않는다).

*저장공간 대조.* 25.95 GiB는 DerivedData+Results만 잰 값이고, 정본 `otf_managed_kib`는 저장소 안 빌드 폴더(약 3.51 GiB)를 더한다(범위 차이 CONFIRMED). 28.23 GiB를 낸 명령은 남아 있지 않다(UNCONFIRMED).

*수락과 향후 정책(2026-12-10 소유자 승인).* [D-085](DECISIONS.md): 위 검증 범위 안 한정 수락. 모든 Export 정지가 해결됐다는 뜻이 아니다. 아래 셋은 **POLICY_APPROVED**이며 구현·검증되지 않았다(Task 260).
- D-086 일반 자막 Export 단계 시한: 기존 Spectrum 단계 시한 정책을 그대로 적용한다. 진행 없는 단계만 끝내고, 새 시한 길이를 만들지 않으며, 진행 중인 긴 Export를 거절하지 않는다. r3 소유권·취소 계약을 유지한다.
- D-087 Export 범위 App Nap 활동 assertion: 실제 Export 동안만 `ProcessInfo` 활동 assertion을 잡는다. 검증 의무: Export 중 획득, 성공·취소·실패 뒤 해제, 겹치는 작업, 종료 뒤 잔존 없음, 전경·배경 성능 비교, Export 밖 전원 관리 유지. App Nap 영구 해제·시스템 잠자기 설정 변경·지속 설정 없음. Task 259의 App Nap 연관은 관찰이다.
- D-088 저장공간: D-059 정리 후보 읽기 전용 조사(삭제·이동 승인 없음). 정본 측정 `otf_managed_kib`, 현재 32.00 GiB.

*관문 불변.* E4-d NO-GO, 공개 Spectrum Export BLOCKED, P3는 D-082 범위 유지.

### 0.89 Task 258 — Export 정지 진단·P1 경계 정렬·P3 한정 수락·최적화 DEBUG 앱 실측 (2026-12-10)

*범위.* Task 257 checkpoint(`727cacc`, 게시, D-079·D-080) 뒤 미커밋 작업. 빌드: 계획 2(Engine 시험 R1B, 최적화 앱 T258-B1), 교정 2(R2C, G1). 모두 G4 v3·0.5초 감시 아래 실행했고 중지는 없었다. 예산을 모두 썼다.

*Export 정지 — 과거 사건·합성 재현·교정 범위·한계를 구분한다.*
- 과거 사건(Task 257 H8): **INCONCLUSIVE 유지.** 직접 증거가 없다.
- 합성 재현(DEBUG 훅 `withhold`): 합성기 요청 하나에 응답하지 않으면 `copyNextSampleBuffer`가 영상 큐에서 막힌다. 프레임 20개를 읽은 뒤 4초 넘게 막혔고, 그동안 렌더 스레드는 없었다(R0). HEAD에서는 30초·3600초 시한과 취소가 이 상태를 끝내지 못한다. 시한 복구(`wakeAfterFailure`)가 막힌 같은 직렬 큐 뒤에 들어가기 때문이다. 자막이 있는 일반 Export에는 시한 자체가 없다.
- 교정 r1/r2: 다른 스레드에서 `AVAssetReader.cancelReading`을 불렀다. 시험 결과는 다음과 같다.
  - 정상·지연 1.5초는 완료했다.
  - 응답 없음은 4.2초 만에 시한 실패로 끝났고, 대상 보호·임시 제거를 확인했다.
  - reader 실패, 작업 시한 3.0초, 막힌 읽기 중 취소 2.5초가 모두 끝났다.
  - 늦은 렌더는 종료 상태를 되살리지 않았다(R7).
  - 반복 8회는 요청 장부의 받음 = 종료 299/299였다.
  - 회복 뒤 Export의 소리 시작점은 정상 실행과 같았다.
- **그러나 R2C에서 그 동시 호출이 `copyNextSampleBuffer` 안의 AVFoundation 내부에서 시험 프로세스를 무너뜨렸다**(SIGTRAP, 일반 자막 Export 취소, R1B에서는 같은 장면을 통과). 교정이 만든 PRODUCT_FAILURE다. HEAD는 이 두 호출을 겹치지 않는다(막힐 뿐 무너지지 않음). Task258Tests는 두 번 시도 한도를 썼으므로 **교정을 철회했고 `SubtitleExport.swift`는 HEAD와 같다.** Export 정지 교정은 **전달되지 않았다**.
- 대체 설계 r3(제안): 동시 reader 해체 없이, 이 reader의 `customVideoCompositor`에 있는 대기 요청을 기존 장부의 실패 경로로 끝내는 방식이다. 증거 폴더 `PROPOSAL-T258-stall-r3.txt`에 적었다. 그 r3로도 남는 한계가 있다. 실행 중인 렌더는 기다리고, 디코더 수준의 정지나 제품 합성기를 쓰지 않는 Export는 끊지 못한다.

*P1/Export 경계(D-081).* 원인을 교정 전에 확인했다. Task 257 SD709 경우(2.25배 맞춤, 변형 사각형 x240–1679)에서 기본 Core Image 경계 대 Export 합성기 차이는 프레임 0·5·15·22·29 모두 같았다.
- Y 7196바이트, 최대 25, p95·p99 14, 전체 바이트 평균 0.049.
- 위치는 왼쪽·오른쪽 2164, 위·아래 1434(경계 ±2 px 띠)다.
- 내부·바깥·CbCr은 0이다.

P1이 제품 경계 규칙을 쓰도록 바꾼 뒤 차이는 0바이트이고, 제품 규칙 직접 렌더 대조도 0이다. 계획기로 만든 계획에서 SD 640×480 맞춤, 1920×1080 무변형·0.5 축소가 P1 = Export 0바이트다. 세로(100·225·300·600 %)와 3레이어는 현재 P1 부적격이라 P1 비교가 아니다. Export 쪽 경계 동작은 바뀌지 않았다(제품 합성기 코드 변경 없음, DEBUG 훅만 추가). SD601은 P1 부적격이며 P1 비교로 보고하지 않는다.

*P3(D-082).* 최적화 DEBUG 앱 T258-B1의 영향받는 OFF/ON 회귀와 Engine suite(G1–G3)로 조건을 충족해, 한정 기술 수락을 기록했다. transform ON a1 `drag.cornerResize`는 INCONCLUSIVE다(제스처는 시작했고 기록은 없었다, a2 11/11 통과, 이 장면은 P1 부적격). parity 첫 실행 rc=2는 runner의 fixture 규칙 누락에 따른 PREPARATION_FAILURE였다(앱 실행 없음).

*최적화 DEBUG 앱 T258-B1.* xcodebuild 명령행 `SWIFT_OPTIMIZATION_LEVEL=-O`를 작업에만 적용했다. 프로젝트 Debug 설정(`-Onone`)은 편집하지 않았다. 빌드 로그 확인: OnTheFrameEngine·OnTheFrame 모든 컴파일에 `-O`·`DEBUG`·`-enable-testing`. ad hoc 서명, bundle id와 entitlement(sandbox 포함)는 T255-C1과 같다. 실행 파일 `98d3be07…`. DEBUG 전용 진입점 `-OTFT258`(`T258SelfTest.swift`)이 기존 내부 DEBUG Spectrum 경로(`ExportService.exportSpectrumTimeline`)를 부르고, 공개 Spectrum Export gate는 그대로다.

*앱 실측(D-078, FHD 30 fps; 실시간 배수 = 출력 길이 ÷ 전체 Export 벽시계).*
- 10초(3회씩): w1 7.37–8.31×, w2 7.38–7.95×, w3 7.75–7.86×.
- 60초(2회씩): 8.65–8.69×, 7.86–8.12×, 7.91–7.94×.
- 300초(1회씩): 8.75×, 7.99×, 8.20×.
- 디코드 프레임 수는 모두 정확하다(300/1800/9000).
- 모든 작업이 최소·권장·최적화 목표(≥ 3.0×)를 넘었다. 첫 실행(차가운)이 가장 느리다(7.37×).
- 단계(60초 w3 평균 ms): 준비 3.24(footprint 1.66, 래스터 0.73, 분석 0.57, pixelCount 0.25), 합성 0.71, 프레임 복사 0.08, 원본 프레임 0.02. 새 제품 병목은 없어 알고리즘을 바꾸지 않았다.

*D-067 앱.*
- render 평균 1.06–1.83 ms, p95 1.37–2.58 ms(기준 안).
- 정지 탐색 p95 9.2/23.8/23.6 ms(Preview 계획, 빠진 프레임 0).
- Export 비율 NOT_VERIFIED.
- **D-080 메모리:** 정의는 측정 전에 코드에 고정했다.
  - 측정값: 차가운 58.1 MiB, 따뜻한 기준선 253.6 MiB(초기화 195.4 MiB), 최종 유지 124.5 MiB.
  - **유지 증가 −129.1 MiB(≤ 50 MiB 충족)**.
  - 주기별: 취소 6/6(출력 없음), 완료 6/6(300프레임), 작업별 최대 343–365 MiB.
  - 주기 0–2에서 +8 MiB가 오른 뒤 단계적으로 줄었다. 시스템이 버퍼 풀을 회수한 것으로 보이며 원인은 미확인(RECORD)이다.
  - Task 257의 +114.2·+7.4 MiB 기록은 보존한다.

*소유자 확인(대기).* `owner/launch-T258-owner.zsh`가 새 실행 폴더를 만들고, 12초 확인 타임라인을 앱이 직접 만든다(V2 0.45배 변형, 2초 무음 뒤 소리, Spectrum 전체, 자막 4–6초). 그 타임라인을 한 번 Export(자동 확인: 360프레임, 12.0초, AAC 스테레오)한 뒤 편집기에 연다. 실제 화면 수락은 소유자 관찰 전까지 대기다. 픽셀 버퍼 결과는 physical scan-out 검증이 아니다.

*소유자 확인 결과(2026-12-10, 소유자 보고, D-083).* T258-B1에서 7/7 PASS를 보고받았다. 항목은 처음 무음, 2초 뒤 Spectrum 반응, 4–6초 자막 공존, 10초 근처 무음, 왼쪽 위 변형 영상 가장자리, QuickTime 결과 비교, 소리·Spectrum 동기다. 소유자의 시각·청각 관찰이며 스크린샷·픽셀 측정·정량 scan-out 증거가 아니다.

*관문 불변.* D2 POLICY_APPROVED, P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 D-077, P3 D-082(한정 기술 수락), L4 MEASURED_RECORD, 전체 성능 PENDING, CIContext NON_SHARED, Preview correction ACCEPTANCE_PENDING, blackout 원인 UNCONFIRMED, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED, 형식 12.

### 0.88 Task 257 — Spectrum Export 최적화 빌드 처리 속도·계측 부담·P3 SD709 차이 진단 (2026-12-09–10)

*범위.* Task 256 checkpoint(`7199dfe`·`d242018`, 게시) 뒤 미커밋 작업. 제품 소스 변경 없음(`8df556b..HEAD` 제품 경로 diff 0줄). 측정은 작업 전용 SwiftPM 하네스(app/Engine 경로 의존, `-c debug -Xswiftc -O`)로 했다. 실행 시 DEBUG=true·debug assert 꺼짐을 확인했다. 배포용 Release 앱이 아니다. 빌드는 계획 2·교정 2(모두 하네스 전용, G4 v3 중지 없음)로 예산을 모두 썼고 앱 빌드는 0이다.

*처리 속도(D-078, 실시간 배수 = 출력 길이 ÷ 전체 Export 벽시계).* FHD 30 fps, w1 영상+Spectrum, w2 3레이어+Spectrum, w3 3레이어+Spectrum+자막. 10초 7.14–8.55×, 60초 8.56–8.92×, 300초 8.15–8.81×, Task 256 S6 4초 fixture 5.52–7.32×. 모든 작업이 최소·권장·목표(≥ 3.0×)를 넘었다. 출력 디코드 프레임 수는 모두 정확하다. DEBUG `-Onone`(Task 256)은 약 0.15×였다.

*원인.* Task 256의 footprint 170.5 ms·pixelCount 31.9 ms/프레임은 최적화되지 않은 스칼라 Swift 반복의 비용이다. `-O`에서는 각각 1.4–1.9 ms·0.20–0.27 ms다. 두 단계는 진단이 아닌 제품 작업이다(4:2:0 premultiplied 발자국, 메모리 예산 승인). 계측(`SpectrumExportProfiler`)은 프레임당 약 0.3 µs이고, 진단 켬·끔 차이는 실행 간 변동 안이다. 목표를 이미 충족하므로 제품 코드 최적화는 하지 않았다.

*D-067(Spectrum, -O).*
- render 평균 1.03–1.79 ms, p95 1.36–2.39 ms(기준 안). 최대 이상값 75.7 ms(w3 300초)는 RECORD.
- 정지 탐색 p95 9.4/24.6/25.5 ms(기준 안).
- Export 비율 NOT_VERIFIED(같은 작업의 native 경로 없음).
- 메모리: 차가운 기준선 6주기 증가 114.2 MiB(첫 사용 준비 45.5 → 152.6 MiB), 주기 1–5는 +7.4 MiB. 따뜻한 기준선 측정은 아래 정지로 완료되지 않았다. 기준선 정의는 소유자 결정이다.

*Export 정지 관찰(INCONCLUSIVE).* 따뜻한 기준선 6주기 측정의 주기 4에서 writer pump(`SubtitleExport.swift` `videoStep`의 `copyNextSampleBuffer`)가 무기한 대기했다. 합성기 렌더 스레드는 없었다. 세션 600초 SIGINT로 끝나지 않아 소유 프로세스를 SIGTERM으로 종료했다(sample·lsof 증거 보존). 재현 시도 270주기(훅 없음 120, 요청 장부 훅 150, 취소 50–1100 ms)에서는 정지 0이다.

소스 검토 가설(미입증): 프레임·작업 시한이 깨우는 `videoStep`은 막힌 같은 직렬 큐에 들어간다. `reader.cancelReading()`은 continuation이 끝난 뒤에만 호출된다. 따라서 표본을 돌려주지 않는 reader는 30초·3600초 시한으로 묶이지 않는다. E4-d 재검토 근거로 남긴다.

*P3 SD709 차이.* P1 공유 합성기와 Export 제품 합성기를 같은 계획의 프레임 0·15·29에서 비교했다. 프레임마다 7196바이트가 다르다(최대 25, 바이트당 평균 0.032). 첫 차이는 확대 영상 경계(행 0, x239–244)에 있다. 같은 제품 합성기의 정지 Player 출력은 reader와 0바이트 차이다(프레임 0의 ±1 59바이트는 RECORD).

P3 ON의 dY 25는 실제 합성기 차이다. 위치는 경계에서 관찰됐다. P1이 Task 251 확대 가장자리 교정을 갖지 않는다는 설명은 일치하지만 입증되지 않았다(전체 공간 분포 미기록). SD601은 P1 부적격(P1 경로 미사용)이다. 따라서 공식 P3 수락은 계속 선언하지 않는다.

*소유자 화면 확인.* 최종 후보는 T255-C1 Debug 앱이다(제품 소스가 HEAD와 같고, Task 257에서 제품 변경 없음, 서명·해시 확인). 공개 UI에 Spectrum Export가 없으므로 Spectrum Export 비교는 하네스 `project` 명령으로 소유자가 저장한 프로젝트를 내보낸다. 이 후보의 Spectrum Export 경로는 최적화 빌드가 아니다(DEBUG `-Onone` 앱). 최적화 앱 후보 빌드는 소유자 결정이다. 실제 화면 수락은 대기다.

*관문 불변.* D2 POLICY_APPROVED, P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 D-077, P3 공식 수락 미선언, L4 MEASURED_RECORD, 전체 성능 PENDING, CIContext NON_SHARED, E4-d NO-GO, public Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED, 형식 12.

### 0.87 Task 256 — 저장공간 정리 실행·P2 판정 행렬·EditFix 재실행·P3 선행 조건 판단 (2026-12-09)

소유자 승인(2026-12-09).
- **Task 255 checkpoint:** `6b17be8`(DEBUG·시험)·`8df556b`(문서)로 게시했다. 결정 D-073–D-076을 기록했다.
- **C1 gate 실패 대조:** 스냅숏 364항목 중 363항목이 일치한다. 다른 하나인 `Task255Tests.swift`는 SwiftPM Engine 시험 대상 파일이며, Xcode 프로젝트와 C1 build.log에 참조가 0이다. 원래 gate 실패 기록은 그대로 둔다.
- 이 절은 **미커밋**이며 소유자 검토 전이다. 관문은 모두 바뀌지 않았다.

**저장공간 정리(D-075, 실행됨).**
- 삭제 직전 다시 검증했다. TSV SHA-256 일치, 91개, 빌드 폴더 31개, 중복·겹침·링크·경계 이탈 0, manifest 1,871개 참조 0, 보호 항목·열린 파일·활성 빌드·앱 0.
- 정확한 91개 경로만 지웠다. 삭제 91, 건너뜀 0, 실패 0.
- 관리 저장공간은 34,189,712 KiB에서 23,725,272 KiB로 줄었다(32.61 → 22.62 GiB, 회수 9.97 GiB). 장부 합계는 10,464,496 KiB다.
- 보존 확인: T252·T253·T254·T255 증거 manifest 201/201·203/203·295/295·373/373, 보호 fixture 16/16. 검증된 앱 번들 4개(T251-C3, T252-F, T254-C1, T255-C1)는 codesign을 통과했다. 예상하지 못한 누락·변경은 0이다.
- 장부는 결과 폴더의 `Maint-T256-01/retirement-ledger-T256.tsv`다(D-059 열 형식, 항목마다 목록 해시).

**EditFix 재실행(유효한 세션).** 실행 전 콘솔 잠김 false를 확인했다. T255-C1에서 **30/30**, `key true active true`. task 255의 INCONCLUSIVE 두 건은 보존한다.

**P2 판정 행렬(원래 계약: §15 P2 "편집·Undo·프로젝트 교체·item 분리 뒤 늦은 완료가 화면·상태에 반영되지 않음, L-3·L-4 측정").**

| 의무 | 판정 | 근거 |
|---|---|---|
| A7 합성기 내부 취소 분기 | AUTOMATICALLY_VERIFIED(범위 안) | task 252 |
| A7 단일·연속 대체 | AUTOMATICALLY_VERIFIED(범위 안) | task 252 19/20(단일), task 253·254·255 19/19(연속) |
| D-071 편집기 폐기 | AUTOMATICALLY_VERIFIED(범위 안) | task 254 94/94, task 255 회귀 |
| 프로젝트 전환 자원 해제 | AUTOMATICALLY_VERIFIED(범위 안) | task 255 33/33(K4 FAIL은 하네스 원인으로 보존) |
| A14 writer 반복 프레임 | AUTOMATICALLY_VERIFIED(fixture 범위) | task 255. 나머지 A14는 승인된 종료 |
| L-3 취소 정지 | VERIFIED_WITHIN_SCOPE | task 171 |
| L-4(CIContext 비용) | MEASURED_RECORD(수락 아님) | 관문 상태 그대로 |
| A9·A10 분리 뒤 해제 | 소유자 승인 이월(수명 주기·메모리 감사) | §0.x A표 |
| A-010 | 미해결 과거 관찰 + 이전 경로 한계. 제품 Preview는 제품 composition을 쓰고, 구조 composition은 DEBUG·이전 도구만 읽는다. 재현 16회 0 | 활성 제품 결함은 확인되지 않았다. 닫지 않는다 |
| F1 | 미해결 과거 관찰. 제품 6회·구조 3회에서 프레임 1 요청 누락 0, scan-out은 보지 않았다 | 활성 제품 결함은 확인되지 않았다. 닫지 않는다 |
| EditFix(P3 묶음 전제) | AUTOMATICALLY_VERIFIED | 위 30/30 |

**P2 한정 기술 수락(D-077, 같은 날 소유자 승인으로 아래 판단을 대체).** 위 표의 검증 항목을 범위 안에서 수락한다. A-010·F1은 열림으로 남지만 P3 진입을 따로 막지 않는다(고쳐졌다는 뜻 아님). L-4 MEASURED_RECORD, A9·A10·A14 이월 유지.

**P3 선행 조건 판단: BLOCKED_BY_OWNER_DECISION.**(당시 판단, D-077 이전 기록으로 보존)
- §15에서 P3의 선행 조건은 "P2"이고, P2 관문은 소유자가 명시적으로 수락하기 전까지 INCOMPLETE다.
- P2 기준의 증거는 위 표처럼 대부분 범위 안에서 확인됐다. 그러나 A-010·F1을 열린 채로 둘지에 대한 소유자 처분과 P2 수락 결정이 없다. 새 면제를 만들지 않았다.
- 그래서 **P3 OFF/ON 회귀는 NOT_RUN**이다. 그 결과가 전제인 **DEBUG Spectrum Export 후보 통합, Spectrum parity·오디오 계보, Spectrum 부하의 D-067 측정도 NOT_RUN**이다. 빌드는 하지 않았다(예산 미사용).
- 준비만 했다: `P3Spectrum-T256-ER/P3-execution-kit-T256.txt`.
  - OFF는 기본 DEBUG 실행(P1 플래그 꺼짐, 기존 `plan.videoComposition`), ON은 `-OTFProductionPreviewP1`이다.
  - 기존 자체 검사 진입점과 범위 대응표, 세션 조건(잠기지 않은 콘솔, key·active true)을 적었다.

**Spectrum Export 경로 점검(읽기 전용).**
- DEBUG 전용 `ExportService.exportSpectrumTimeline`은 `CompositionPlanner.plan`(task 251 이후 기본 영상은 제품 합성기)으로 계획을 만들어 `exportPrepared`로 넘긴다.
- Spectrum은 `SpectrumTimelineFrames`(`ExportFrameOverlay`)가 writer 경로에서 프레임마다 합성한다. 자막 overlay와 같은 방식이다.
- 일반 Export는 Spectrum 계획을 계속 거부하고, 앱 사전 차단 `spectrumExportBlockReason`이 유지된다.
- 다음 통합은 이 기존 경로를 쓰며, 새 렌더링 구조가 필요하지 않다(추정, 실행 전 확인 필요).

**Task 256 계속(D-077, 같은 날 소유자 승인) — P3 OFF/ON 회귀와 DEBUG Spectrum Export 후보 검증.** 미커밋, 소유자 검토 전. 관문은 D-077 범위 밖에서 바뀌지 않는다.

*P3 OFF/ON 회귀(후보 T255-C1, 실행 파일 `ff45d480…`, 앱 입력 = HEAD `8df556b` 소스).*
- OFF는 기본 DEBUG 실행, ON은 같은 인수에 `-OTFProductionPreviewP1`을 더한 것이다. 두 쪽 모두 `-OTFPreviewDiagnostics`(기록만)를 붙여 os_log `p1`의 `installed … path=`로 **실제로 설치된 경로**를 확인했다. OFF는 모든 설치가 `legacyFlagDisabled`, ON은 영상이 있는 자격 항목에서 `sharedFrameP1`, 비FHD·비자격 항목에서 `legacyIneligible`, 영상 없는 항목에서 `legacyFlagDisabled`다.
- 23개 suite × OFF/ON, 세션마다 원본 fixture 해시 전후 비교, 충돌 보고 0, 남은 앱 프로세스 0.

| suite | OFF | ON | 비고 |
|---|---|---|---|
| project(열기·재열기) | 36/36 | 36/36 | |
| openimport(가져오기·이전 형식 열기) | 19/19 | 19/19 | 3분 1080p 입력은 생성 실험 영상(E3-1)의 앞 180초를 잘라 새로 만듦 |
| lane / multilane | 18/18 · 25/25 | 18/18 · 25/25 | |
| editfix(트림·분할·이동·삭제, 키보드) | 30/30 | 30/30 | 잠기지 않은 콘솔 |
| tool / copypaste | 32/32 · 13/13 | 32/32 · 13/13 | tool 1차는 경로 증거가 없어 증거용으로 다시 실행(둘 다 32/32) |
| preview / seamless / endframe | 5/5 · 1/1 · 1/1 | 5/5 · 1/1 · 1/1 | |
| transform / clipaudio / subtitle window | 11/11 · 16/16 · 56/56 | 11/11 · 16/16 · 56/56 | |
| Spectrum overlay / lifecycle | 65/65 · 25/25 | 65/65 · 25/25 | |
| Spectrum playback | 1차 196/204, 2차 203/203 | 1차 196/204, 2차 203/203 | 1차는 PREPARATION_FAILURE(suite 스크립트가 만드는 6초 WAV 대신 2초 생성 fixture를 넣음). 1차 기록 보존 |
| Spectrum parity(Preview 층 대 디코딩한 Export) | 55/55 | 55/55 | 2026-11-24의 두 실패 검사도 이번에는 통과 |
| export contract / color fidelity | 69/69 · 203/203 | 62/69 · 202/203 | ON 실패는 suite 자체의 OFF 전제(`setup.p1Off`)와 항목 합성기 클래스 일치 검사뿐이다. ON 항목은 설계상 `SharedFramePreviewCompositor`, Export는 `ProductFrameCompositor`다. **ON_NOT_APPLICABLE**로 분류하며 PASS로 바꾸지 않는다. 나머지 검사는 ON에서도 통과 |
| lifecycle / close / switch | 11/11 · 15/15 · 15/15 | 11/11 · 15/15 · 18/18 | switch 세션 시한 초과는 task 255에서 알려진 하네스 결함(앱이 끝나지 않음). 검사는 끝까지 기록됨 |

- **판단:** 필수 P3 회귀에서 제품 결함은 나오지 않았다. 위 분류 안에서 통과로 보고 Spectrum 단계로 넘어갔다. P3 관문의 정식 수락은 별도다.

*DEBUG Spectrum Export 후보 — 실제 경로.* 제품 코드는 바꾸지 않았다. 기존 경로를 실행으로 확인했다.
- `exportSpectrumTimeline` → `CompositionPlanner.plan`(`colorRoute` = `productNormalizer`) → `exportPrepared` → Spectrum이 있으면 항상 writer(`SubtitleExporter.encode`, 리더 = 계획의 `renderingVideoComposition` = `ProductFrameCompositor`) → `SpectrumTimelineFrames` overlay와 자막 발자국을 4:2:0에 합성.
- 시험 훅 `renderNanos`로 Export 중 제품 합성기가 모든 프레임(120/120 이상)을 실제로 그렸음을 확인했다.
- 합성기 출력 첨부(같은 rendering composition의 리더로 읽음): `CGColorSpace(kCGColorSpaceCoreMedia709)`, 709/709/709. Export 컨테이너 태그 1/1/1, video range.
- 공개 Export는 계속 Spectrum을 거부한다(`testPublicExportStillRejectsSpectrum` 통과).

*Engine 시험(`Task256Tests.swift`, 새 파일).* 아래 독립 사실을 단언하고, 시간·메모리·첨부·바탕 영역 차이는 RECORD로 남긴다.

| 시험 | 결과 | 내용 |
|---|---|---|
| S1 경로·색 계약 | 1차 FAIL(하네스), 2차 PASS | 자막 없음·있음 두 writer Export. 1차는 구간 밖 프레임 0·9의 화면 전체 노랑 판정 화소 1개가 바탕 영상(otf-TA) 자체에서 나와 실패했다. 판정을 공급기 그림 자리(±8 px, E4a 기하 허용치)로 고쳤다. 전체 수는 RECORD |
| S2 오디오 계보 | 1차 FAIL(하네스), 2차 PASS | 440 Hz와 1500 Hz 두 원본. 밴드 최대 위치 42 대 60, Spectrum = 해당 원본의 직접 분석, 디코딩한 가장 높은 막대 열 1204·1636 = 공급기 그림. 1차는 B를 분석 범위(20–2000 Hz) 밖인 3000 Hz로 만들어 B가 유효한 0이었다 |
| S3 트림·원본 오프셋·분할·이동 | PASS | 소리 시작을 편집 산술로 예측(트림 뒤 20–50, 이동 뒤 27–57, 분석 창 여유 3프레임). 분할 전후 모든 프레임 밴드가 같다. 세 Export의 모든 프레임 기하 = 공급기 그림 |
| S4 Digital·Analog, Mirror·Both | 1차 FAIL(하네스), 2차 PASS | Digital+Both는 계약상 거부됨을 확인(task 246). Digital Mirror, Analog Mirror, Analog Both의 기하 = 공급기 그림 |
| S5 영상 레이어 2개 + Spectrum + 자막 | PASS | 709 태그, 프레임 수, 스펙트럼 노랑, 자막이 스펙트럼 위. Spectrum 없는 같은 타임라인 Export와의 바탕 차이는 RECORD |
| S6 D-067과 취소·회복 | PASS | 아래 표 |
| 기존 Spectrum oracle | 42/42 PASS | SpectrumMP4Export 7, SpectrumMP4Safety 6, TimelineSource 6, TimelineFrames 6, TimelineSafety 9, Alternating 5, ExportEligibility 3 |

*D-067 — Spectrum 부하(1080p, 120프레임, 3회, Engine DEBUG 시험 빌드).*

| 작업 | 합성기 render 평균 / p95 / 최대 (ms) | Spectrum Export(s) | Spectrum 없는 Export(s) | 정지 seek p95(ms) | 정지 overlay 준비 p95(ms) |
|---|---|---|---|---|---|
| 영상 1 + Spectrum | 1.18 / 1.57 / 5.28 | 26.0 | 0.51 | 10.3 | 29.4 |
| 레이어 3 + Spectrum | 1.68 / 2.20 / 8.79 | 26.2 | 0.54 | 24.7 | 30.1 |
| 레이어 3 + Spectrum + 자막 | 1.60 / 2.29 / 4.53 | 26.1 | 0.51 | 24.7 | 30.2 |

- render 평균 ≤ 4·p95 ≤ 8, seek p95 ≤ 50(기본 영상만)을 이 작업에서 만족한다. 취소·Export 여섯 번 반복: 여섯 번 모두 실제 취소, 이어진 Export 성공, 남은 메모리 증가 −8.7 MiB(≤ 50).
- **Export 비율 ≤ 1.10은 NOT_VERIFIED:** 같은 Spectrum 작업을 native 합성기로 내보내는 경로가 없다. Spectrum 없는 Export 대비 약 50배는 다른 작업의 비교라 RECORD일 뿐이다.
- 단계 분해(영상 1 + Spectrum, 프레임 평균): 분석 2.7 ms, 그리기 3.0 ms, 화소 세기 32 ms, **발자국 만들기 171 ms**, 섞기 6.8 ms, 원본 프레임 0.06 ms. 시간의 대부분은 Spectrum overlay 발자국이다. 최적화하지 않은 DEBUG 시험 빌드의 값이며 Release 성능은 재지 않았다. 4초 분량에 26초라 긴 프로젝트의 공개 Export에는 이 단계가 성능 차단 요인이다(E4-d 재검토 자료).
- 실제 화면 scan-out·늦은 프레임은 보지 않았다.

*P3 ON 검사별 적용성 검토(task 256 마무리, 저장된 증거만 다시 분석, 새 실행 없음).*

| suite·검사 | 원래 요구 | 기대 설정 | 실제 경로 | 적용하지 않는 이유 | 대체 증거 | 남은 공백 |
|---|---|---|---|---|---|---|
| contract `setup.p1Off` | suite 전제: P1 꺼짐 | OFF | ON | suite가 OFF 전용으로 정의됨 | 같은 suite의 OFF 69/69 | 없음(전제 검사) |
| contract `C1-gaps-end`·`C2-split-kept`·`C2-split-undo`·`C2-split-redo`·`C4-volume-fade`·`C5-subtitles` `.renderingComposition`(6개) | Preview 항목 합성기 클래스 = 설치 계획 = Export 계획, 경로·instruction 수 일치 | OFF | `sharedFrameP1`(항목 `SharedFramePreviewCompositor`) | D-051 설계상 ON 항목은 다른 합성기 클래스다. 상세 기록에서 경로(`productNormalizer`/`productNormalizer`)와 instruction 수(4/4/4, 2/2/2)는 일치한다 | 같은 사례의 ON `installedIsCurrentPlan`·`durationAndGeometry`·`subtitles`·`framesResolveIdentically`(구조 해석상 원본·시간·볼륨 일치) 통과. `C3-layers-transform`은 비자격(`legacyIneligible`)이라 ON에서도 이 검사를 통과 | 이 검사는 구조만 본다. 화소는 아래 color 대체 증거에 의존 |
| color `setup.p1Off` | suite 전제: P1 꺼짐 | OFF | ON | 위와 같음 | OFF 203/203. ON에서 `sharedFrameP1`로 설치된 것은 SD709·T251-HD709 두 fixture(세대 2·3), 나머지는 `legacyIneligible`(제품 합성기) | 아래 |

- **ON 경로 화소 대체 증거.** 두 P1 fixture의 Preview 탭(2-preview) 패치 27개 × 3채널은 OFF Preview, 원본 디코드와 모두 같다(최대 차이 0). T251-HD709는 Preview 대 인코딩 전 모든 표본 차이 0이다. Engine `testP1FramesEqualTheCanonicalNormalizerAndTheDEBUGBaseline`은 P1 프레임이 정규화기 직접 렌더와 바이트 단위로 같음을 이미 단언한다.
- **남은 공백(제품 판단 대상).** SD709(640×480 → 1920×1080 확대)의 ON Preview 대 인코딩 전 비교에서 표본 129,600개 중 **1개가 dY 25** 다르다. 세 프레임(0·15·29)에서 같다. OFF는 0이다. Q4(평균 ≤ 0.01, 최대 ≤ 1)는 "같은 합성기·같은 버퍼"를 전제로 정의됐으므로 ON에 그대로 적용되지는 않는다. 그래도 ON Preview와 Export가 한 화소에서 다르다는 사실은 남는다. 위치는 저장된 증거로 알 수 없다. 확대 경계일 가능성은 **가설**이다(task 251의 확대 경계 교정 3건은 `ProductFrameCompositor` 쪽).
- **처분:** 검사 8개는 각각 위 이유로 ON에 적용하지 않는다(PASS로 바꾸지 않음). 남은 공백이 있으므로 **P3의 정식 한정 수락은 선언하지 않는다**. 이 차이는 task 257의 Engine 진단으로 넘긴다. P3 회귀 자체의 제품 실패는 0이다.

*빌드 이력.* Engine 세션 E1(계획 1)은 컴파일 실패(같은 Objective-C selector의 `argmax` 오버로드, HARNESS). C1(교정 1, E1 재사용)에서 S3·S5 통과, S1·S2·S4 하네스 실패. E2(계획 2, 시험 파일만 증분 컴파일)에서 S1·S2·S4 2차 통과. E3·E4·E5는 같은 빌드를 재사용했고 컴파일 단계 0. 모든 세션에서 G4 v3 중지 없음. 앱 빌드 0. 남은 예산: 교정 빌드 1.

*한계.* Preview overlay 대 Export는 앱 parity suite의 Preview 층 그림 대 디코딩한 Export 비교이며, AVPlayerLayer의 실제 화면 표시는 보지 않았다. Q1–Q6 색 기준은 Spectrum 영역에 새로 적용하지 않았다(새 허용치를 만들지 않음). 공개 Spectrum Export는 BLOCKED, E4-d는 NO-GO 그대로다.

### 0.86 Task 255 — 프로젝트 전환 Preview 유지 원인·A14 writer 현재 소스 실행·Q7 정지 이미지·G4 직접 실행·P3/Spectrum 의존 분류 (2026-12-09)

소유자 승인(2026-12-09). Task 254 checkpoint는 `5c737ab`(소스·시험)·`73585d3`(문서)로 게시했다. 이 절의 결과는 소유자가 검증 범위 안에서 수락했다(프로젝트 전환 유지 = 하네스 강한 참조, 전환 시험 33/33, A14 writer fixture 범위, K4·A14 과거 실패와 EditFix INCONCLUSIVE 보존). 마무리 때 D-073(Q7 기준), D-074(정지 이미지 색 정책: P3 범위 밖 색은 상대 색도 채널 잘림 후보, ICC와 일치하는 SDR `cICP`만 수용), D-075(동결 목록 정리 실행), D-076(`open` runner 유지, sandbox 변경 유예)이 승인됐다. Q7 구현·실행은 Spectrum 후보 통합 뒤로 미룬다. 관문 불변(D2 POLICY_APPROVED, P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, L4 MEASURED_RECORD, 성능 PENDING, CIContext NON_SHARED, Preview correction ACCEPTANCE_PENDING, blackout 원인 UNCONFIRMED, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED, 형식 12).

**프로젝트 전환 뒤 이전 항목 유지(task 254 RECORD) — 원인: 시험 하네스가 붙잡은 참조.** task 254 `T254SelfTest.runKeep`은 K1에서 `item1 = s.player.currentItem`을 강한 지역 변수로 들고 시험 끝까지 유지한다(Debug `-Onone`에서 수명이 끝까지 간다). 항목은 제품 합성기·videoComposition·composition을 붙잡으므로 K4 관측과 일치한다. 새 DEBUG 시험 `T255SelfTest.runSwitch`는 weak 참조만 들고 같은 제품 경로(`requestNewProject` → `requestDiscard(.newProject)` → `resetProject` → `replaceProject`)와 다시 열기를 쓴다.

| 세션(T255-C1, open, 격리 저장소) | 결과 | 확인한 것 |
|---|---|---|
| switch-1 | 15/15 | S1 확정 전환에서 항목·합성기·videoComposition·composition 해제(44 ms), D-071 정리 호출 0. S2 취소한 전환은 같은 항목 유지(세대 불변). S3 재생 + seek 140 뒤 B 열기: 해제, 재생 멈춤, 정확한 프레임 226#14·#15. S5 A/B 4회 반복: 매번 이전 항목 해제, 정확한 프레임. S6 다시 열기 후 재생. S7 Export 중 전환은 기존 정책대로 거부되고 Export 완료. 프로젝트 파일 불변 |
| switch-p1(`-OTFProductionPreviewP1`) | 18/18 | 위에 더해 S4: 붙잡힌 오래된 P1 선택(g24)이 전환 뒤 도착해 버려짐(dropped 24·25), 재설치 0, 붙잡혔던 결과까지 해제 |
| keep-1(T254 시험, C1) | 16/17 | K4.previousItemReleased FAIL 그대로(하네스 강한 참조, 위 원인). 판정은 고치지 않았다 |

- **결론:** 제품 소유 결함은 확인되지 않았다(AUTOMATICALLY_VERIFIED, 위 범위). D-071은 바꾸지 않았고, 전환마다 정리 호출을 넣지 않았다(S1 정리 호출 0). 제품 소스 변경 없음.
- **세션 종료 결함(HARNESS):** 두 switch 세션은 결과를 약 18 s에 기록한 뒤 `Report.finish`의 종료 요청으로 앱이 끝나지 않아 runner 상한(600 s, 240 s)에서 SIGTERM으로 끝났다(남은 프로세스 0, 충돌 0). 가설: S7 뒤 종료 확인 경로로 들어감(미확인). 판정 데이터에는 영향이 없다.

**회귀(T255-C1, open).** A7 연속 대체 19/19, task 253 수명 주기 11/11, task 254 close-playing 15/15, close-selection 18/18. EditFix는 두 시도 모두 26/30(B 끌기 4개)이며 모두 `key false active false`였다. 그때 콘솔 화면이 잠겨 있었다(`IOConsoleLocked`·`CGSSessionScreenIsLocked` true; HIDIdleTime 약 1015 s는 보조 정보). **INCONCLUSIVE(환경)**, 시도 예산 소진, 잠기지 않은 세션에서 다시 실행해야 한다. task 254 C1의 EditFix 30/30 기록은 그대로다.

**A14 writer 반복 프레임 — 현재 소스 실행(T255-E1, Engine 세션 1회).** `SubtitleExportTests.testMixedFpsGapsAndEndThroughR` **통과**(37.1 s, 기존 단언 그대로). 동반 시험 `Task255Tests.testT255A14_WriterGridCompanion` 통과: 같은 타임라인(23.976·29.97 fps, 빈틈, 끝 소리)을 session과 subtitle writer로 내보내 판정했다.
- 두 출력: 395 프레임 = 타임라인 395, 1920×1080 avc1, 영상 13.167 s, AAC 48 kHz 2ch 12.167 s, 시작 0, 판정 불일치 0, 빈틈 프레임 95, 소리 시작점 10/10 일치, 자막 경계 15/15 통과.
- 컨테이너 표(stts·ctts·elst)로 독립 계산한 표시 시각은 0…394 정확(중복·누락 0). 샘플 수준 출력은 edit list(media time 40/600 s)를 적용하지 않아 2프레임 밀린 값을 돌려준다. 그래서 동반 기록의 `ptsSortedIsGrid0toN=false`는 측정 방법의 산물이다(HARNESS 기록, 제품 결함 아님).
- reader 표본 345개 / 출력 395 프레임. reader에 없는 50개 프레임은 모두 반복 프레임(13)·빈틈 검정 구간·끝 반복이며, "앞 프레임과 기대값이 다른데 reader에 없는 프레임"은 0이다. reader 표본 수와 출력 프레임 수가 같다고 요구하지 않았다.
- **판정:** writer 격자 반복 프레임 의무는 현재 소스로 AUTOMATICALLY_VERIFIED(이 fixture 범위). 이전 HARNESS_FAILURE 두 건은 보존한다. A14 전체 처분(승인된 종료)은 바꾸지 않는다.

**Q7 정지 이미지 — 실행 중단과 제품 발견.** `testT255Q7_StillImageStages`가 fixture 생성 뒤 제품 `StillImageProbe`에서 `unsupportedProfile`로 멈췄다. macOS ImageIO가 쓴 Display P3 PNG에 `iCCP`(Display P3 ICC)와 함께 `cICP`(12/13/0/1 = P3 원색, sRGB 전달, full range)가 들어가는데, 제품 탐지기는 `cICP`가 있는 PNG를 모두 거부한다(`StillImageProbe.swift`의 `cICP`/`mDCv`/`cLLi` 거부). **RECORD(제품 동작, 이미지 가져오기는 DEBUG gate 뒤):** 이 Mac이 만드는 Display P3 PNG를 제품이 받지 않는다. 화면 캡처 등 다른 출처의 P3 PNG도 같을 수 있지만 확인하지 않았다(가설). 정책 변경은 하지 않았다.
- Engine 세션과 교정 빌드 예산을 모두 써서 Preview·pre-encode·decoded Export 단계 측정은 **NOT_RUN**이다(Q7은 RECORD 유지).
- **독립 오프라인 결과(`q7-offline-T255-v2.json`, 제품 경로 없음):**
  - fixture: 저장값 = 의도값(최대 차이 0). P3 PNG·JPEG의 ICC에서 원색 0.680/0.320·0.265/0.690·0.150/0.060을 복원했다. sRGB JPEG에는 ICC가 없다(가정 sRGB 경로).
  - P3 → Rec.709(D65)로 바꾸면 24개 패치 중 10개가 범위 밖이다(c1·c2·c4·c5·원색 6개).
  - Lab에서 비교하면, 채널별 잘림이 단순한 밝기 보존 압축보다 채도 손실과 색상 이동이 작거나 같다. 예: pR 잘림 ΔC −29.0·Δh −5.2° 대 압축 ΔC −43.1·Δh −13.3°, pG −38.0·−0.9° 대 −58.1·+6.3°, c2 −8.9·−5.8° 대 −25.3·+2.2°. ΔL은 잘림에서 ±2.0 이내다.
  - 제품이 실제로 잘라 내는지(ColorSync 8-bit sRGB 작업 이미지)는 측정하지 못했다.

**Q7 기준 후보(task 255 제안 → D-073으로 승인).**
- Q7-1 범위 안 패치(중립·범위 안 색): 원본 코드에서 ICC 정의와 D-066으로 독립 계산한 기대값 대비 pre-encode ≤ 2, decoded ≤ 3 코드값(Q1–Q3과 같은 형식). JPEG는 독립 디코드 값을 기준으로 해 손실을 분리한다.
- Q7-2 범위 밖 패치: 선택한 정책의 기대값 대비 ≤ 2 코드값. 별도로 Lab ΔL ≤ 3, |Δh| ≤ 6°를 RECORD한다.
- Q7-3 알파: 패치 내부는 정의한 혼합 모델(sRGB 부호화 영역의 premultiplied 혼합) 대비 ≤ 3. 1화소 경계와 램프는 RECORD.
- Q7-4 기하: 모서리 표지 중심 오차 ≤ 1 px, 맞춤 경계 bbox ±1 px.
- Q7-5 Preview 입력 대 pre-encode: Q4와 같다(평균 ≤ 0.01, 최대 ≤ 1).
- 측정 불확실성: 8-bit 양자화 ±0.5와 4:2:0 크로마 평균이 있으므로 패치 내부 중앙 1/2만 쓴다.

**범위 밖 색 정책 선택지(task 255 제안 → D-074: (A) 상대 색도 채널 잘림을 후보로 평가).**
- (A) 현행 추정 — 상대 색도 잘림(ColorSync 8-bit sRGB 작업 이미지). 색상 이동이 작고 구현 변경이 없다. 실제 동작 확인이 필요하다.
- (B) 지각 의도 매핑. 범위 안 색도 바뀌므로 Q7-1과 충돌할 수 있다.
- (C) 넓은 작업 공간(확장 선형) 후 출력에서 잘림. Rec.709 출력 결과는 (A)와 거의 같고 메모리·성능 비용이 있다.
- 공통 선결: `cICP`가 들어 있는 P3 PNG를 받을지(ICC와 cICP가 일치할 때만 등) 결정해야 한다.

**G4 앱 세션 — DEBUG 결과 폴더 인수(`-OTFResultFolder`).** `applicationWillFinishLaunching`에서 검증한다(정규화된 절대 경로, 관리 Results 아래, realpath 일치 즉 심볼릭 링크 없음, 현재 사용자 소유의 기존 폴더). 통과하면 같은 열기 경로로 한 번만 디스패치하고, LaunchServices가 문서 폴더를 따로 주면 충돌로 거부한다.

| 시험(직접 실행, g4watch3 아래) | 결과 |
|---|---|
| 관리 Results 밖 | 거부·종료 6.6 s, 쓰기 0 — PASS |
| 심볼릭 링크 경로 | 거부("symbolic link in path") — PASS |
| 없는 폴더 | 거부, 폴더 생성 0 — PASS |
| open + 인수 동시(충돌) | 거부("conflicting document folder") — PASS |
| 직접 실행 switch(2회) | 인수 디스패치 1회 확인(os_log `open URLs count=1`), 그러나 reference를 읽지 못하고 `out/`·결과를 만들지 못한 채 `importAll` 120 s 대기 뒤 종료. G4 소유 1·밖 0, 중지 없음 — **BLOCKED** |

- **원인:** 앱은 App Sandbox(`app-sandbox`, `files.user-selected.read-write`, `bookmarks.app-scope`)로 서명된다. 실행 인수로 받은 경로에는 sandbox 확장이 없고, LaunchServices 문서 열기에는 있다. 그래서 직접 실행 자체 검사는 결과 폴더를 읽고 쓸 수 없다. 활성화·초점은 잠긴 콘솔 때문에 확인하지 못했다.
- 운영 runner는 `open` 방식 그대로 두었다(통합하지 않음).
- 남은 방법은 모두 소유자 결정이다: DEBUG 전용 sandbox 예외 entitlement, 사전 발급 보안 범위 북마크, 앱 컨테이너 안 결과 폴더.
- 이 과정에서 zsh 내장 `log`가 `log show` 호출을 가로채 아무것도 출력하지 않은 일이 있다(이후 `/usr/bin/log`). 사고 기록에 남겼다.

**저장공간 정리 TSV(실행 승인 없음).**
- 동결 대상: `retirement-candidates-T254.tsv` SHA-256 `e7d5fcd4a9cea845e3b7d84b53344f8619f1da49d7157fa3adb17509ed284f70`.
- 후보 91개, 빌드 폴더 31개. 앱 중간 산출물 75개 4.71 GiB, 끝난 Engine 산출물 16개 5.27 GiB. TSV 기록 10,466,532 KiB, 현재 10,464,496 KiB.
- 검증 결과 문제 0건: 중복·겹침·링크·경계 이탈 0, manifest 1,837개 참조 0, 보호 항목 0, 열린 파일 0, 활성 빌드 없음.
- 두 경로가 약 1 MiB 줄었고 경로 목록은 같아 새 판을 만들지 않았다. 새 T254/T255 DerivedData는 동결 목록 밖이다(목록을 넓히지 않음).

**P2/P3/Spectrum 의존 분류(제안).**

| 항목 | 분류 | 근거 |
|---|---|---|
| P2 수락 자체(관문) | BLOCKS_P3 | §15 정의: P3는 P2 수락 뒤 |
| A-010·F1(재현 0, 열림) | BLOCKS_P3(P2 열린 항목) | §0.84; 재현 0만으로 닫지 않음 |
| A14 writer 격자 | 해소(이 절, fixture 범위). 나머지 A14는 LONG_TERM_VERIFICATION | 승인된 종료 유지 |
| 프로젝트 전환 유지 | 하네스 원인. RECORD_ONLY(K4 FAIL 보존) | 위 switch 33/33 |
| EditFix C1 재실행 | BLOCKS_P3(OFF/ON 묶음에 포함) | 잠긴 콘솔로 INCONCLUSIVE |
| R-51 영상 Q1–Q6 | BLOCKS_PUBLIC_RELEASE | 통제 범위만 만족, 전역 미수락 |
| Q7 정지 이미지 | BLOCKS_PUBLIC_RELEASE(이미지 기능 공개 시) | 실행 미완, `cICP` 거부 RECORD |
| 화면 scan-out | LONG_TERM_VERIFICATION | 장비 계측 필요 |
| 전체 P1 성능 수락 | BLOCKS_SPECTRUM_CANDIDATE(Spectrum 부하에서 D-067 재측정) | D-067은 FHD 영상 범위만 |
| 엄격한 hard 상한 | LONG_TERM_VERIFICATION | G4는 표본 감시 |
| G4 앱 세션 통합 | RECORD_ONLY(도구) | sandbox로 차단, open runner 유지 |
| Spectrum composition·오디오 계보(Export 경로 제품 합성기 parity) | BLOCKS_SPECTRUM_CANDIDATE | task 251 뒤 미실행 |
| P3 OFF/ON 회귀 | BLOCKS_SPECTRUM_CANDIDATE | E4-d 재검토 전제 |
| ColorPrimaries#2·USD576 | RECORD_ONLY | D-066/RECORD |

**P3 실행 제안(미실행).**
- 대상은 T255-C1 또는 같은 소스의 후보이고, 잠기지 않은 콘솔에서 실행한다.
- 같은 묶음(EditFix, CopyPaste, Lane, R-52/R-55, Preview/A7 단일·연속, 닫기·전환 T254/T255, ColorFidelity·R-51 Q1–Q6, 자막 writer, Spectrum overlay Preview)을 P1 플래그 꺼짐/켬으로 두 번 돌린다. 앱 세션은 각 600 s 이하이고, Engine 세션은 A14·색 묶음 1회다.
- 통과 조건: 두 상태에서 기존 판정이 같거나 나아질 것. 새 FAIL은 원인을 분류한다.

**다음 Spectrum Export 후보 통합의 최소 묶음(제안).**
1. Spectrum overlay를 포함한 Export 경로의 제품 합성기 parity 시험(DEBUG, 공개 경로 차단 유지).
2. Spectrum 부하에서 D-067 측정.
3. 위 P3 실행.
4. E4-d 재검토 자료.

공개 Spectrum Export는 계속 막아 둔다.

### 0.85 Task 254 — 편집기 닫기 Preview 정리(D-071)·R-51 Q1–Q6 적용·저장공간 정리 제안·G4 앱 세션 검토 (2026-12-09)

소유자 승인(2026-12-09). Task 253 checkpoint는 `30acabe`(시험)·`cddb810`(문서)로 게시했다. 이 절의 결과는 소유자가 검증 범위 안에서 수락했다(유지 시나리오 16/17과 프로젝트 전환 RECORD 보존). 관문 불변.

**원인(편집기 닫기·버리기).** 확정된 폐기 경로 세 곳이 가져오기·내보내기만 취소하고(`abandonBackgroundWork`) Preview 항목은 그대로 두었다. ① 변경이 없는 창 닫기(`windowShouldClose`), ② 확인 창에서 버리기를 고른 닫기·종료(`requestDiscard` → `finishDiscard`), ③ 변경이 없는 종료(`applicationShouldTerminate`의 즉시 종료). 그래서 재생이 계속되고, 항목·제품 합성기·composition은 프로세스가 끝날 때에야 풀렸다(task 253 RECORD).

**교정(제품 코드, D-071).** `ProjectStore.releasePreviewForDisposal()`를 더하고 위 세 곳에서만 부른다. 이 함수는 재생을 멈춘다. 세대와 탐색 토큰을 올려, 진행 중인 계획·P1 선택·이미지 재구성이 설치 전 `g == generation` 검사에서 버려지게 한다. 이미지 Preview 작업을 취소하고, 대기 중인 탐색을 취소한 뒤 항목을 뗀다. 자막 층과 Spectrum overlay도 비운다. 여러 번 불러도 결과가 같다. 확인 취소, 최소화, 초점 변경, 프로젝트 전환에서는 부르지 않는다. 따로 소유하는 내보내기의 취소·정리 정책은 바꾸지 않았다. DEBUG 전용으로는 호출 횟수 계수기와, 확정된 종료 요청을 한 번 붙잡는 시험 hook을 더했다(`terminationRequestedHookForTest`).

**검증(T254-B1·C1, 자동, 앱 세션 모두 `-OTFLayoutSuite` 격리).**

| 세션 | 결과 | 확인한 것 |
|---|---|---|
| close-idle·playing·seeked | 14/14·15/15·15/15 | 저장한 프로젝트의 실제 창 닫기 경로. 종료 요청 1회, 재생 멈춤, 항목·계획 nil, 항목·합성기·videoComposition·composition 해제(종료 전 weak 참조로 관측), 설치 0, 프로젝트 파일 불변 |
| close-selection(P1) | 18/18 | 붙잡힌 오래된 P1 선택(g12)이 폐기 뒤 도착해 p1Selection 폐기 분기로 버려짐, 재설치 0, 붙잡혔던 결과 해제 |
| close-export | 18/18 | 내보내기 중 닫기 → 제품 확인 창(그동안 해제 0) → "저장 안 함" → 기존 정책대로 취소, 대상 파일 없음, 임시 폴더 제거, 항목 해제(706 ms) |
| close-quit | 14/14 | 변경 없는 종료 경로에서 해제(38 ms) |
| keep-1(B1) | 15/17 | K5 PREPARATION_FAILURE(runner에 REF=1 누락), K4 INCONCLUSIVE(상태 기록 없음) |
| keep-2(C1, 교정 빌드는 시험 파일만) | 16/17 | 확인 취소(편집기·항목 유지, 해제 0), 최소화·복원 뒤 같은 항목으로 재생, 앱 숨김·보임, 제품 확인 창을 거친 새 프로젝트 전환, 다시 열기와 정확한 프레임 228#14·#15 재생, 재생 중 버리기 해제, 두 번째 호출 멱등. **K4.previousItemReleased FAIL(아래 RECORD)** |
| 회귀(C1) | A7 연속 19/19, task 253 수명 주기 11/11, EditFix 30/30(key true, active true) | task 253 L6 노트가 이제 "item attached false playing false"다(노트 문구 끝의 괄호는 task 253 당시 설명이 남은 것) |

- **RECORD — 프로젝트 전환 뒤 이전 항목 유지(기존 경로, 원인 미확인):** 제품 확인 창으로 새 프로젝트를 만들면 현재 항목은 nil이 되고 계획도 nil이 된다. 그런데 이전 항목·합성기·composition이 다시 열기·새 설치·버리기 뒤까지 살아 있었다(두 시도에서 같음). 편집 추적에는 `host.ready … item <이전 항목> result=drop`만 남았다. D-071 코드는 이 경로에 없다(소스 확인). 붙잡는 쪽을 찾는 것은 남은 수명 주기 의무다.
- 제품 소스 변경: `ProjectStore.swift`(함수와 두 호출), `OnTheFrameApp.swift`(종료 경로의 호출과 DEBUG hook). 나머지는 DEBUG 시험(`T254SelfTest.swift`, 디스패치)이다.

**R-51 Q1–Q6 적용(D-069, 저장된 task 253 E1 증거, 새 렌더 없음).** `judge254q.py`가 analyze253v2(reference251.json과 `layerTransform`으로 기대값을 독립 계산)의 패치 값을 읽고, 평면 원본으로 Q3 화면 평균과 Q4를 모든 바이트에서 다시 계산한다. Q6은 컨테이너 colr(`colr252.py`)과 독립 SPS VUI 파서(`vui254.py`, 원본 SD601의 6/1/6을 정확히 읽어 확인)로 판정한다.

| 사례 | Q1 중립 | Q2 색(D-066) | Q3 패치 / 화면 평균 | Q4 평균·최대 | Q5 | Q6 |
|---|---|---|---|---|---|---|
| MX1 SMPTE-C + EBU(표기 없음) | 0.0 | 0.54 / 0.43 | ≤ 0.54 / S3 0.023, S4 0.023 | 0.0 · 1 | 판별 정확, 가장자리 1.0 | colr·VUI 1/1/1 video, CoreMedia709 |
| MX2 표기 없는 HD + full range SD709 + 표기 없는 SD | 0.0 / 1.0 / 0.0 | 0.47 / 1.08 / 0.54 | ≤ 1.08 / 0.024, 0.024 | 0.0 · 1 | 바탕 레이어 셀은 위 레이어가 덮음(기록), 나머지 정확 | 같음 |
| MX3 HD709 + SD601m | 0.0 | 0.47 / 0.45 | ≤ 0.47 / 0.018, 0.019 | 0.0 · 1 | 정확 | 같음 |
| E1 1080×1920·1280×720·3840×2160·FHD(DEBUG 탐침) | 0.0 | 0.54 / 0.47 | Export 없음(NOT_RUN) | 0.0 · ≤ 1 | 정확 | 버퍼만(Export 없음) |

- 통제된 이 fixture 범위에서는 Q1–Q6을 모두 만족한다. 정지 이미지, 실제 영상, 다른 프레임은 측정하지 않았다. R-51/D-052는 UNFULFILLED로 둔다. 자막에 덮인 패치와 크로마 경계는 판정에서 뺐다(정의대로). ColorPrimaries#2·USD576은 RECORD를 유지한다.

**A14 writer 반복 프레임.** 이 계약을 이미 프레임 단위로 판정하는 기존 시험은 `SubtitleExportTests.testMixedFpsGapsAndEndThroughR`이다. 23.976 fps 반복 프레임·빈틈·끝 소리를 쓰고, writer 출력을 프레임 격자마다 원본 판별로 확인하며, 출력 샘플 수가 타임라인 프레임 수와 같은지, 샘플 길이가 모두 한 프레임인지 본다. task 251 E5·E6에서 통과했지만 그 실행들의 소스 manifest가 없어 현재 커밋 소스의 증거로 쓰지 않는다. 현재 소스로 다시 돌리려면 Engine 빌드가 하나 더 필요해 task 254 예산(계획 1·교정 1, 앱에 사용) 밖이다(NOT_RUN). reader 표본 수가 출력 프레임 수와 같다는 가정은 쓰지 않는다. reader 쪽 올바른 계약(제안)은 다음과 같다. 각 표본이 자기 PTS 프레임의 기대 원본과 일치하고, PTS가 격자 위에서 증가하며, 빠진 프레임마다 기대값이 직전 프레임과 같다(반복·빈틈 지속). task 253의 E3 시도 2에서 빠진 프레임은 6·12·18…(25 fps → 30 fps 반복 간격)과 88–92·96… 구간이었다. 이 모양이 원본 구성과 맞는다는 것은 가설이다. 두 HARNESS_FAILURE 기록은 그대로 둔다.

**Q7 정지 이미지 검증 설계(제안, 기준값 미승인).**
- **기준 출처:** 알려진 값으로 생성한 fixture만 쓴다(소유자 파일 아님). sRGB JPEG, Display P3 JPEG, 알파 PNG(가장자리 포함), 각각 판별 셀·중립·원색 패치를 넣고 생성 스크립트·해시를 증거에 고정한다. 기대값은 ICC 정의(sRGB·Display P3 원색, sRGB 전달 곡선)와 D-066 출력 해석으로 독립 계산하며, 제품 이미지 경로를 기준으로 쓰지 않는다. JPEG 손실은 생성 단계의 디코드 값(독립 디코더)을 기준으로 해 분리한다.
- **색 해석:** 이미지 ICC → 작업 공간 → 출력 BT.709(D-066)를 선언하고, ICC 없는 이미지의 가정(sRGB)을 따로 기록한다. P3 → 709 범위 밖 색의 처리(잘림 여부)는 기록 대상이며 기준 결정이 필요하다.
- **기하·알파:** 맞춤·변환 뒤 위치, 1화소 경계, 미리 곱한/곱하지 않은 알파 합성 결과를 아래 레이어 색과의 기대 혼합으로 비교한다.
- **범위:** Preview(Metal 이미지 경로)와 두 Export 경로. 이미지 가져오기는 DEBUG + `OTF_IMAGE_IMPORT` 게이트 뒤에만 있으므로 실행에는 그 빌드 구성이 필요하다(IMG-1A REVISE 기록 유지).
- **판정 후보(미승인):** 영상 Q1–Q6과 같은 형식으로 정하되, JPEG 기준·알파 경계·P3 범위 밖 색은 별도 항목으로 둔다.

**P3 준비 — 의존 관계 기반 OFF/ON 행렬(제안, 실행하지 않음).** P3는 §15 정의대로 같은 회귀 묶음을 P1 플래그 꺼짐/켬으로 두 번 돌리는 것이다. 공개 Spectrum Export는 그대로 막혀 있다.

| 묶음 | 플래그 꺼짐(OFF) | 켬(ON) | 의존하는 계약 | 지금 남은 차단 |
|---|---|---|---|---|
| 편집·타임라인(EditFix, CopyPaste, Lane, R-52/R-55) | 실행 기록 있음(C3 EditFix 30/30) | 필요 | D-055–D-058 편집 계약 | 없음(실행 승인만) |
| 재생·seek·Undo/Redo(Preview, A7) | 부분 | A7 단일·연속 검증됨 | D-051, A7 | F1·A-010 열림, 내부 Undo/Redo Seek 지연 |
| 닫기·수명 주기(T254) | — | 필요 | D-071 | 위 task 254 결과, 프로젝트 전환 뒤 이전 항목 유지 RECORD |
| 색·기하(ColorFidelity, R-51 Q1–Q6) | 제품 합성기 경로 통과 | 같음(합성기 공통) | D-063–D-066, D-069 | 정지 이미지 Q7 미설계 실행, R-51 전역 수락 없음 |
| 오디오·파형 | 기존 Engine 시험 | 같음 | A-014 | 실제 MP3 미검증 |
| 자막 Export(writer) | 기존 시험 통과 기록(T251) | 같음 | A14 writer 격자 | 현재 소스 재실행 미실행(task 254 예산) |
| Spectrum overlay(Preview) | 기존 자체 검사 | 필요 | Spectrum 계약 | 공개 Export 차단 유지 |
| Spectrum Export 후보 통합 | 실행하지 않음 | 실행하지 않음 | E4-d, P4·P5 | E4-d NO-GO, P2 INCOMPLETE, P3 NOT_STARTED |

**남은 차단 요소(정확한 목록).**
- **P2 수락:** A-010·F1 열림(재현 0이지만 닫지 않음), A14 승인된 유예(writer 격자 재실행 미실행), 실제 화면 scan-out 미계측, L4 MEASURED_RECORD, 엄격한 hard 상한 없음.
- **P3 회귀 실행:** P2 수락과 P1 기술 수락 검토, 회귀 묶음 실행 승인(OFF/ON 두 번).
- **E4-d 재검토:** P3 결과, Spectrum Export 경로의 제품 합성기 parity(task 251 이후 미실행), 공개 Export 계약.
- **Spectrum Export 후보 통합:** 위 셋과 D-070(해상도 확장보다 먼저).

**G4 앱 세션 검토.** 직접 실행(커밋된 `g4watch3.py` 아래 실행 파일을 자식으로 실행, `runsuite254.zsh MODE=direct`)을 기존 B1 실행 파일과 EditFix로 시험했다. G4는 앱 프로세스를 소유 지도자(신원 기록)로 잡고 0.11 s 간격으로 감시했다(감시 CPU 5.6 %). 그러나 결과 폴더가 문서로 전달되지 않아 자체 검사가 시작되지 않았다. 120 s 상한에서 runner가 신원을 확인한 뒤 SIGTERM으로 끝냈다. 활성화·키보드 초점은 확인하지 못했다. 기존 활성화 계약(LaunchServices `open` + 문서 URL)을 보존하지 못하므로 통합하지 않았고, 앱 세션 runner는 `open` 방식 그대로다. 남은 방법(제안, 별도 승인): DEBUG 전용 실행 인수로 결과 폴더를 넘기고, 활성화·초점을 EditFix로 다시 확인한다. 엄격한 hard 상한 의무는 그대로다.

**저장공간 정리 제안(D-059, 실행 승인 없음).** 관리 저장공간 실측 31.18 GiB(조사 기준 초과, 검토 기준 35 GiB 미만). 읽기 전용 목록(`retirement-candidates-T254.tsv`, 결과 폴더의 T254-ER)은 후보 91개, 9.98 GiB다. 앱 빌드 캐시·중간 산출물 75개(4.71 GiB: `Build/Intermediates.noindex`, `SDKExplicitPrecompiledModules`, `ModuleCache.noindex`, `SDKStatCaches.noindex`, `CompilationCache.noindex`)와 끝난 Engine 시험 세션의 `arm64-apple-macosx` 16개(5.27 GiB)이며, 31개 빌드 폴더에 걸쳐 있다. 어떤 manifest도 이 경로를 참조하지 않는다. 앱 번들(`Build/Products`)·로그·증거·fixture·소유자 Export는 후보가 아니다. T248 tier A와 같은 범주다. 삭제·이동은 정확한 목록 승인 뒤에만 한다.

**사고 기록(덧붙임만).** task 253 앱 세션 a7c-1·life-1이 `-OTFLayoutSuite` 없이 실행되어 Debug 앱의 표준 설정 저장소를 썼을 수 있다(레이아웃 키). 확인하지 않았고 지우지 않았다. 판정에는 영향이 없다. task 254 세션은 모두 격리 저장소를 쓴다.

### 0.84 Task 253 — Export 통합 준비: A7 연속 대체·A-010·F1·수명 주기·FHD 밖 해상도·혼합 레이어 충실도 (2026-12-09)

소유자 승인(2026-12-09): 안전·검증 의무 정리, FHD 밖 해상도 조사, 독립 원본 충실도 기준 제안. 제품 소스(Release 경로)는 바꾸지 않았다. 추가한 코드는 모두 DEBUG/시험 전용이며, 바뀐 세 소스에서 `#if DEBUG`를 빼면 HEAD와 같다(비교 스크립트로 확인). 관문 불변.

**구현(DEBUG/시험 전용).**
- `SourceColorNormalizer.testOutputSize`(DEBUG): Engine 시험이 한 번의 계획·reader에 대해서만 설정하는 출력 크기. `CompositionPlanner`는 그 크기의 렌더 크기 차단만 푼다(다른 차단·공개 gate는 그대로).
- `T253SelfTest`(DEBUG 앱): `-OTFT253A7C`(A7 연속 대체), `-OTFT253Life`(수명 주기).
- `Task253Tests`(Engine): E1 해상도 탐침, E2 혼합 레이어 충실도, E3 A-010·reader 시각, E4 F1.

**빌드·실행(예산: 계획 2, 교정 2 중 계획 2·교정 1 사용).**

| 실행 | 결과 |
|---|---|
| B1 앱 빌드(G4 v3 + 0.5 s 표본기) | 249 s, gate OK, 컴파일러 최대 1239 MiB(표본기)/1243 MiB(G4), G4 표본 2249개·간격 중앙값 0.112 s·감시 CPU 1.5 %, 중지 없음 |
| E1 Engine 세션(G4 감싸기) | 149 s, 4개 중 3 통과(E1·E2·E4), E3 HARNESS_FAILURE(아래) |
| E2 교정 Engine 세션(E3만, 시도 2) | 131 s, E3 HARNESS_FAILURE(아래). 이 시험 묶음의 시도 예산을 다 썼다 |
| a7c-1, life-1 앱 세션 | 19/19, 11/11. 충돌 0, fixture 불변, 남은 프로세스 0 |

**의무별 결과.**

| 의무 | 상태 | 근거·한계 |
|---|---|---|
| A7 연속 대체 | AUTOMATICALLY_VERIFIED | 세대 A(잔물결 삭제, 1.6 s 보류)와 B(배율 1.8, 1.0 s 보류)가 선택 뒤 붙잡힌 동안 최종 C(실행 취소 2회)가 설치됐다. B·A는 설치 뒤(1063·1637 ms) 실제 p1Selection 폐기 분기에 들어갔다. 세대마다 종료 1회, 대체된 세대 설치 0, 늦은 도착 뒤 항목·경로·적용 세대 불변, 버린 composition 해제, 최종 프레임 USD#15이고 평면 해시가 편집 전과 같음(A·B 내용 없음), 회복 재생 21/21. task 252의 시험 결함은 "편집 뒤 처음 선택 단계에 닿는 세대를 붙잡는" 방식으로 고쳤다. task 252 단일 대체 검증은 그대로다 |
| A14 | DEFERRED_BY_APPROVAL(유지) | mono09 Reader 시간 범위 조사는 소유자 승인으로 종료됐고 다시 열지 않았다. 합성 fixture로 추가 RECORD: A-010 타임라인의 제품 reader가 431프레임에 대해 357개 샘플을 냈고, 샘플마다 표시 시각과 원본 판별이 모두 맞았다(불일치 0, 시각 역행 0). reader는 같은 프레임이 이어지는 구간을 한 샘플로 낸다(샘플 길이는 1/30 그대로). 시험은 두 번 모두 시험 코드의 가정 때문에 실패했다(1: 위치 순서로 대응, 2: 샘플 길이로 덮기). writer 경로는 출력 프레임 격자를 따라 이전 샘플을 유지한다(코드 검토, 실행 확인 아님) |
| A-010 | 열림(재현 0) | 새 항목 16개(구조 8, 제품 8)의 프레임 0 첫 버퍼가 모두 기대값 `id71#10`이었다(과거 받기 규칙 그대로). 제품 Preview 항목은 제품 composition을 쓰고, 구조 composition은 DEBUG·이전 도구만 읽는다. 재현이 없다고 닫지 않는다 |
| F1 | 열림(재현 0) | 제품 6회: 재생 시작 요청 순서 0, 1, 2, …(프레임 1 요청 누락 0회), 비디오 출력 0–19 순서대로. 구조 3회도 프레임 1 전달. 화면 scan-out은 보지 않았다. 재현이 없다고 닫지 않는다 |
| 수명 주기 | AUTOMATICALLY_VERIFIED(범위 한정) | 유휴(항목 없음) → 재생·탐색 12회 → 완료 Export(임시 폴더 제거) → 취소 Export(대상 없음, 임시 폴더 제거, 알림 없음) → 편집으로 대체된 항목·제품 합성기·composition 해제 → 재생 중 제품 버리기 경로 → 시험 분리 뒤 항목·합성기 해제. 기존 대상 보호는 task 252 Engine 증거를 유지한다 |
| 수명 주기 발견 | RECORD | 제품 버리기·창 닫기 경로(`abandonBackgroundWork`)는 Export·가져오기를 취소하지만 Preview 항목을 떼지 않는다. 재생도 계속된다. 항목과 합성기는 프로세스 종료 때 풀린다. 제안: 편집기 닫기 때 항목을 명시적으로 뗀다(별도 승인) |

**FHD 밖 해상도.**
- 고정 가정(소스 확인): 정규화기 출력 1920×1080(대상 버퍼 크기 검사 포함), planner 렌더 크기 차단, `SharedFramePreview`·`SharedFrameCore`, 자막 writer(쓰기 설정, overlay 1920×1080, 원본 버퍼 크기 검사), 세션 Export `AVAssetExportPreset1920x1080`, `ProjectFile` 설정(1920×1080 30 fps만), 가져오기 원본 크기 상한(긴 변 1920), 이미지 Preview(FHD 전용). 변환·좌표(`layerTransform`)와 합성기 출력 버퍼(render context)는 이미 렌더 크기를 따른다.
- 탐침(E1, 시험 전용 크기, 같은 합성기): 1920×1080 대조·1080×1920·1280×720·3840×2160 모두 경로 `productNormalizer`, 30프레임·시각 연속, 출력 420v·해당 크기·태그 709/709/709·CGColorSpace CoreMedia709, Preview 탭 프레임 15 정확. 시험 크기를 끄면 FHD가 아닌 계획은 `builtin709Fallback`이다(공개 gate 불변). 독립 분석: 두 레이어 모두 판별 셀 정확, 중립 0.0, 색 패치 FHD와 같은 값(SMPTE-C 0.54, 709 0.47), 가장자리 비 1.0.
- 비용(RECORD): 렌더 평균/p95 ms(첫/반복) — FHD 1.37/2.29, 1.24/2.38; 세로 1.81/5.07, 0.70/1.02; 720p 0.73/0.89, 1.08/1.65; 4K 2.70/5.07, 1.55/2.08. 4K 탐침 중 footprint 127.6 → 194.9 MiB. 원본은 FHD 이하라서 4K는 확대 렌더다.
- 설계 제안(미승인): 정규화기 크기를 대상 버퍼에서 받고, overlay·writer 설정을 `RenderSettings`에서 만들고, 세션 Export 프리셋을 크기에 맞게 고르거나 writer로 통일한다. 프로젝트 설정·원본 상한·공개 4K는 형식·정책 결정이므로 BLOCKED_BY_OWNER_DECISION이다. 3시간 Export는 하지 않았다.

**혼합 레이어 원본 충실도(E2, RECORD).** `analyze253v2.py`가 기대 위치를 시간선 매개변수와 `layerTransform` 정의에서, 기대 색을 reference251.json에서 계산한다(정규화기를 기준으로 쓰지 않음). v1 출력도 보존했다(v1은 자막 상자 임계 3이 Export 경로 간 인코더 차이로 부풀었고, 반 화소 가장자리를 바깥에서 읽었다).

| 사례 | 레이어 | S1·S2(제품 Preview 입력) | S3·S4(Export 디코드) |
|---|---|---|---|
| MX1 | SD601(SMPTE-C) + USD576(EBU, 표기 없음, 0.35) | 중립 0.0, 색 0.54/0.43(D-066 모델) | 같음(0.44), S4 자막 덮인 패치 분리 |
| MX2 | UHD(표기 없는 HD) + SD709F(full range, 0.4) + USD(0.3) | 중립 0.0/1.0/0.0, 색 0.47/1.08/0.54 | 같음 |
| MX3 | HD709 + SD601m(601 행렬·709 원색, 0.4) | 중립 0.0, 색 0.47/0.45 | 같음 |

- S2 = S1(평균 0.0), S3 대 S1 평균 0.018–0.024(인코더 잡음). 이중 변환 없음(있으면 SMPTE-C 색이 약 10코드 움직인다). 레이어 판별 셀은 위 레이어가 덮은 MX2 바탕(프레임 번호는 맞음)을 빼고 모두 정확하다. 기본 합성기 경로(S1n)는 원색 변환이 없다(색 22코드, RECORD).
- 정지 이미지는 이번에 측정하지 않았다(NOT_RUN, IMG-1A 경로).

**R-51 정량 기준 제안(미승인, 관찰값에 맞춰 고른 값이 아님).**

| 항목 | 제안 기준 | 근거 |
|---|---|---|
| Q1 중립(p0·p5·p10·배경), S1·S2 | 채널별 최대 \|Δ\| ≤ 2코드(8-bit) | task 251 계약 값. 기준값 양자화 0.5 + 4:2:0 평균 0.5 + full→video 범위 반올림 1 |
| Q2 색 패치 내부, S1·S2 | D-066 기준 모델 대비 ≤ 2코드 | 기준값 양자화 1 + 크로마 위치·half-float 반올림 1. 가장 가까운 대안 모델과 거리 ≥ 2.58코드(EBU 감마 2.2), 이중 변환 약 10코드이므로 둘 다 걸러 낸다 |
| Q3 Export 디코드 내부(덮이지 않음), S3·S4 | ≤ 3코드, 화면 평균 \|Δ\| 대 S1 ≤ 0.1 | H.264 10 Mb/s 양자화 1 추가. 평평한 패치의 내부 평균 잡음 ≤ 0.3 |
| Q4 Preview 입력 = 인코딩 전 | 평균 ≤ 0.01, 최대 ≤ 1코드 | 같은 합성기·같은 버퍼여야 한다 |
| Q5 기하 | 판별 셀 정확, 정수 배치의 덮이지 않은 가장자리 비 ≥ 0.95 | task 251 가장자리 교정 기준. 반 화소 배치는 RECORD |
| Q6 메타데이터 | 출력 colr·VUI 1/1/1 video range, 합성기 출력 CGColorSpace CoreMedia709 | D-063–D-066 |
| Q7 정지 이미지 | 이미지 경로 검증 뒤 따로 정한다 | 미측정 |

- 측정 불확실성: 내부 50 % 평균(가장 작은 패치 약 18×21화소), 8-bit, 기준은 gen251 부동소수 계산. 물리 화면 휘도는 R-51 데이터 경로 밖이며 소유자 시각 확인으로 따로 다룬다.
- 이번 결과는 Q1–Q6을 모두 만족한다. 그래도 R-51/D-052는 소유자 수락 전까지 UNFULFILLED이다.

**Q1–Q6 승인(D-069, task 253 마무리 2026-12-09)과 측정 정의.** 승인 범위는 통제된 SDR fixture 검증이며 전역 R-51 수락이 아니다.
- **프레임 선택:** fixture마다 판별 셀이 프레임 번호를 담는 프레임 15(30프레임 fixture의 가운데). 혼합 사례도 같은 시간선 프레임. 판별이 기대 원본·프레임과 다르면 그 프레임의 색 판정은 하지 않고 Q5 실패로 기록한다.
- **영역과 마스크:** 기대 레이어 사각형은 시간선 매개변수와 `layerTransform` 정의로 계산한다(정규화기를 기준으로 쓰지 않음). 패치 내부는 패치 사각형의 가운데 50 %(가장자리에서 패치 폭·높이의 25 %를 뺌)이며, 이렇게 크로마 경계와 패치 가장자리를 Q1–Q3 밖에 둔다. 위 레이어 사각형이나 자막 상자에 닿는 패치는 Q1–Q3에서 빼고 "덮임"으로 따로 기록한다. 자막 상자는 두 Export 경로(S3 자막 없음, S4 자막 있음)의 Y 차이가 40코드를 넘는 화소(2화소 간격 표본)의 경계 상자에 2–3화소 여백을 더한 것이다. 중립은 패치 p0·p5·p10이고 배경은 Q1에 넣지 않는다.
- **집계:** Q1·Q2는 패치 내부의 Y·Cb·Cr 채널 평균(반올림 전)을 기준과 비교하고 패치·채널 중 최대 \|Δ\|로 판정한다. Q3 패치 기준도 같다. Q3 화면 평균은 S3·S4 대 S1의 모든 바이트(Y·CbCr 평면) 평균 \|Δ\|이며, S4는 자막 상자와 그에 맞는 크로마 영역을 뺀다. Q4는 같은 프레임 S2 대 S1의 모든 바이트 평균·최대다.
- **인코딩 단계:** S1 제품 reader(인코딩 전 합성 출력), S2 Preview 탭(같은 합성기), S3 세션 Export 디코드, S4 writer Export 디코드. Q1·Q2는 S1·S2, Q3은 S3·S4, Q4는 S1 대 S2에만 쓴다.
- **Q5:** 판별 셀은 모든 레이어에서 정확해야 한다. 위 레이어가 셀을 덮으면 "덮임"으로 기록한다. 가장자리 비는 레이어 사각형을 정수 경계 안쪽으로 맞춘 뒤, 가운데 1/3 구간에서 바깥 한 줄 대 바로 안쪽 한 줄의 Y 평균 비다. 다른 레이어가 덮거나 화면 밖인 가장자리는 판정하지 않는다. 국소 결함 검출과 기존 기하 assert는 그대로 둔다.
- **Q6:** 두 Export의 컨테이너 colr(nclx)와 비트스트림 SPS VUI가 모두 1/1/1·video range이고, 합성기 출력과 Preview 탭 버퍼의 `kCVImageBufferCGColorSpaceKey`가 CoreMedia709다.

**G4.** 커밋된 `app/scripts/g4watch3.py`로 B1 빌드와 Engine 세션 두 번을 감쌌다(중지 없음). 앱 세션 runner에는 넣지 않았다. `open`(LaunchServices)으로 띄운 앱은 감시기의 소유 프로세스로 증명할 수 없어서다. 제안: 앱 실행 파일을 감시기 아래에서 직접 실행한다(활성화 계약이 바뀌므로 소유자 결정). 엄격한 hard 상한 의무는 그대로다.

**저장공간.** 관리 저장공간이 30.11 GiB로 조사 기준 30 GiB를 넘었다. 읽기 전용으로 경로별 증가와 정리 후보를 기록했다(삭제·이동 없음, 결과 폴더의 저장공간 노트).

**보존.** task 252까지의 모든 결과와 실패 기록, ColorPrimaries#2·USD576 RECORD, 관문 상태.

### 0.83 Task 252 마무리 — M2 교정 시도·A7 선택 계층·화면 시각 계측·G4 v3 운영 통합 (2026-12-09)

**소유자 승인(2026-12-09):** D-066·D-067 수락, 측정한 FHD 성능 결과 다섯 가지를 그 작업량 범위에서 수락(전체 P1 성능 수락은 PENDING), 자동 M1·M3를 Engine·합성 범위에서 수락, M2 추가 시도 1회, A7 선택 계층 진단, 화면 시각 계측 검토, G4 강화 검증과 조건부 운영 통합, 마지막 교정 빌드 1회 사용. 기록: [D-068](DECISIONS.md).

**변경(DEBUG·시험 전용, 제품 경로 불변).** `ProjectStore.swift`의 DEBUG 블록에 A7 시험용 갈고리 세 개(`testSelectionDelay`, `selectionReturnedHookForTest`, `staleSelectionDroppedHookForTest`)를 추가했다. 새 `T252FinalSelfTest.swift`(`#if DEBUG`)와 `OnTheFrameApp.swift` DEBUG 분기 두 개를 추가했다. `#if DEBUG`를 걷어 낸 텍스트는 세 소스 모두 HEAD와 같다(스크립트로 비교, 음성 대조 포함). 교정 빌드 T252-F는 1회, 253 s 걸렸고 gate OK였다. 기존 0.5 s 표본기에서 컴파일러 최대는 1240.7 MiB(C3 빌드 1239.6 MiB와 같은 수준), 트리 최대는 1893 MiB였고, guard 중지는 없었다. 새 파일의 경고는 0개다.

| 항목 | 상태 | 근거와 한계 |
|---|---|---|
| 하네스 사전 점검 | 완료 | 코드 검토로 컴파일 위험 표현을 미리 고쳤다(키워드 같은 변수 이름, 긴 문자열 식, 클로저 격리). `#if DEBUG` 밖 텍스트 동일성 확인. G4 v3는 합성 시험 r1에서 결함 1개(앞서 끝난 리더가 남긴 자식 누락), 통합 검토에서 결함 1개(아직 없는 DerivedData 폴더의 du 실패 → 시작 즉시 fail-closed 종료)를 발견해 r2·r3로 고쳤다. 실제 빌드 전에 실제 drive 흐름으로 리허설 2회를 했다. 결함은 모두 PREPARATION/HARNESS로 분류하고 기록을 보존했다 |
| M2 창 이동 | AUTOMATICALLY_VERIFIED | 앱 자체 편집 창을 G52A(id 3, 144 Hz) → 내장(id 1, `CGDisplayIsBuiltin`) → G52A로 옮겼다. 배치 [3,1,3] |
| M2 프레임 동기 | AUTOMATICALLY_VERIFIED | X2의 두 결함을 고쳤다. seek k−1(정확) 뒤 seek k를 하고, `itemTimeForDisplay == k`와 원본 id·프레임 비트가 모두 맞을 때만 받는다. SD601 타임라인 15 → id 225 #15, SD709 타임라인 45 → id 226 #15. 세 배치 모두 거부 0, 같은 시각을 다시 요구하지 않았다 |
| M2 버퍼 일치 | AUTOMATICALLY_VERIFIED | 세 배치에서 평면 해시가 같다(SD601 `2a772043…`, SD709 `e1673dce…`). 첨부도 같다. `CGColorSpace` 첨부는 kCGColorSpaceCoreMedia709(ICC `a1096ca4…`, D-065 유지)다. p0/p5/p10/배경 Y는 16/125/235/68, Cb·Cr는 128 |
| M2 화면 표시 | OWNER_VERIFICATION_PENDING | AVPlayerLayer가 화면에 낸 화소는 관측하지 않았다(캡처 없음). 버퍼 일치를 화면 표시 일치로 보지 않는다 |
| M2 화면 표시(소유자) | OWNER_VERIFIED(시각 범위) | 소유자 M2 화면 확인(2026-12-09, T252-F `0a71f81e…`, SD601): G52A → XDR → G52A 스크린숏 3장 모두 PASS(눈으로 비교), 어두운 Preview 재발 없음. 시각 범위에서만 수락하며, 수치 RGB 동일·물리 휘도·같은 프레임 동일성은 주장하지 않는다(자동 M2 19/19는 별도) |
| A7 선택 계층 오래된 결과 폐기 | AUTOMATICALLY_VERIFIED(단일 대체) | `-OTFProductionPreviewP1` 실행에서 세대 3의 선택이 돌아온 뒤 900 ms 붙잡았고, 그동안 세대 4(실행 취소)가 설치됐다. 세대 3은 실제 `guard g == self.generation`의 p1Selection 분기에 들어갔다(EditTrace `discard(stage=p1Selection)` + 갈고리). 세대별 종료는 정확히 1회였고, 대체된 세대는 설치되지 않았다. 늦은 도착 뒤 항목·경로·적용 세대·교체 수는 변하지 않았다. 버린 video composition·계획 composition은 해제됐다. 재생 헤드 프레임은 최신 타임라인(id 228 #15)이었고, 이후 실시간 재생에서 21/21 버퍼가 id·프레임과 맞았다 |
| A7 연속 두 번 대체(burst 2) | HARNESS_FAILURE(NOT_EXERCISED) | 실행 취소·다시 실행이 세대를 두 번 올려서, 붙잡은 세대(5, 7)는 재구성되지 않았고 선택도 돌아오지 않았다. 제품 결함 증거는 없다. 빌드 예산이 끝나 고치지 않았다 |
| 화면 시각 계측(PF) | RECORD, 화면 scan-out NOT_VERIFIED | 미리보기 뷰의 CADisplayLink(144 Hz)가 vsync 목표 시각마다 항목 비디오 출력에 새 버퍼가 있는지 물었다. 대상은 T252-M3 복사본, 12 s 재생이다. tick 1371, 새 버퍼 355, 구간 60…416(357프레임), 건너뜀 2(재생 시작 60→62, 97→99), 반복 0, 늦은 버퍼 0, 내용 비트 불일치 0이다. access log 버린 프레임은 값 없음(−1). 이것은 vsync에 맞춘 출력 가용성이며 화면에 실제로 그려진 프레임이 아니다. 공개 API의 AVPlayerLayer에는 프레임별 표시 콜백이 없다. 실제 표시 시각에는 Metal drawable presented handler(구조 변경) 또는 화면 캡처(권한 필요, 미승인)가 필요하다 |
| D-067 측정 결과 | 측정한 작업량에서 수락(D-068) | §0.82의 FHD 짧은 fixture 결과. 이번 변경은 DEBUG 갈고리뿐이라 다시 재지 않았다. 전체 P1 성능 수락 PENDING |
| G4 v3 원형 | AUTOMATICALLY_VERIFIED(합성) | libproc 표본(약 1 ms, ps 약 20 ms 대비), 새 세션·그룹, 리더를 끝까지 회수하지 않아 그룹 id 재사용 차단, 신원(pid+시작 시각 µs) 확인 뒤 신호, 이름 기반 kill 없음, 감시기가 죽으면 보호자 프로세스가 종료. 합성 r2 16/16과 r3 저장공간 3/3이 설계대로 동작했다(그룹 이탈·재부모화 추적, SIGINT 무시 프로세스는 우아한 경로 2.04 s·hard 경로 3.5 ms로 KILL, 감시기 SIGTERM·SIGKILL, PID 재사용 주입, 관측 실패 fail-closed, 리더 뒤 남은 자식, 감시 표본기 이상 없음). 같은 모양의 무관한 감시 대상 2개는 살아남았다. 유휴 부하 CPU는 0.1 s 간격 3.6%, 0.5 s 간격 1.6%(한 코어 기준) |
| G4 v3 운영 통합 | AUTOMATICALLY_VERIFIED(이 빌드 runner) | T252-F 빌드를 g4watch3 r3 아래에서 실행했고, 기존 0.5 s 표본기는 그대로 병행했다. 표본 2390, 간격 중앙값 0.107 s·최대 0.116 s, 감시기 CPU 1.6%. 컴파일러는 소유 프로세스로 잡혔다(최대 1248 MiB, 일부는 그룹 밖이지만 계보로 추적). 정지 0, 남은 프로세스 0. 리허설 FR1(정상)·FR2(축소 한도 → 우아한 정지, drive exit 5) 통과. 앱 세션 runner에는 적용하지 않았다(`open`으로 띄운 앱은 launchd 자식이라 소유를 증명할 수 없다. 기존 runner의 TERM→KILL 유지) |
| 엄격한 hard 상한 | 미충족(유지) | 표본 뒤 감지·종료이므로 초과량 = 한 간격의 증가 + 종료 시간이다(합성 hard 128 MiB에서 162 MiB). 메모리 rlimit은 macOS가 강제하지 않는다. 진짜 저장공간 상한에는 할당량 볼륨 같은 기반 변경이 필요하다(미승인) |
| `ColorPrimaries#2` | RECORD 유지 | M2 앱 탭 6/6에 표기가 나타났지만, 평면 해시는 세 배치에서 같다 |
| USD576 | RECORD 유지 | 변경 없음. 경계·보간·인코더 설정을 바꾸지 않았다 |

**G4 재현:** 저장소의 `app/scripts/g4watch3.py`(r3와 바이트 동일)·`g4work3.py`·`g4-suite.zsh`를 저장소 사본으로 다시 돌려 합성 17/17이 예상대로 나왔다. 통합은 감싸는 명령으로 **선택 적용(opt-in)** 한다. `build.sh`·기본 표본기·앱 세션 runner에는 들어 있지 않다(app/README).

**보존:** X1·X2 결과, E2 과거 실패, C2 FAIL, M1·M3 자동 수락 범위(소유자 수동 PASS 아님). 관문은 바뀌지 않았다. D2는 D-066 범위에서 POLICY_APPROVED다. P1은 CONDITIONALLY_ACCEPTED_TECHNICAL, P2는 INCOMPLETE, P3는 NOT_STARTED, L4는 MEASURED_RECORD, 전체 성능 수락은 PENDING, CIContext는 NON_SHARED, Preview correction은 ACCEPTANCE_PENDING, 원래 blackout 원인은 UNCONFIRMED, E4-d는 NO-GO, 공개 Spectrum Export는 BLOCKED, R-51/D-052는 UNFULFILLED다. A14, A-010, F1, 전체 parity, 독립 색 충실도, FHD 밖 해상도 의무는 남아 있다.

### 0.82 Task 252 확장 — 결정 반영·A7 내부 분기·P1 기준 측정·자동 M1–M3·G4 강제 설계 (2026-12-09)

**소유자 결정(2026-12-09):** D2 정책 승인([D-066](DECISIONS.md)), P1 성능 기준 검증용 승인([D-067](DECISIONS.md), 성능 수락은 PENDING), `ColorPrimaries#2` RECORD 유지, G4 강화 강제 설계·검증 승인, A7 내부 진단 하네스 승인, USD576 가장자리 연화 RECORD 유지·추가 조사, M1–M3 자동 실행. 무인 실행. 공개 기능 활성화·릴리스 승인 없음.

**변경(미커밋):** `ProductFrameCompositor.swift`에 DEBUG 전용 `testHooks`(요청 수락·렌더 전·전달 전·종료·렌더 시간 관찰 지점과 장부 진단 켜기). 시험에서만 설정하며 앱은 설정하지 않는다. `#if DEBUG` 블록을 뺀 텍스트는 HEAD와 바이트 단위로 같다(검사 스크립트로 확인). 새 시험 `Task252ExtensionTests.swift`. 앱 C3 실행 파일은 다시 빌드하지 않았다(C3 앱 = 계측 이전 소스). 기존 시험·허용 오차·관문 상태 불변.

**빌드(확장 예산: 계획 2·교정 2):** X1(계획 1) 5/5 통과, 226 s, 최대 컴파일러 770 MiB. X2(교정 1, M2만) 창 이동 확인·프레임 비교 하네스 결함 FAIL, 140 s, 707 MiB. X3(계획 2) 계측이 들어간 소스(관찰 지점 꺼짐)로 영향받는 Engine 회귀 90개: 실패 0, 건너뜀 7(기존부터 비활성인 IMG1A 묶음). SharedFramePreview 41, ExportEndToEnd 7, RenderEquivalence 7(합성기 결정성 포함), SubtitleExport 7, SourceColorNormalizer 6, CompositionEdgeCoverage 5, MultiLaneExport 3, PreviewColorDiagnostic 1, Task252Validation 6. 315 s, 최대 컴파일러 712 MiB. 교정 1회는 쓰지 않았다. guard 중지 없음.

| 항목 | 상태 | 근거·한계 |
| --- | --- | --- |
| D2 정책 | POLICY_APPROVED (D-066) | 구현 변경 없음. 1.961 모델 ≠ 공식 BT.709 OETF ≠ BT.1886. 보편 충실도 인증 아님, R-51 미충족 |
| A7 장부 드문 분기(제품 합성기) | AUTOMATICALLY_VERIFIED(강제, 내부 관측) — 단 "오래된 선택 폐기"는 NOT_EXERCISED | player: 수락 44 = 종료 44, 각 1회, 알 수 없는 종료 0. 강제한 늦은 완료(다른 스레드 취소가 렌더 중 도착) → `cancelled`로 전달(composed 아님), 렌더 안 재진입 취소 → 가로채기 1·버린 렌더 1, 종료 호출 안 재진입 → provablyEntered 1·`composed` 1회. 대기 2, 취소 중 수락 3(관측, 결정적 강제 아님), 미해결 0, 남은 요청 0, 합성기·normalizer·CIContext·항목 해제, 복구 프레임 15 기준과 동일. reader: 120/120 각 1회, 강제 취소로 109프레임 읽힘·상태 완료, 해제. 이후 Export 120프레임 기준과 동일. 가로채기는 렌더 끝(마지막 접근자 뒤)에 넣어 종료 뒤 접근자 호출 0 — 렌더 도중 접근자 호출이 남은 변형은 강제하지 않았다. SharedFramePreview 선택 계층의 폐기는 이 하네스 범위 밖 |
| P1 기준 (1)–(4) | 측정값 기준 충족(RECORD), **성능 수락 PENDING** | 아래 표 |
| P1 기준 (5) 실시간 재생 | 출력 전달 RECORD, 화면 표시 NOT_VERIFIED | 아래 |
| 자동 M1 표기 없는 SD | AUTOMATICALLY_VERIFIED (Engine 수준) | 아래 |
| 자동 M2 창 이동 | 창 배치 전환 AUTOMATICALLY_VERIFIED, 프레임·화소 안정성 FAIL(하네스), 화면 표시 OWNER_VERIFICATION_PENDING | 아래 |
| 자동 M3 여러 영상 + 자막 | AUTOMATICALLY_VERIFIED (Engine 수준) | 아래 |
| G4 강화 강제 | 원형 합성 검증 완료, 운영 runner 미적용(소유자 결정) | 아래 |
| `ColorPrimaries#2` | RECORD 유지 | 새 관측 아래 |
| USD576 가장자리 연화 | RECORD 유지 | 제한 조사 아래 |

**P1 기준 측정(X1, 이 Mac, 짧은 생성 fixture, 120프레임, 각 3회 교대·cold/warm 구분).** 렌더 = 합성기 normalizer 렌더(디코드·인코드 제외).

| 경우 | 렌더 평균 / p95 / 최대 (ms) | Export 제품/기본(중앙값 비) | seek p95 제품 / 기본 (ms) |
| --- | --- | --- | --- |
| 레이어 1 (세션 경로) | 0.79 / 1.28 / 5.52 | 0.995 | 10.5 / 9.5 |
| 레이어 3 (세션 경로) | 1.38 / 2.13 / 8.41 | 0.87 | 24.7 / 28.8 |
| 레이어 3 + 자막 (writer 경로) | 1.58 / 2.30 / 5.25 | 0.94 | 24.3 / 26.6 |

- seek은 정확한 표시 시각 확인을 포함한다(목표 24개, 누락 0).
- 유지 메모리: Export·취소 6주기 전 54.3 MiB → 후 54.9 MiB(+0.6 MiB, 주기 중 최대 92 MiB).
- 실시간 재생(기준 5): 기존 1080p Export(9240프레임)의 40초 지점부터 30초를 1배속으로 재생하고, `AVPlayerItemVideoOutput`을 약 5 ms 간격으로 폴링했다.
  - 제품: 897프레임 연속, 출력에 오지 않은 프레임 0, 간격 0, 재생 시계 대비 지연 p95 4.8 ms(폴링 간격 수준), 렌더 평균 1.91 ms, CPU 2.6 s, 최대 footprint 122 MiB.
  - 기본: 897프레임 연속, 누락 0, CPU 1.4 s.
  - 접근 로그에는 사건이 없었다.
  - AVPlayerLayer 표시·vsync 단계는 관측하지 않았다 → 화면 표시 기준 NOT_VERIFIED.
- 구분: 디코더(기본 단일 읽기 120프레임 약 0.06 s), 합성기(위 렌더), 인코더(Export 약 0.5 s, 두 경로 같음), 표시(미관측).
- GPU 측정 없음.

**자동 M1(X1, 격리 사본 `T251-USD.mp4` da477970…, 원본 해시 불변).**
- 추정 정책: 640×480 SD, 원색 SMPTE_C·전달 709·행렬 601, 모두 추정(inferred). 경로는 productNormalizer.
- 정확한 Preview 탭(표시 프레임 15) = 합성기 출력(비트 단위 동일). 첨부는 CGColorSpace CoreMedia709와 `ITU_R_709_2` 문자열.
- 출력 `T252-M1-USD-session.mp4`(acc2d3bb…), `T252-M1-USD-writer.mp4`(7c430934…): 각 30프레임·1.0 s·30 fps, colr nclx 1/1/1·video range(박스 직접 판독).
- 디코드한 원본 ID 228·프레임 0–29가 두 파일 모두 일치. 자막은 프레임 5–24에 연속으로 있다(기대 5–24).
- 독립 gen251 참조 대비(합성기·Preview·세션·writer 네 단계): 중립 0.00, 1.961 모델 색 패치 0.55(BT.709 OETF 9.96, 2.4 8.35), 가장자리 68/68, 자막 밖 최대 |dY| 4.
- 앱 가져오기·타임라인 UI는 거치지 않았다(같은 planner·합성기·ExportService). 소유자 수동 PASS가 아니다.

**자동 M2(X1 BLOCKED → X2).**
- X1은 내장 화면의 한국어 이름 때문에 BLOCKED(하네스 결함)이었다. X2는 `CGDisplayIsBuiltin`으로 판별했다.
- 화면: Odyssey G52A(ID 3, 배율 1, 프로파일 "Odyssey G52A", EDR 1), 내장(ID 1, 배율 2, "Color LCD", EDR 가능 16·현재 1.2).
- 앱 소유 진단 창(AVPlayerLayer, resizeAspect)을 G52A → XDR → G52A로 옮겼다. SD601·SD709 모두 창 화면 ID [3,1,3](기대와 일치)이고 레이어 표시 준비가 됐다.
- 같은 프레임·화소 비교는 하네스 결함으로 FAIL이다. 1단계는 seek 직후의 프레임 0 버퍼를 받았고, 3단계는 같은 시각으로 다시 seek해서 새 버퍼가 없었다. 시도 2회를 소진해 다시 실행하지 않았다.
- AVPlayerLayer가 색 맞춤 후 낸 화소는 화면 캡처 없이는 볼 수 없다 → OWNER_VERIFICATION_PENDING. 과거 C2 FAIL과 C3 소유자 스크린숏 증거는 그대로 둔다.

**자동 M3(X1, 생성 원본 otf-A b30bf06e…·otf-B bd700bea…).**
- 구성: 14 s·420프레임.
  - 아래 레이어: A 0–119, B 120–209, A 210–329, B 330–419.
  - 위 레이어: 35%(672×378, x 1224–1895·y 24–401)로 B 30–119, A 150–269, B 300–389.
  - 자막: 90–209.
  - 오디오: 두 레이어 모두.
- writer 경로로 `T252-M3.mp4`(cd9997fe…)를 내보냈다. colr 1/1/1.
- 독립 기대표와 비교:
  - 아래·위 레이어 원본 ID·프레임은 420프레임 모두 일치(위 레이어가 없는 구간에는 겹침 코드 0).
  - 자막은 프레임 90–209에 연속으로 있다. 실제 출력에 자막이 들어 있음을 확인했다(같은 구성의 자막 없는 세션 참조와 비교).
  - 첫 프레임은 A#0, 마지막 프레임은 B#89이고 평균 Y 90(검정 아님).
  - 레이어 배경 색은 원본 디코드와 같다(A 63/121/160, B 88/112/104).
  - 겹침 가장자리: x 1223/1224, y 23/24·401/402, x 1895/1896에서 바로 끊기고 어두운 테두리가 없다. 처음 잰 왼쪽 바깥 열 값은 아래 레이어 내용이 섞인 것이었고, 내용이 없는 행에서 다시 재서 확인했다.
  - 오디오 길이 14.0 s는 영상과 같다. 클릭 시작점 34/34가 오차 0 표본으로 일치했다.
  - 정확한 Preview 탭(45·160·419)이 인코딩 전 화소와 비트 단위로 같다. 디코드 대 인코딩 전 평균 |dY| 0.18–0.19.
- 서로 다른 두 인코더(writer 대 세션 참조) 사이의 자막 밖 표본 최대 |dY| 110은 RECORD이며, 색이 크게 바뀌는 경계에서 생긴다.
- 화면 표시 수준의 Preview 동등성은 주장하지 않는다.

**G4 강화 강제(설계·합성 검증, 운영 runner 미적용).**
- 감사 결과:
  - 현재 runner는 0.5 s 표본 조기 중지(컴파일러 1280 MiB, 트리 2.7 GiB, 예측 1536 MiB, 압력, 약 10 s마다 저장공간 39.25 GiB)만 한다.
  - README의 hard 값(2 GiB·3 GiB·40 GiB)은 따로 판정하지 않는다.
  - 중지는 swift-test에 SIGINT만 보내고, 단계 상승·자식 소멸 확인이 없다. swift-test를 못 찾으면 신호를 보내지 않는다.
  - 프로세스 계보는 ppid 기준이라 부모가 바뀐 프로세스를 놓친다.
- 원형 `g4watch2.py`:
  - 자기 프로세스 그룹에서 실행하고, 그룹·ppid 두 기준으로 구성원을 센다.
  - 표본마다 조기·hard를 따로 판정한다(프로세스별·합계·저장공간 증가).
  - INT → TERM → KILL 단계 상승과 소멸 확인을 하고, 선택적으로 RLIMIT_FSIZE를 건다.
- 줄인 한도로 한 합성 시험(실측 표본 간격 약 0.14 s):

| 시험 | 결과 |
| --- | --- |
| 프로세스별 | 조기 96 MiB → 126 MiB에서 중지. hard만 128 MiB → 174 MiB에서 중지 |
| 합계 트리 3개 | 200 MiB → 220 MiB |
| 부모가 바뀐 손자(같은 그룹) | 감지·종료 |
| 300 MiB 급증 | 314 MiB에서 중지 |
| SIGINT·SIGTERM 무시 | 2.2 s 뒤 SIGKILL. 그동안 304 MiB까지 증가 |
| 저장공간 hard 32 MiB | 32 MiB에서 중지 |

- 모든 시험에서 종료까지 약 0.11 s(KILL 제외)였고, 남은 프로세스는 0이었다.
- 커널이 강제하는 것은 RLIMIT_FSIZE뿐이다(파일 하나 정확히 8 MiB, EFBIG). 메모리 rlimit(AS·DATA·RSS)은 설정도 강제도 되지 않았다.
- 원형 결함 2건을 기록했다. v1은 종료한 자식을 회수하지 않아 계속 돌았고 시험 프로세스를 직접 종료했다(v2로 교정). 감시 폴더가 없으면 관측 손실로 멈춘다.
- **결론: 표본 뒤 감지·종료이며 엄격한 hard 상한이 아니다.** 초과량은 표본 간격 동안의 증가량에 종료 지연을 더한 값이다.
- 제안(미승인, 소유자 결정):
  - (a) 운영 runner에 hard 판정을 추가한다.
  - (b) 그룹 기준 구성원 판정과 소멸 확인을 넣는다.
  - (c) hard를 넘으면 즉시 SIGKILL을 보낸다.
  - (d) 표본 간격을 약 0.1–0.15 s로 줄인다.
  - (e) 진짜 저장공간 hard 상한이 필요하면 할당량이 있는 전용 APFS 볼륨을 쓴다(관리자 작업·인프라 변경).
- 운영 guard 값과 구현은 바꾸지 않았다.

**`ColorPrimaries#2` 새 관측(RECORD).**
- X2(AppKit 창과 AVPlayerLayer가 같은 항목을 보이는 시험 프로세스)에서 탭 4/4에 `ColorPrimaries#2`가 나타났다. 코드 포인트는 2(H.273 "unspecified")이고, CGColorSpace는 CoreMedia709 그대로다.
- 프레임 0 화소 해시(SD601 b57be520…, SD709 395151c3…)는 표기가 `ITU_R_709_2`였던 E4 탭과 같다.
- 표시 계층이 붙은 프로세스 상태에 따라 달라지는 표기라는 분류를 지지하며, 화소 영향은 없다. 기제는 UNCONFIRMED이다.

**USD576 제한 조사(RECORD).**
- 기존 E4 덤프에서 홀수 열 가장자리(285)를 봤다.
  - 합성기·Preview·writer: 285열이 68로 정확하다.
  - 세션 Export: 285열만 모든 행에서 55–58이다. 55 = 0.75·68 + 0.25·16이다. 284열은 영향이 거의 없고(17), 색차는 128로 같다.
- 해석(가설): AVAssetExportSession 처리 중 2화소 쌍의 홀수 화소에 짝수 이웃이 1/4 섞인다. 짝수 열 가장자리 fixture는 영향이 없다.
- 기제는 UNCONFIRMED이다. 렌더링 정책·허용 오차는 바꾸지 않았다.

### 0.81 Task 252 — Export 안전·색·성능 검증 (2026-12-09)

미커밋, 기준 `f48df85`(Task 251 커밋 B). 무인 실행 승인. **제품 소스 변경 없음**: 새 시험 전용 파일 `Task252ValidationTests.swift` 하나만 추가했고, 후보는 여전히 C3다. 관문은 모두 그대로다(P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, L4 MEASURED_RECORD, 성능 수락 PENDING, CIContext NON_SHARED, Preview correction ACCEPTANCE_PENDING, blackout 원인 UNCONFIRMED, D2 OPEN, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED, 형식 12).

**빌드·실행 이력:** guarded Engine 세션 4회로 빌드 예산(계획 2 + 교정 2)을 모두 썼다.
- E1·E2: 시험 파일 컴파일 오류로 시험 실행 없이 멈췄다.
- E3: 6개 중 G·H가 하네스 결함으로 실패했다. 실행 뒤 검토에서 디코드 도우미 결함(`outputSettings: nil`이 압축 샘플을 돌려줌)을 찾았다. 그래서 E3의 A 기준 비교와 C Split 반복은 0프레임 비교였고 **증거에서 제외(VACUOUS)**했다.
- E4: 6/6 통과. guard 중지는 없었다(최대 컴파일러 681 MiB, 트리 780 MiB, 231초).
- C3 앱 색 자체 검사 재실행 1회(빌드 없음): 203/203.
- 이전 회귀(EditFix·LaneZoom·Transform·계약·Engine Export 묶음)는 의존 변경이 없어 다시 돌리지 않았다.

**결론(사실과 범위):**

| 항목 | 상태 | 근거 |
| --- | --- | --- |
| Export 취소·실패·임시 파일·대상 보호(세션·writer) | AUTOMATICALLY_VERIFIED | 18/18 기대 결과, 대상 없음 18/18, 임시 폴더 정리 12/12, 반복 중단 뒤 정상 Export 120/120 프레임 동일, 확인 없는 기존 대상·원본 대상 거부, 원본 해시 불변 |
| 합성기 요청 장부·해제 | AUTOMATICALLY_VERIFIED | Reader 3회·Player 3회(겹치는 seek 40회로 렌더 중 cancelAll 강제): 미완료 요청 0, 합성기·normalizer·CIContext 해제 |
| A7 드문 취소 | 부분 실행(강제, 블랙박스) | 장부 내부 진단 미사용. provablyEntered·재진입 경로를 개별 관측하지 않아 닫지 않는다 |
| E2 Split 대조 | 재현 안 됨 | 같은 계획 6회 + Split 2회, 모두 120프레임 동일. 과거 E2 FAIL은 중간 구현(Task 251 impl b)의 기록으로 보존한다 |
| E2 컷 프레임 0 | 재현 안 됨 | Preview 탐침 5회 모두 실패 0, 프레임 0 = id5A#15. 과거 실패는 PreviewProbe가 구조용 composition을 쓰던 시기의 불일치였다. A-010(기본 경로)은 별개로 OPEN |
| ColorPrimaries#2 | RECORD(비결정적 진단 표기) | Engine 탭 0/48(세 탭 형식, 반복, 역순 모두 `ITU_R_709_2` 코드 1 + CoreMedia709 공간), C3 앱 재실행 0/8(이전 4/8). 화소·합성기 출력·Export 태그는 영향 없음. 정책 위반 아님. 프레임워크 기제는 미확인 |
| 독립 색 충실도 | RECORD | gen251 독립 기준. 원본 디코드 0.00, 중립 0.00(SD709F 1.00), 색 패치는 모든 단계(합성기·Preview 탭·두 Export)에서 1.961 모델에 가장 가깝다: SMPTE-C 0.55, EBU 0.43, 709 원본 0.45–0.47, SD709F 1.08. 중복 변환 없음, 색 경계 폭 유지 |
| 가장자리 | RECORD | 7개 fixture는 바깥 열·행이 안쪽과 같다. USD576(그림 가장자리가 홀수 열 285): 합성기·writer 68, 세션 Export 디코드 55(1열). 세션 인코더의 경계 연화로 기록했고 합성기 결함 아님 |
| 성능·메모리 | RECORD | 아래 |
| 해상도 범위 | RECORD | 제품은 FHD 전용이고 1920×1080 밖은 기본 합성기로 대체되지만 현재 제품에서는 도달할 수 없다. 4K Core Image 단독 탐침 렌더 중앙값 2.15 ms |
| G4 guard 불일치 | 확인(읽기 전용) | README의 hard 중지(2 GiB·3 GiB·40 GiB)를 따로 강제하는 장치가 없고, 0.5초 표본 조기 중지만 있다. guard는 바꾸지 않았다 |

**성능(같은 계획·같은 하네스, 렌더링 composition만 다름, RECORD):**
- 오프라인 전체 읽기: 단일 레이어는 제품이 1.8–1.9배 느리다(120프레임 0.10초 대 0.055초). 레이어 3개(자막 포함 여부 무관)와 확대+겹침에서는 제품이 0.36–0.53배로 더 빠르다.
- Export 벽시계 시간은 모든 경우 0.02초 이내로 같다(인코더가 병목).
- 합성기 렌더 평균은 프레임당 0.97–1.70 ms다.
- seek 중앙값은 제품 4.7–12.2 ms, 기본 5.5–15.1 ms다.
- 최대 footprint는 390 MiB 이하이고, 6회 반복 Export·취소에서 단조 증가가 없다.
- 이전의 1.3–3.1배는 단일 원본 오프라인 읽기 비율이다(기본 경로가 거의 그대로 통과시키기 때문).
- 실시간 재생 중 늦은·버린 프레임은 NOT_RUN이고, GPU는 측정하지 않았다.

**D2 근거(D2 OPEN):**
- 전달 함수 가정은 원색 변환이 있는 원본(SMPTE-C·EBU)의 색 패치에만 영향을 준다(모델 간 최대 9.75 코드). 중립과 709 원본에는 영향이 없다.
- 구현된 Apple 영상 관례(CoreMedia709/HDTV ≈1.961)는 측정값과 맞고, 시스템 표시(AVPlayerLayer·QuickTime)와도 맞는다.
- 후보 A(현행 유지)·B(BT.709 역 OETF)·C(BT.1886 2.4)·D(2.2)의 결정 표는 Task 252 보고에 있다.
- **제안:** A를 정책으로 확정하되 "공식 BT.709 OETF가 아님"을 명시한다. 소유자 결정 대기.

**P1 성능 수락 기준(제안, 미승인):**
1. FHD 레이어 3개 이하에서 합성기 렌더 평균 ≤ 4 ms/프레임, p95 ≤ 8 ms.
2. 같은 계획의 Export 벽시계 시간 ≤ 기본 경로 × 1.10.
3. 정지 상태 seek → 새 버퍼 p95 ≤ 50 ms.
4. 6회 Export·취소 반복 뒤 footprint 증가 ≤ 50 MiB.
5. 소유자 긴 영상 1× 재생에서 늦은 프레임 측정(별도 계측 필요).

**소유자 수동(준비 완료, NOT_RUN):** M1 표기 없는 SD Preview·두 Export, M2 SD601·SD709 외장→내장→외장, M3 실제 영상 두 개+작은 겹침+자막(10–15초). 안내와 격리 사본은 `Results/ExportValidation-T252-M/`에 있다.

증거: `Results/ExportValidation-T252-ER/NOTE-T252-results.txt`(시도 기록 `NOTE-T252-attempts.txt`, 분석 `analyze252.py`·`fidelity-E4.json`), 세션 `ExportValidation-T252-E1…E4`, 앱 `ExportValidation-T252-R/color-t252a`.

### 0.80 Task 251 — 제품 합성기 연결, Preview 표시 밝기 진단(S1)과 렌더 색 공간 첨부 교정(S2) (2026-12-09)

미커밋, 기준 `ae3491a`. 상태 구분: 진단 성공(S1)·자동 검증 통과(C3)는 기록됐고, **교정 후보 C3의 소유자 Preview 수락은 대기**다. D2 OPEN, 관문(P2·E4-d·R-51/D-052·공개 Spectrum Export) 불변.

- **증상(소유자, 캡처 RGB):** QuickTime 원본·Export 배경 69–70·회색 139, C2 제품 Preview 50·120(두 모니터). 지수 1.961 → sRGB 모델이 69.1/138.1, 2.4(BT.1886) → sRGB가 49.9/119.9로 맞았다(모델 일치, 인과 아님).
- **S1 진단 빌드 D1(DEBUG 전용 `PresentationDiagnosticT251.swift`):** 같은 계획·프레임 15에서 N0 원본·A 기본 합성기·B 제품·B′ 복제·C(A의 추가 색 첨부)·C′(렌더 공간 `CGColorSpace` 첨부)·D(BGRA). 버퍼 측정: 화소값·420v·세 태그는 A와 B가 같고, **N0·A에는 `CGColorSpace` 첨부(HDTV/Composite NTSC, γ1.9609)가 있고 B·B′에는 없다.** 소유자 스크린숏(14.38.38 XDR, 14.38.52 G52A, 리뷰어 11×11 중앙값): N0·A·C′는 네 조합 모두 69–70/139, B·B′·D는 50/120, C는 공간이 복사된 SD709만 회복(SD601은 A의 공간이 렌더 공간과 달라 복사하지 않음 → 50/120). **결론(통제 실험):** 같은 화소·형식·태그에서 렌더 색 공간 첨부의 유무가 AVPlayerLayer 표시 곡선을 바꾼다. 형식 변경(D)은 회복시키지 않는다. 시스템 내부 구현은 공개 API로 관찰하지 않았다.
- **S2 교정(소유자 승인):** `ProductFrameCompositor.compose`에서 `normalizer.render` 직후 출력 버퍼마다 `kCVImageBufferCGColorSpaceKey = normalizer.destinationSpace`(실제 렌더 공간 kCGColorSpaceCoreMedia709 "HDTV", ICC `a1096ca4`)를 설정. 화소·420v·BT.709 태그·video range·Export 설정 불변, 매 프레임 설정(재사용 버퍼도 같은 값). 임의 감마·밝기 보정 아님.
- **C3 자동 검증:** 빌드 1회(가드 이내, 새 경고 0, 앱 `5f6459c1…`). color 203/203, contract 69/69, Transform 11/11, LaneZoom 28/28, EditFix 30/30(창 key·active true에서 B 입력 사례 통과 — 이전 C2 27/30의 3 FAIL은 창 비활성 상태 기록으로 보존). 진단 재실행: B 버퍼에 HDTV `CGColorSpace` 첨부, 화소값 불변, B′(교정 전 복제)는 첨부 없음. **Export 22개 파일 디코드 화소가 C2와 비트 단위로 같고** 컨테이너·비트스트림 1/1/1. 렌더 평균 1.20 → 1.21 ms.
- **열린 기록:** 색 묶음의 Preview 탭(420v 요청 AVPlayerItemVideoOutput)에서 8개 중 4개 fixture의 ColorPrimaries 첨부가 `ColorPrimaries#2`로 표시됨(C2에서는 모두 ITU_R_709_2). 화소값은 같고 Export에는 나타나지 않는다. 원인 미확인 RECORD.
- **C3 소유자 스크린숏 확인(2026-12-09):** 14:54:43·14:55:03(SD601 원본·Preview·Export), 14:55:19·14:55:28(SD709 원본·Preview), 리뷰어 11×11 중앙값: 모두 배경 69–70·회색 139, 중립 회색 차이 0(캡처 RGB, 물리 휘도 아님). **소유자 결정: C3 Preview 밝기 교정 수락 — 검증한 스크린숏 범위(중립 회색, SD601/SD709, 사용한 두 모니터, 앱 `5f6459c1…`) 안.** 진단 성공(S1)·자동 통과(C3)·소유자 화면 수락을 구분해 기록하며, 색 패치 충실도 판정이 아니다(D2 OPEN). C2 시각 FAIL 기록은 역사로 보존한다.
- **C3 M1(2026-12-09):** 소유자 스크린숏 11장 모두 중립 회색 차이 0, SD601 session·writer·SD709·태그 없는 HD PASS, 태그 없는 SD는 원본 대 Preview 시각 PASS(소유자 Export 없음 → NOT_TESTED), Preview 끌기 PASS. 소유자 session Export 3개는 자동 Export와 디코드 비트 동일, writer는 자막 띠 밖 동일, 모두 1/1/1. **M1 수락(검증한 시각·조작 범위).**
- **C3 M2(2026-12-09):** 실제 세로 영상 100·225·300·600 % Export 4개, 형식·길이·태그 정상, 표본 가장자리 16개 어두운 테두리 없음(비 ≥ 0.980), 오디오는 인코더 수준 차이(정확 동일 주장 안 함), 원본 무결성 에이전트 미확인. **제한된 시각·표본 가장자리 PASS.**
- **C3 M3(2026-12-09, 소유자 관찰):** G52A·XDR, QuickTime 기준. 여러 영상 겹침·층 순서, 축소 클립 크기·위치·가장자리, 두 영상 색·밝기, 자막 위치·크기·모양·시작/끝, 소리·영상 동기, 끝 프레임, Preview/Export 시각 일치 **9/9 PASS → 소유자 검증 범위 안 수락.** 두 번째 원본의 이름·속성은 제공되지 않았다. **에이전트 파일 확인(독립):** `C3-M3.mp4`(`f163ffe3…`)는 영상 스트림 하나(1920×1080 H.264, 515프레임, 17.167 s, 1/1/1·video range)이고 **오디오 트랙이 없으며**, 가운데 세로 층 하나만 있고(검은 화면에서 시작하는 페이드 인) 축소된 두 번째 층과 자막은 찾지 못했다. 끝 프레임은 정상 화면이다. 요청하지 않은 `C3-M4.mp4`(`92749313…`, 308 s, AAC 48 kHz 스테레오 + 9240프레임, 1/1/1)는 M2 영상 위에 축소된 16:9 층이 28.0–44.5 s에 보인다(2 fps 검사). 자동 흰 화소 검사로 자막 후보는 찾지 못했다(검사 한계상 배제는 아님). 따라서 M3 항목 1–3·5–7은 `C3-M3.mp4` 파일로는 독립 확인되지 않는다. 정확한 기하·자막 시각·원본 충실도는 기준이 없어 주장하지 않는다. **소유자 정정(2026-12-09, 원래 9/9 제출은 보존):** 실제 M3 결과물은 `C3-M4.mp4`(`92749313…`, 308 s, 9240프레임, AAC 48 kHz 스테레오, 1/1/1, 축소 층 28.0–44.5 s)이며 자막은 넣지 않았다(의도 없음, 자막 누락 결함 아님). **정정 결과: 01–04 PASS, 05–06(자막) NOT_TESTED, 07–09 PASS → 7 PASS·0 FAIL·2 NOT_TESTED, 이 범위 안 수락.** 여러 영상 + 자막 통합 수동 검증은 남은 의무다.
- **종료 정리(2026-12-09):** 빌드 이력(모두 가드 이내 GATE OK): B1 `1539ceb9…`(계획 1), B2 `f807d80a…`(계획 2, 제품 합성기), C1 `ad7d0de7…`(교정 1, 자체 검사 사전 키 중복), C2 `e30c72a8…`(교정 2, 렌더링 composition 709 출력 선언), D1 `1095a35d…`(S1 DEBUG 진단), C3 `5f6459c1…`(S2). Engine: E1 컴파일 실패(예사 결함 수정), E2 42개 중 3개 시험 5단언 실패(과거 표기 없는 SD 기본 합성기 Y 14·Cb 8, 구조용 composition 프로브 프레임 0 = A-010 증상, Split 동일성 대조군), E3 시험 대상 컴파일 실패, E4 14/14, E5 94(건너뜀 11) 실패 0, E6 64(건너뜀 11) 실패 0, E7 진단 1/1. 앱: color a1(자체 검사 중단) → a2 170 → b2a1 185 → c2a2 203 → c3a1 203, contract 69, Transform 11, LaneZoom 28, EditFix b2a1 30 → c2a2 27/30(창 비활성 3 FAIL, 보존) → c3a1 30/30, Shortcut 44·TimelineDraw 69·UIPolish 572(b2a1).
- **가장자리·표기 없는 SD 결과(개별):** 제품 경로 2999(6×)·2519(2.25×)·1499(3×) DEFECT_ABSENT(E2·E6 `CompositionEdgeCoverageTests` 5/5, 렌더링 composition), 기본 합성기 경로 DEFECT_PRESENT(과거 FAIL 보존). S2B C7·Cp13·x59는 별도 항목으로 남는다. 표기 없는 SD `T251-USD`(640×480): 진짜 무표기 확인, 추정 SMPTE-C/709/601, 단계값 RECORD — Preview·사전 인코딩 감마 1.961 원색 참조 대비 최대 0.54, 디코드 1.50(다른 모델 4.46–20.95). `T251-USD576`(720×576): 추정 EBU 3213, 0.43/1.12. 두 Export 경로 1/1/1. 과거 `ExperimentalCompositorEdgeModeTests.testUntaggedSDColorMatchesDefaultCompositor` FAIL(Y 14·Cb 8, 기본 합성기 비교)은 값 그대로 보존. 소유자 표기 없는 SD Export NOT_TESTED. 승인된 허용 오차가 없으므로 RECORD이며 색 충실도 판정이 아니다.
- **성능(RECORD, 기준 없음):** C3 30프레임 전체 읽기 제품 합성기 대 기본 합성기(같은 실행): SD601 0.056/0.040 s(1.4×), SD709 0.050/0.016(3.1×), HD709 0.050/0.017(2.9×), SD601m 0.051/0.037(1.4×), SD709F 0.046/0.015(3.1×), UHD 0.045/0.017(2.6×), USD 0.056/0.040(1.4×), USD576 0.052/0.041(1.3×). 제품 렌더 평균 1.21 ms/프레임(C2 1.20). 짧은 Export 0.155–0.205 s. 앱 묶음 경과 시간 T250(기본 합성기) 대 C3: contract 12.3/11.1 s, Transform 9.9/9.9, LaneZoom 22.8/22.8, EditFix 45.8/45.8. 실제 영상 308 s Export 4개는 각각 약 1분(파일 시각 기준, 같은 조건의 기본 합성기 비교 없음). **성능 수락 PENDING.**
- **남은 수락 의무:** ~~소유자의 C3 Preview 대 QuickTime 원본·Export 비교~~(위에서 수락), ~~M1~~(수락), ~~M2~~(제한 PASS), ~~M3~~(정정 7 PASS·2 NOT_TESTED 수락). **Task 251 종료(소유자 승인, 검증 범위 안).** 열림: 여러 영상 + 자막 통합 수동 검증, 1080p가 아닌 크기·4K 합성기 범위, E2 간헐 실패, 독립 색 충실도, D2, `ColorPrimaries#2`, Engine 취소·생명주기 재시험(C3 소스로), P1 성능 수락, P2 안전·진단, 색 패치 충실도, 표기 없는 SD 소유자 Export, 모니터 왕복 시험 NOT_RUN, 원래 blackout 원인 UNCONFIRMED, R-51/D-052. 결정 [D-063~D-065](DECISIONS.md#110-sdr-export-색-정책과-제품-합성기-소유자-결정-2026-12-09). 커밋은 최종 보고 소유자 검토 뒤. 색 패치 충실도는 D2와 함께 열림. Engine 단위 시험(취소·생명주기 포함)은 이번 빌드 예산에서 다시 실행하지 않았다(바뀐 코드는 첨부 한 줄, 장부 경로 불변).
- 증거: `Results/ExportColor-T251-D1/`(S1), `Results/ExportColor-T251-C3/`(빌드·진단·M), `Results/ExportColor-T251-R/*-c3a1/`.

### 0.79 Task 250 — Export 통합 기반: 처리 경로 감사, 공유 composition 계약, 원본 충실도 단계 진단 (2026-12-09)

소유자 승인 2026-12-08 KST. 기준 `feature/export-integration` @ `282f799`(Task 249 소스 `753f8f5`). 앱 계층 DEBUG 자체 검사와 타임라인 그리기 도우미만 바꿨다. **Engine·렌더러·Export·저장 형식(format 12)·제품 관문은 바꾸지 않았다.** 제품 관문 상태는 그대로다(P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, L4 MEASURED_RECORD·성능 수락 PENDING, CIContext NON_SHARED, Preview 교정 ACCEPTANCE_PENDING, 원래 blackout 원인 UNCONFIRMED, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED).

**A. 처리 경로 감사(소스 참조로 확인, 출력 유사성으로 추론하지 않음).** 제품(Release·DEBUG 플래그 꺼짐) Preview와 Export는 모두 `CompositionPlanner.plan`(Engine `CompositionPlanner.swift`)이 만든 같은 종류의 계획(AVComposition·기본 AVVideoComposition·AVAudioMix)을 쓰고, 둘 다 AVFoundation 기본 합성기로 그린다. 그 뒤로 갈라진다: Preview는 `AVPlayerLayer`(+ 자막·Spectrum CALayer), Export는 자막이 없으면 `AVAssetExportSession`(`AVAssetExportPreset1920x1080`, `ExportService.encodeWithSession`), 자막이 있으면 `SubtitleExporter`(리더 420v·709 선언 → 4:2:0 자막 합성 → AVAssetWriter H.264 High 10 Mb/s). 제품 경로에는 CIContext가 없다. P1 공유 프레임 Preview(`SharedFramePreview`)·`SourceNormalizedComposition`·`SourceColorNormalizer`·`ExperimentalCompositor`는 DEBUG 전용이다(`ProjectStore.productionPreviewP1Enabled`는 `#if DEBUG` 안, `-OTFProductionPreviewP1`). 정지 이미지 경로는 `DEBUG && OTF_IMAGE_IMPORT` + `-OTFEnableImageImport`에서만 켜진다.

| 단계 | Preview | Export | 분류 |
| --- | --- | --- | --- |
| 스냅샷·계획 | `timelineChanged` → `CompositionPlanner.plan`(누락 원본 제외 스냅샷) | `beginExport` → 같은 함수 재계획(누락 원본이 있으면 내보내기 차단) | SHARED(계획 함수) · 이번 C1–C5로 의미 일치 확인 |
| 렌더 동등 편집(Split 등) | 설치된 항목 유지(`previewKeepsItem`, `Timeline.renderEquivalent`) | 항상 새 계획 | SEMANTICALLY_EQUIVALENT · C2로 확인 |
| composition 트랙·빈 곳·끝 | 계획의 트랙·검정 빈 곳 지시 | 같음 | SHARED · C1 확인 |
| 영상 디코드·합성 | AVPlayer 기본 합성기 | 세션 또는 리더(기본 합성기) | SEMANTICALLY_EQUIVALENT · SD 패치 내부 0 차이 확인(B) |
| 편집 중 덮개(cover) | `AVAssetImageGenerator` + CALayer | 없음 | DIVERGENT(편집 중 표시 전용) |
| 정지 이미지 | `InternalImagePreview` Metal | 같은 계획 → 쓰기 경로 | DEBUG_ONLY |
| 프레임·시각 대응 | 계획에 고정된 원본 시각, 정확한 탐색 | 세션 1/30 또는 PTS ≤ k/30 | SHARED(매핑) · 프레임 번호 비트로 확인(B) |
| 변환·레이어 순서 | 계획의 레이어 지시 | 같음 | SHARED · C3 확인. 불투명도·알파는 계획에 없다 |
| 색 메타데이터·변환 | 계획은 색 속성을 정하지 않음, 표시 색 관리 | 세션 프리셋 / 리더 709 선언·버퍼 709 재태그 | **DIVERGENT** · 601 원본 결함 확인(B) |
| 오디오 믹스·음량 경사 | `item.audioMix = plan.audioMix` | `session.audioMix` / 리더 믹스 | SHARED · C4 확인 |
| Spectrum | 재생 시각 기반 CALayer | 공개 경로 차단(`ExportService` 거부), DEBUG 경로만 | DEBUG_ONLY(Export) |
| 자막 | 같은 래스터(`SubtitleRenderer`)를 CALayer로 | 같은 래스터를 4:2:0 YCbCr로 직접 합성 | DIVERGENT(합성·색 계산) · 자막 목록은 C5로 일치 |
| 인코딩·출력 | 표시(`.resizeAspect`) | 세션(비트율 프리셋 결정) / 쓰기(10 Mb/s) | DIVERGENT(의도된 출력 차이, 두 Export 경로도 서로 다름) |
| 취소·실패·수명 | 세대 카운터·항목 교체 | 작업 취소·쓰기 취소·임시 정리·검증 후 승격 | DIVERGENT(필요한 차이) |

감사에서 본 오래된 주석(Engine, 이번에 고치지 않음): `OperationalProjectAdapter` 머리말 "Never called by normal app open/save"(실제로는 열기·재연결에 쓰임), `SourceColorNormalizer` "NOT CONNECTED"(DEBUG P1에서 쓰임).

**B-1. 공유 composition 계약(최소, 자동 검사로 구현).** Preview와 Export가 같은 편집 프로젝트를 나타낸다는 것은 다음이 같다는 뜻으로 정한다(의미 요구). 표시 색 관리·자막 합성 방식·인코더 설정·편집 중 덮개는 정당한 표현 차이로 두되, 의도한 구성이나 편집 시각을 바꾸면 안 된다.

1. 스냅샷 동일성: Preview에 설치된 항목의 asset이 설치된 계획의 composition이다(`installedIsCurrentPlan`).
2. 길이·캔버스: 프레임 수, composition 길이, renderSize 1920×1080, frameDuration 1/30, 영상·소리 유무.
3. 프레임 k마다 보이는 레이어 묶음(위부터): 원본 파일, 원본 시각, 변환, 불투명도. 빈 곳은 레이어 없음.
4. 프레임 k마다 들리는 소리 구간: 원본 파일, 원본 시각, 음량(경사 보간).
5. 자막 목록(계획에 실린 항목).
6. 트랙 번호는 비교하지 않는다(계획마다 따로 매김).

구현: `app/OnTheFrame/ExportContractSelfTest.swift`(DEBUG, `-OTFExportContractTest`). 설치된 Preview 항목(asset·videoComposition·audioMix)과 `beginExport`와 같은 호출로 만든 Export 계획을 프레임별로 풀어 비교한다. 장면: C1 빈 곳·끝, C2 렌더 동등 Split(항목 유지)·Undo·Redo, C3 레이어·Transform, C4 클립 음량·페이드, C5 자막. 한계: 계획 의미 계약이다. 화소 증거가 아니며 표시 색 관리, 자막 합성, Spectrum 그리기, 정지 이미지, 누락 원본, P1(DEBUG) 경로는 덮지 않는다.

**B-2. 원본 충실도 단계 진단(RECORD, R-51 판정 아님).** 독립 기준은 task 117 I_PCM 고정 영상 SD709.mp4(`5f82fe02…`, colr 1/1/1)·SD601.mp4(`af41d4d7…`, colr 6/1/6)와 생성기 코드표(같은 RGB 색을 각 행렬로 부호화한 8비트 video range 값)다. 단계: 1 원본 디코드 → 2 Preview 항목 비디오 출력(표시 전) → 3 인코딩 전 Export 프레임(자막 경로 리더 설정) → 4a 세션 Export 디코드 → 4b 쓰기 경로 Export 디코드. 패치 9개 내부 평균(가장자리 30% 제외), 프레임 0·15·29. 출력 색 태그는 기존 독립 판독기 `colrprobe.py`로 읽었다.

| 원본 | 1 원본 | 2 Preview | 3 인코딩 전 | 4a 세션 | 4b 쓰기 | 출력 태그 |
| --- | --- | --- | --- | --- | --- | --- |
| SD709 | 자기 코드 0 | 0 | 0 | ≤1 | ≤1 | 1/1/1 |
| SD601 | 자기 코드 0 | 0 | 0 | ≤1 | ≤1 | **1/1/1(709)** |
| SD601 코드값 대 의도한 색의 709 코드(참고) | 21 | 21 | 21 | 21 | 21 | — |

- 참고 행: 1–3단계 버퍼는 601 코드값을 그대로 담으며 그 자체로는 결함이 아니다(버퍼 태그에 따라 해석된다). 결함은 출력 태그가 709인 4a·4b에서 생긴다.
- **확인한 결함(독립 증거):** SD601 원본(601 태그)의 코드값이 모든 단계를 바뀌지 않고 지나가, 두 제품 Export 경로 모두 **709로 태그된 파일에 601 코드값**을 쓴다. 의도한 색과의 차이는 패치 내부 최대 21 코드값(패치 12·15; 회색 패치 0·5·10은 0)이다. §42에 "알려진 제품 문제"로 적힌 동작을 독립 기준으로 처음 수치화한 것이다. 고치려면 Export 색 처리 정책(601 → 709 변환, 또는 원래 태그 유지)을 정해야 하며 이는 기존 색 결정(D-041 등)에 걸린 소유자 결정이다. 이번에 고치지 않았다.
- SD709 원본은 패치 내부에서 단계마다 0(인코딩 뒤 ≤1)이다. 가장자리 동작(알려진 확대 가장자리 실패 3개)은 이 측정에 들어가지 않는다.
- 시각: 원본 ID와 원본 프레임 번호 비트를 모든 단계·두 원본·세 프레임에서 정확히 다시 읽었다(PASS).
- Preview 대 인코딩 전(같은 1920×1080, 전체 화면 4화소 간격): SD709 dY 0·dC 0, SD601 dY 0·dC 8(RECORD; 패치 내부는 0).
- Preview 출력 버퍼가 화면에서 어떤 행렬로 표시되는지는 확인하지 않았다(UNVERIFIED). 같은 코드값이라도 Preview 표시는 601로 해석될 수 있어, 화면 Preview와 Export 파일의 색이 다를 가능성이 있다.

**C. E4-d와 공개 Spectrum Export 차단 조건(문서 재고, 이번에 해제하지 않음).**

| 조건 | 현재 상태 | 근거 | 필요한 일 | 수락 기준(제안) |
| --- | --- | --- | --- | --- |
| 확대 가장자리 결함 3개(6×·2.25×·3×, inside 2999/2519/1499) | 실패, 제품 결함 | §0.35 D, §0.39, T246 E7/E8 | 기본 합성기 경로의 가장자리 처리 수정(실험 합성기 제품 통합은 NO-GO) | 해당 Engine 시험 통과, Export 기준 프레임 균일 |
| 표기 없는 SD 색(Y 14·Cb 8) | 실패, 계약이 D-041로 대체됐을 가능성 | §0.35, §0.38 | 독립 기준과 D-041/D6 검토 → 소유자 결정 | 결정된 계약의 독립 기준 대조 |
| 601 원본 Export 태그·코드 불일치 | **이번에 독립 측정으로 확인** | 위 B-2 | Export 색 정책 결정 후 구현 | B-2 진단의 SD601 4a·4b가 의도한 709 코드에 승인 허용치 안 |
| S2B C7 기하(x=240 경계)·Cp13 색 잔차·x59 | 원인 미확정 | HANDOFF 134–140 | 기하 계약 결정 O-C7-1~16 | 재검증 |
| D2 조건부·D6 최종 OPEN·D3 실제 overlay | 미검증 | D-045·D-046·D-047 | 외부 재생기·출력 메타데이터 확인 | 결정별 |
| F1(재생 시작 요청 누락 4회) | 열림 | DECISIONS F1 | 원인 조사 | 재현 0 |
| FullPreviewParity G4(CAL-B/RES-B)·G5 | INCONCLUSIVE·차단 | 2026-11-26 | v3 통합 | G4·G5 판정 |
| Spectrum Export 공개 경로 | 코드 차단(`ExportService` 거부, `spectrumExportBlockReason`) | §4 | P5 parity·소유자 수락 | 별도 승인 |

**D. R-51 독립 검증 설계(제안, 미승인 허용치).** Preview = Export는 원본 보존의 증거가 아니다. 단계마다 독립 기대값을 쓴다: 원본 → 가져오기·해석(독립 디코드 대 생성기 코드표) → Preview(항목 출력 + 별도 화면 캡처) → 인코딩 전 Export 프레임 → 디코드한 최종 파일 + 출력 태그(colrprobe). 이번 진단(B-2)이 SD709·SD601·패치 내부·시각을 덮는다. 남은 범주와 필요한 것:

| 범주(task 195 승인 8개 중) | 상태 | 필요한 것 |
| --- | --- | --- |
| SD709 | 패치 내부·시각 측정(RECORD) | 가장자리·화면 표시, 허용치 승인 |
| SD601 | **결함 확인** | Export 색 정책 결정·수정 |
| 표기 없는 SD·HD | 고정 영상 없음 | 같은 생성기로 colr 없는 I_PCM 생성(별도 승인) |
| 09 흑백 실제 영상 | 독립 기준 없음 | 기준 방식 결정 |
| sRGB·Display P3 JPEG, 알파 PNG | 이미지 경로 DEBUG 전용 | 이미지 경로 제품화 뒤 |
| 공통: 프레임 경계·의도된 검정 | 빈 곳·끝 계약(C1)과 시각 비트만 | 경계 프레임 화소 측정 |
| 공통: 변환·캔버스 기하 | 계획 계약(C3)만 | 가장자리 결함 해결 뒤 화소 측정 |
| 공통: 자막·Spectrum·오디오 시각 | 자막 목록(C5)·음량 경사(C4)만, Spectrum Export 차단 | 디코드 출력에서 자막 위치·소리 정렬 측정 |

손실 코덱 차이를 정확한 화소 일치로 다루지 않고, 기존 임계(예: 표기 없는 SD 계약 2, 대응 ±16)를 바꾸지 않는다. 허용치는 소유자 승인 전까지 RECORD다.

**E. P2 의무별 상태(이번 감사·실행 기준).**

| 의무 | 상태 | 근거·남은 것 |
| --- | --- | --- |
| A7 드문 취소·실패 | OPEN_VERIFICATION | 결정적 장부 시험만 있음. 강제 재현 하네스는 별도 승인 필요(§0.42·§0.43) |
| A14 Reader 시간 범위 | DEFERRED_BY_APPROVAL | task 195에서 조사 종료, 한계로 기록 |
| A-010 프레임 0 불일치 | OPEN_VERIFICATION | 원인 미확정, `-OTFLayerDiag` 실행 경로 선택은 별도 승인 |
| 자원 소유·해제(A9) | DEFERRED_BY_APPROVAL | v1.0 메모리 누수·긴 길이 안정성 점검으로 이월(면제 아님) |
| CIContext 수명 | OPEN_VERIFICATION | 이번 감사: 제품 Preview·Export 경로에 CIContext 없음(DEBUG P1·실험 경로만, 인스턴스별). NON_SHARED 유지, 해제는 미검증 |
| G4 자원 guard 강제 불일치 | BLOCKED | 강제 방식과 문구 정정 중 소유자 선택 필요. 이번 빌드·실행도 같은 관측형 sampler를 썼다 |
| G4 프레임 검증 묶음(CoverContinuity) | CLOSED_WITH_EVIDENCE | T244-03 19/19(413 검사) — 자원 guard 감사와 별개 |
| 기존 화소·색 실패 4개 | OPEN_IMPLEMENTATION(가장자리 3) / BLOCKED(표기 없는 SD, 소유자 결정) | 위 C |
| L4 성능 | OPEN_VERIFICATION | MEASURED_RECORD, 수치 기준 없음, 수락 PENDING |

P2는 감사만으로 완료로 표시하지 않는다(INCOMPLETE 유지). 이번에 P2 의존 코드는 바뀌지 않아 Engine 전체 회귀를 다시 돌리지 않았다.

**F. R-57/D-062 파형 회귀.** LaneZoom 시험 계약을 승인 정책으로 바꿨다: 이전 단일 검사 `waveform.readableAtMinimum`(최소 배율에서 24 pt)을 `waveform.compactMinimum15`(35 pt 레인, 이름 줄 20 pt, 파형 영역 15 pt), `waveform.nameStripSeparate`(35–43 pt와 최대에서 이름 줄 분리), `waveform.normalHeight24`(44 pt 이상 모두 24 pt, 첫 44 pt 단계 그리기 확인)로 대체했다. 그리기와 시험이 같은 규칙을 쓰도록 `TimelineNSView.waveformNameStrip(clipHeight:)`을 만들었다(동작 불변). 결과: B1 28/28, C1 28/28(다른 단언·허용 오차 불변). **R-57 자동 검증 통과.** Task 249 B4의 `waveform.readableAtMinimum` FAIL(이전 계약)은 역사 기록으로 그대로 둔다.

**G. 빌드·실행(증거 `Results/ExportFoundation-T250-*`).**
- B1(계획 1/2): 성공, 새 경고 0, 컴파일러 최대 1248.5 MiB, 실행 파일 `9b3c43ae…`. contract-a1: 계약 C1–C5 36/36 PASS, 충실도 2개 FAIL(시험 도구 결함: 계약 장면이 타임라인을 바꾸면 store의 미디어 목록이 그 타임라인 기준으로 바뀌어 미리 가져온 SD 원본을 찾지 못함). lanezoom-a1 28/28.
- C1(교정 1/2): 원본을 계약 장면 전에 잡도록 시험만 고침. 성공, 새 경고 0, 컴파일러 최대 1245.9 MiB, 실행 파일 `12e107a9…`. 실패 0: contract-a2 62/62, lanezoom-a2 28/28, TimelineDraw 69, UIPolish 572, EditFix 30, Transform 11, Shortcut 44. 모두 guard 중지 없음, 충돌 0, fixture 불변.
- 남은 예산: 계획 1, 교정 1. 실행 시도: contract·LaneZoom 각 2/2, 나머지 1/2.
- 소유자 수동 시험: 필요 없음(제품 UI 동작 변경 없음).
- manifest `Results/ExportFoundation-T250-R/manifest-T250-final.sha256` 196항목 일치(`61f67661…`). 관리 저장공간 17.09 GiB(기준 16.19 GiB, +0.90 GiB).

**H. 다음 통합 묶음(제안).** 실제 남은 의존성 순서: (1) **Export 색 정책 소유자 결정**: 601 태그 원본을 709로 변환할지, 원래 태그를 유지할지. 표기 없는 SD 계약(D-041)도 함께 정한다. (2) 결정된 정책을 두 Export 경로에 구현하고, 이번 단계 진단을 수락 시험으로 확장한다(표기 없는 SD·HD I_PCM 고정 영상 생성 포함). (3) 기본 합성기 경로의 확대 가장자리 결함 3개 수정. (4) 화면 표시 Preview 색 확인(소유자 수동·캡처). E4-d·공개 Spectrum Export는 이 뒤 P5 parity와 별도 승인의 일이다.

### 0.78 Task 249 — UI·편집 워크플로 다듬기, 자동 검증 통과, 소유자 수동 대기 (2026-12-08)

소유자 승인(2026-12-08 KST)한 통합 묶음이다. 앱 계층만 바꿨다. Engine·composition 계획·렌더러·오디오 처리·Export 코드는 바꾸지 않았고, 저장 형식(format 12)과 새 렌더링 값도 없다. 상태 표기: IMPLEMENTED = 코드 반영, VERIFIED = 아래 자동 검사 통과(물리 화면 정확성은 소유자 확인 전까지 주장하지 않음).

| 항목 | 구현 | 자동 검증 | 상태 |
| --- | --- | --- | --- |
| UI-01 기본 비율 | `EditorLayout.defaultUpper` 0.7 → **0.65**(위 65%·타임라인 35%, 툴바 제외 편집기 내용 높이 기준). 저장된 유효 비율은 덮어쓰지 않는다. 이전 기본값 0.7로 저장만 된 값도 "기본"으로 보아 자동 타임라인 높이를 그대로 적용한다(`legacyDefaultUpper`). 되살릴 때 최소 크기로 맞추는 기존 동작은 그대로다. | Layout first·restore·offscreen 10·6·3 PASS(기대값을 승인된 새 기본으로 갱신), UIPolish ui01 3 PASS | IMPLEMENTED · 자동 VERIFIED · 소유자 대기 |
| UI-02 타임라인 맞춤 | 저장하지 않는 화면 상태 `timelineFit`. 맞춤 배율 = (보이는 폭 − 왼쪽 여백 12 − 끝 여백 12) ÷ 길이(최대 12 pt/프레임, 빈 타임라인은 300프레임으로 본다). 문서 폭 = 보이는 폭이라 가로 스크롤이 없다. 프레임 ↔ x 변환식은 그대로다. 창·나눔선·패널·스크롤 막대 변화(`layout`, clip view 크기 알림)와 길이·편집·Undo/Redo·프로젝트 열기(보기 갱신) 때 다시 맞춘다. 슬라이더는 로그 눈금 0…1이고 왼쪽 끝이 맞춤이다. 손으로 확대하면 맞춤이 꺼지고 그 뒤 편집에도 손 배율을 유지한다. 툴바 단추와 "편집 > 타임라인 맞춤" 메뉴가 있다(새 단축키 없음). 눈금자에 15분·30분·1·2시간 간격과 1시간 이상 h:mm:ss를 추가했다. | UIPolish: 빈·120프레임·5분·1시간·3시간 맞춤, 창 좁힘·복원, 삭제·Undo·Redo, 손 배율 유지, 슬라이더 최소 = 맞춤, 프레임 왕복 변환 모두 PASS. TimelineDraw 69·StickyRuler 19·EditFix 30 PASS | IMPLEMENTED · 자동 VERIFIED · 전체 화면 전환·나눔선 끌기·프로젝트 전환·화면상 정렬은 소유자 대기 |
| UI-03 모든 레인 맞춤 | 조사: 보이는 레인 영역 크기는 clip view 크기 알림으로만 바뀌는 경우가 있는데(가로 스크롤 막대가 생기거나 없어질 때 등), 이 경로에서는 자동 맞춤을 다시 하지 않았다. **가설**이며 실패 사례를 재현하지는 못했다. 수정: 그 알림에서 레인 맞춤과 타임라인 맞춤을 다시 한다. 또 "모든 레인 맞춤"을 고르면 레인이 다 들어갈 때 세로 스크롤을 맨 위로 돌린다. 문서에 놓기 영역이 있어, 아래로 스크롤해 둔 상태면 위 레인이 가려졌다. 최소 읽기 배율(0.7)로도 넘치면 세로 스크롤을 유지하고 레인을 숨기지 않는다. | LaneZoom 26·LaneHeaderClip 23 PASS. UIPolish: 레인 9개(작은 창)에서 스크롤 유지·두 맞춤 동시·머리 정렬 PASS. "모두 들어감 + 맨 위로" 분기는 이 실행의 창 크기에서 실행되지 않았다. | IMPLEMENTED · 부분 자동 검증 · 간헐 실패 원인 미확정 |
| UI-04 재생 헤드 따라가기 | 기본 켬. 툴바 단추와 "재생 > 재생 헤드 따라가기"가 있다. 재생 중 재생 헤드가 보이는 영역 오른쪽 24 pt 안에 들어오거나 왼쪽 밖이면, 가로 스크롤만 옮겨 왼쪽 40 pt에 둔다(쪽 넘김). 재생 헤드·선택·확대는 바꾸지 않는다. 멈춤 규칙: 재생 중 사용자가 가로로 스크롤하면(휠·Shift 휠·트랙패드·스크롤 막대) 또는 손으로 확대하면 그 재생 동안 멈춘다. 다음 재생을 시작하거나 따라가기를 다시 켜면 다시 따라간다. 끌기 중이거나 맞춤 상태에서는 스크롤하지 않는다. 눈금자 스크럽과 클립 끌기는 기존대로 재생을 멈춘다. | UIPolish: 실제 재생에서 스크롤·사용자 스크롤 멈춤·다음 재생 재개·끔 상태 PASS | IMPLEMENTED · 자동 VERIFIED · 소유자 대기 |
| UI-05 프레임 번호 | 타임코드 옆에 `F 번호 / 전체`를 표시한다. 번호 = 타임라인 처음이 0인 재생 헤드 위치(`playhead`)로 타임코드 FF와 같은 격자다. 끝 위치(마지막 프레임 바로 뒤 경계, D-056)에서는 전체 수와 같고 "끝"을 붙인다. 프로젝트 프레임 속도는 `RenderSettings.fps`(현행 모델은 정수 30 fps 고정)를 쓴다. 소수 프레임 속도 프로젝트는 현행 모델에 없어 해당 없음(NOT_APPLICABLE)이다. | UIPolish ui05 PASS(글자 정책만) | IMPLEMENTED · 표시 정책 자동 VERIFIED · 탐색·재생·Undo 중 화면 확인은 소유자 대기 |
| UI-06 숫자 끌기 | 재사용 부품 `InspectorScrubField`(숫자 칸 자체가 끌기 대상, 4 pt 문턱, 세로 우선 이동은 끌기가 아님, Option = 1/10, Shift = 10배, 0.5는 0에서 먼 쪽으로 반올림, 범위 자르기, 같은 값은 기록 안 함). Transform 크기(0.5%/pt)·X·Y(1 px/pt)에 적용했다. 끌기 하나는 기존 프리뷰 변형 끌기 경로(`beginTransformGesture`…`commitGesture`)로 실행 취소 한 단계이고, Esc·창 비활성은 시작 값으로 돌린다. 입력(Return)은 기존과 같다. Spectrum 정수 칸에는 Option 미세 조정(같은 거리에 1/5 단계)만 더했다. | UIPolish: 부품 합성 이벤트(한 묶음·미세·Esc·세로), 변형 한 단계·Undo·취소·같은 값 저장 상태 불변, Spectrum 미세 PASS. 기존 Spectrum 숫자 끌기 묶음 522/522 PASS(이 빌드에 다른 실행 경로가 없어 UIPolish 안에서 실행). Transform 11·Shortcut 44 PASS | IMPLEMENTED · 자동 VERIFIED · 소유자 대기 |
| UI-07 색 선택기 점 | 코드 조사: Spectrum Inside/Outside 색 상자(`SpectrumNativeColorWell`, 기본 모양 72×23)와 자막 색 상자(`CurrentColorWell`, 높이를 옆 칸에 맞춤). 화면을 녹화·캡처하지 않았으므로 재현하지 못했다. 근거가 없어 코드는 바꾸지 않았다. | — | **NOT_RUN(재현 안 됨)** · 미해결로 기록, 소유자 관찰 필요 |

**소유자 M1 결과(2026-12-08): UI-03 FAIL.** 편집기 창 높이를 줄이면 세로 최대 축소에서도 아래 오디오 레인에 닿을 수 없고, 창을 키워야 다시 보인다. 소유자 재시험이 통과할 때까지 UI-03은 FAIL이다. 아래 표의 UI-03 행은 자동 검사 시점의 기록이다. 교정(실제 보이는 레인 영역 기준 높이, 읽을 수 있는 최소 높이 재검토, 다 들어가지 않으면 세로 스크롤로 모든 레인 접근, 창·나눔선 크기 변경 뒤 재계산, 머리·내용 정렬, 타임라인 맞춤 유지, 레인 숨기기 금지)은 소유자 지시에 따라 M2·M3 뒤 남은 빌드 예산 안에서 같은 task 249로 한다.

**소유자 M2 결과(2026-12-08): 6/6 PASS.** 프레임 번호 표시·갱신, 편집·Undo/Redo 뒤 전체 수, 재생 헤드 자동 스크롤, 손 스크롤 우선·재개, 따라가기 단추, 타임라인 맞춤 상태의 재생이 모두 PASS다. **UI-04·UI-05 검증 범위 안 수락**(B3 앱, 시험한 Mac·조건). 소유자는 UI-03 최소 세로 배율 0.7 → 0.55를 승인했다(읽기·편집 접근성이 유지되는 조건). 확인된 UI 결함은 M3 뒤 남은 승인 빌드 1회에 모은다. 모든 레인이 들어가지 않으면 세로 스크롤로 모든 레인에 닿아야 하고, 타임라인 맞춤·따라가기·프레임 번호 동작은 유지한다.

**소유자 M3 결과(2026-12-08): 6/6 PASS.** Transform 숫자 끌기, Option·Shift 조정, Undo/Redo/Esc 취소, 직접 입력·범위 보호, Spectrum 숫자 끌기, 색 선택기 정상 동작이 모두 PASS다. **UI-06 검증 범위 안 수락.** UI-07은 정상 동작을 관찰했고, 과거의 점 흔적은 **NOT_REPRODUCED**다. 점을 고쳤다고 주장하지 않는다(코드 변경 없음). 소유자 지시에 따라 승인된 UI-03 교정을 남은 빌드 1회(계획 2/2)로 진행한다. 교정 범위: 최소 0.55(D-061), 레인 머리 위 세로 스크롤 전달, 크기 변경 뒤 문서 높이 재계산, 작은 창에서 모든 레인 접근, 머리·내용 정렬, 타임라인 맞춤 유지.

**UI-03 교정 빌드 B4(2026-12-08, 계획 빌드 2/2 — task 249 빌드 예산 소진):** 최소 세로 배율 0.55(D-061), 레인 머리 위 휠·트랙패드 스크롤을 레인 스크롤 영역으로 전달, 창·나눔선 크기 변경 뒤 배율이 그대로여도 문서 높이 재계산, 최소 높이의 오디오 클립에서도 이름 줄(20 pt)을 파형과 분리(그리기 기준 `+24` → `+12`, 타임라인 보기 그리기만). 게이트 OK, 새 경고 0, 컴파일러 최대 1238.9 MiB, guard 중지 없음. 실행 파일 `96a9ddab…`. 자동 회귀(B4, 각 1회): UIPolish 572/572(새 7단계 창 높이 재현 — 948·720·640 pt는 여섯 레인이 모두 들어가고, 580·520·483 pt(사용자가 줄일 수 있는 최소)는 실제 휠 이벤트를 레인 머리에 보내 마지막 오디오 레인까지 닿음, 머리·내용 정렬·가로 맞춤 유지), Layout 10+6+3, StickyRuler 19, TimelineDraw 69, LaneHeaderClip 23, Shortcut 44, Transform 11, EditFix 30 모두 실패 0. **LaneZoom 25/26 — `waveform.readableAtMinimum` FAIL**: 이 기존 검사는 최소 오디오 레인에서 이름 줄 아래 파형 영역 24 pt 이상을 요구하는데, 0.55에서 오디오 레인은 35 pt(파형 영역 15 pt)다. D-061과 기존 가독성 기준이 충돌하는 것이며 검사 기대값은 바꾸지 않았다. **소유자 결정 필요**(0.55 유지와 파형 기준 정정, 또는 오디오 레인 최소 높이를 따로 둠 등 — 미결정). LaneZoomSelfTest의 "작은 창" 장면은 0.55에서 640 pt에 여섯 레인이 들어가므로 560 pt로 옮겼다(허용 오차 불변). 관찰: 640 → 580 pt 사이에서 자동 타임라인 높이가 기본 비율로 돌아가 보이는 레인 영역이 289 → 150 pt로 줄어든다(기존 자동 높이 규칙, 이번에 바꾸지 않음). UI-03은 소유자 재시험(M4) 통과 전까지 FAIL이다.

**Task 249 종료(소유자 최종 검토 2026-12-08).**

- **소유자 M4 관찰(B4 앱 `96a9ddab…`, 세션 217초, 충돌 0, 미디어 사본 불변):** 공간이 있으면 기본 여섯 레인이 모두 보인다. 창을 키우지 않고도 아래 오디오 레인에 스크롤로 닿는다(PASS). 가로 타임라인 맞춤은 정상이다. 레인 정렬은 소유자가 준 스크린샷에서 정상이다. 압축 파형 모습은 받아들일 만하다. **UI-03 접근성 교정 확인(소유자).**
- **소유자가 따로 확인하지 않은 M4 항목(미확인, PASS로 쓰지 않음):** 레인 머리 위 스크롤과 내용 위 스크롤을 나눈 확인, 최소 창의 "모든 레인 맞춤", 나눔선 이동 뒤 반복, 창을 다시 키운 뒤 복귀. 머리 위 휠 전달은 자동 검사(`ui03.headerWheelScrolls`)로만 확인했다. UI-01(65/35 비율·재설정·전체 화면)도 소유자 개별 결과 보고가 없어 자동 검증까지만 기록한다.
- **승인된 압축 모드 가독성 정책(D-062, Option A):** 최소 세로 배율 0.55, 압축 오디오 레인 약 35 pt, 압축 파형 최소 15 pt(이름 줄 20 pt와 분리). 기존 24 pt 파형 가독성 요구는 그것이 적용되는 보통 배율에서 유지한다.
- **`waveform.readableAtMinimum`은 B4에서 이전 계약 아래 FAIL로 남는다**(15 pt < 24 pt). 소급해 PASS로 바꾸지 않는다. **B4 자동 회귀는 전부 통과가 아니다**(LaneZoom 25/26).
- **다음 승인 빌드·검증 묶음의 시험 계약(기록만, 미실행):** 최소 배율에서는 파형 영역 ≥ 15 pt이고 이름 줄이 파형과 분리돼야 한다. 기존 24 pt 기준이 적용되는 배율(파형 영역 24 pt를 낼 수 있는 레인 높이 ≥ 44 pt)에서는 24 pt를 계속 검사한다. 이 계약으로 LaneZoom을 다시 실행해야 하는 의무가 남는다(task 249 빌드 예산 소진, 추가 빌드 없음).
- **향후 UI 개선(R-58):** 창이 640 pt에서 580 pt로 줄어드는 사이 자동 타임라인 높이가 기본 비율로 돌아가 보이는 레인 영역이 289 pt에서 150 pt로 갑자기 줄어든다. 이번에 바꾸지 않았다.
- **UI-07:** 정상 동작 관찰, 과거 점 흔적 NOT_REPRODUCED. 고쳤다고 하지 않는다.
- **R-56**(영역 선택·여러 클립 편집)은 미구현 향후 요구로 유지한다.

**빌드·검사(증거 `Results/UIPolish-T249-*`):**
- B1(계획 1)은 컴파일 실패였다. `ProjectStore` 안의 `log()`가 정적 `Logger` 이름과 겹쳤다. 일상 결함이라 `Foundation.log`로 고쳤다.
- B2(교정 1)는 통과했다.
- B3(교정 2)는 B2 앱의 새 자체 검사가 시작 직후 충돌해서 만들었다. 원인은 검사용 창의 이중 해제(`isReleasedWhenClosed`)였다. 시험 코드의 결함이며 제품 코드는 같다. B3는 통과했다. 새 경고 0, 컴파일러 최대 1240.8 MiB, guard 중지 없음. 실행 파일 `88b87389…`.
- B3 자동 검사는 모두 1회차에 실패 0이었다. UIPolish는 2회차가 통과 실행이다(1회차가 위 충돌). 결과: UIPolish 560, Layout 19, LaneZoom 26, StickyRuler 19, TimelineDraw 69, LaneHeaderClip 23, Shortcut 44, Transform 11, EditFix 30.
- Layout offscreen의 runner 판정 `wrongActivation`은 분류 착오다. 앱이 확인 대기 0.3초 안에 끝났고, 결과 3/3과 argv는 정상이었다(NOTE 기록).
- Transform 묶음의 `otf-dev verify-overlay`는 NOT_RUN이고, Engine·Export 묶음은 범위 밖이라 실행하지 않았다.

**요구사항 기록(같은 task, 구현 안 함):** R-56 영역 선택(마키)·여러 클립 편집은 다음 타임라인 사용성 묶음으로 미뤘다.

### 0.77 Task 248 — 저장소 체크포인트와 저장공간 정리 제안 (2026-12-08)

유지보수 묶음이다. 기능 변경, 빌드, 앱 실행, 새 시험은 하지 않았다. 아래 시험 결과는 모두 보존된 과거 증거다.

- **수락:** 소유자가 Task 247 결과와 D-057·D-058을 수락했다. R-52는 시연 범위 안에서, R-53·R-54는 검증 범위 안에서 수락됐고 R-55도 수락됐다. AAC PCM 판정 불가 2건, 진단 레인 시험 10i NOT_RUN, 지원하지 않는 동등성 경우, 남은 덮개 위험은 그대로 둔다. Preview correction 전체 수락을 주장하지 않는다(ACCEPTANCE_PENDING).
- **체크포인트:** 작업 트리의 소스 57개가 T247 B4 후보 해시와 일치함을 확인하고 커밋했다(`5b15453`). 새 파일 `SharedFramePreview.swift` 끝의 빈 줄 하나만 `git diff --check` 때문에 지웠다(공백만, 원본 바이트는 증거 폴더에 있음). task 148–247 문서 기록은 `caf929e`로 커밋했다. 로컬 설정 `.claude/settings.json`은 넣지 않았다. 이 갱신의 커밋과 push 결과는 증거 폴더에 기록한다.
- **저장공간(조사만, 삭제 없음):** 관리 예산 합산은 33.33 GiB, Archives는 23.78 GiB(예산 밖)다. 등급은 다섯 가지다. A는 다시 만들 수 있는 캐시 5.10 GiB로, 앱 번들은 모두 남긴다. B는 T247 이전의 중복 입력 사본으로 du 13.00 GiB(물리 9.51 GiB)다. C는 T247 폴더의 중복 사본 1.44 GiB로 선택 항목이다. S는 `app/selftest-work`에서 overlay tone 원본 폴더 하나를 뺀 0.27 GiB다. X는 Archives의 이전 앱 빌드 보관본 8.90 GiB다. A+B+S 뒤 관리 예산 합산은 약 14.96 GiB(C까지 하면 약 13.53 GiB)로 예상된다. APFS 클론과 하드링크는 물리 위치와 inode로 확인해 중복으로 세지 않았다. 정확한 경로 목록은 `Results/Maint-T248-01/`에 있고, 실제 삭제는 소유자가 그 목록을 승인한 뒤에만 한다.
- **보존 정책(D-059):** 과거 manifest는 고쳐 쓰지 않는다(후보를 가리키는 manifest 47개, 항목 294개). 삭제 전에 경로·해시·크기·승인·남는 사본을 적은 정리 원장을 새로 만든다. 무결성 검사는 VERIFIED_RETAINED·RETIRED_APPROVED·UNEXPECTED를 구분하며, 퇴역 항목을 조용히 건너뛰지 않는다.
- **정리 실행(소유자 승인 2026-12-08, 같은 task 248):** 승인된 목록 613항목을 삭제 직전에 다시 확인했다(경로·크기·해시·남는 사본·심볼릭 링크·열린 파일·프로세스). 제외된 항목은 0이다. D-059 원장을 먼저 기록하고 A 78·S 39·X 3·B 430·C 63을 모두 삭제했다. 관리 예산 합산은 33.36→13.56 GiB, Archives는 23.78→14.88 GiB, 볼륨 사용량은 25.12 GiB 줄었다(실측). 과거 manifest는 고치지 않았다. 기준선에서 OK였던 항목 중 승인된 퇴역은 294개(manifest 47개)이고 예상 밖 새 실패는 0개다. 이전부터 있던 MISSING·MISMATCH는 그대로다. B4 앱 해시·서명, canonical fixture(T223·T235), 실미디어 A/B, runner 원본, tone 원본, 남는 사본 26개가 모두 일치했다. 병합된 브랜치 5개를 로컬(비강제)·원격에서 삭제했고, `feature/spectrum-preview-controls`를 원격에 백업했다. `feature/export-integration`을 `198e821`에서 만들어 push하고 upstream을 설정했다. main은 그대로다. 증거는 `Results/Maint-T248-02/`(cleanup-ledger-T248-final.tsv)에 있다.
- **브랜치(조사 당시):** 고유 커밋이 있는 브랜치는 `feature/spectrum-effects`와 원격에 없는 `feature/spectrum-preview-controls`(WIP 1커밋)이고 둘 다 유지한다. 병합된 브랜치 5개(로컬·원격)는 삭제 후보이며 소유자 결정을 기다린다. main 병합은 유보한다. 다음 개발 브랜치로 `feature/export-integration`(이름 사용 가능)을 T248 체크포인트에서 시작하자고 제안한다.

### 0.76 Task 247 — 소리 포함 끊김 없는 Split과 Cmd-K 대상 선택, 소유자 수동 20 PASS (2026-12-08)

[§0.75](#075-task-246-계속--끝-위치-표시-교정-r-52-부분-수락-r-53r-54-범위-내-수락-소유자-수동-6-pass--2-fail-2026-12-08)의 다음 묶음이다. §0.75 이전의 기록·판정(소리 Split 기존 경로, 수동 FAIL 2 등)은 역사로 그대로 둔다.

**소유자 승인(2026-12-08 KST).** T246 결과 수락. 소리를 포함한 Split의 영상 프레임·PCM 동등성을 허용 오차 없이 세우고, 증명된 경우에만 항목 유지 경로를 넓히며, R-55 ⌘K 대상 규칙(①–④, 경계·빈 곳에서 자르지 않음)을 구현하는 한 묶음. 예산: 계획 감시 DEBUG 빌드 2회 + 교정 2회, 영향 suite당 실행 2회, 자동 세션 600초, 저장공간 조사 30 GiB·소유자 검토 35 GiB. 실행 중 추가 승인: Engine 시험 빌드 캐시 13개 삭제(4.50 GiB, 34.83 → 30.34 GiB), Spectrum 선택 ⌘K 보완(⑤), UI 비율·세로 레인 확대·Fit All Tracks 유보.

**구현 [소스, 커밋 없음].**
- `CompositionPlanner`(D-057): 레인별 소리 삽입에서 정확히 이어지는 조각(같은 미디어, `next.sourceIn == prev.sourceIn + prev.length`, `next.start == prev.end`, 같은 음량·음소거, 이음매 페이드 없음, 삽입 원본·배치 끝이 정확히 맞음)을 한 삽입으로 합치고, 그 이음매의 같은 값 일정 음량 구간을 합친다(`joinedConstantRamps`). TaskLocal `soundJoin`(기본 `.continuation`, 비교용 `.off` = 이전 계획). `RenderEquivalence`: 소리 조각도 같은 레인 규칙으로 이어 붙인다.
- `SplitTarget.swift`(새, D-058): `Timeline.splitTarget(selection:selectedLane:at:)` 규칙 ①–⑤와 한국어 상태 문구 3개. `ProjectStore.splitAtPlayhead`는 이 결과만 쓰고, 대상이 없으면 상태 문구만(정지·기록 변경 없음). Spectrum 선택은 자른 뒤에도 유지된다. 자막 자르기·연결 편집·Spectrum 복사 제한은 그대로.
- 시험: Engine `AudioSplitEquivalenceTests`(새, 재현성 대조 포함 PCM), `RenderEquivalenceTests`(계획된 소리 입력 정확 동일, 비연속은 합치지 않음), `SplitTargetTests`(새). DEBUG `SeamlessSplitSelfTest` seamlesssplit-v2(Seek 요청 수·audio mix 동일성, 소리 연결 Split·Undo·Redo·반복, 한 조각 음량 변경 대체 경로, 대상 선택·경계, Spectrum 선택 ⌘K 3개). 앱 자체 검사는 소리 Split 계속 재생(`preview.playsAndSplitContinues`)과 내용 변경 편집 정지(Transform, `preview.playsAndEditPauses`)로 나눴다. `SpectrumLaneSelfTest` 10i 기대값을 새 계약으로 고쳤다.

**Engine 증거 [실행].** E1 컴파일 실패(시험 소스, 실행 0, 실행 시도로 세지 않음) → E2 조사 2개 18 실패: 같은 계획을 두 번 디코딩해도 영상 파일 AAC 소리가 같지 않음(최대 약 6e-8, 44.1 kHz 한 번 길이 차이) — T246 E2 판정은 대조가 없어 결정적이지 않음; 시험 설정 결함 1 → E3 30개 중 1 실패(시험 결함), PCM 시험 최종 PASS → **E4 134개, 실패 0, 건너뜀 12(T211·T246-E8과 같음)** → (보완) E5 10개 중 1 실패(시험 기대값이 문서 규칙과 어긋남) → **E6 10/10**.
- 구조 증명: Split 전후 계획된 소리 입력(원본 URL·트랙·원본/배치 구간, audio-mix 구간)과 영상 프레임이 정확히 같다. 이음매 페이드·음량 변화·원본 재시작은 `.off`와 같다(합치지 않음).
- PCM(48 kHz 스테레오 float, 허용 오차 없음): 7개 경우 중 대조 재현 5개 **동일**(연결 없는 wav·aiff 모노·aac·alac, 겹친 두 레인), **2개 판정 불가**(otf-TA 연결 소리, Spectrum 연결 TA — 대조 비재현). 겹친 두 레인에서 `.off`는 5,376 샘플(최대 1.19e-7) 달랐고 `.continuation`은 동일. 보편적 PCM 동일성을 주장하지 않는다.

**앱 빌드·자동 검증 [실행].** B1(계획 1)·B2(계획 2, `SelfTest.swift`만)·B3(교정 1, ⑤)·B4(교정 2, Split 자체 검사 추가) 모두 BUILD SUCCEEDED, 경고 41행 = 이전 집합, 컴파일러 최대 1235.4·1236.5·1235.3·1241.0 MiB. 최종 앱 B4 실행 파일 `ea033b34…`, debug.dylib `c01878e6…`. B3는 실행 없이 B4로 대체(NOTE).
- v1: 실행기 fixture 해시 파일 누락으로 실행 전 중단(앱 실행 0, 시도 아님, 보존).
- B1(v2): Split 자체 검사 legacy·P1 각 **52/52**(소리 연결 Split·Undo·Redo·반복: 같은 항목, 교체·덮개·Seek 0, 같은 audio mix, 속도 1; 음량 변경은 대체 경로이며 설치된 계획 음량 0.6; 대상 선택·경계). endframe 7/7 ×2, Shortcut 44/44, EditFix·Lane·Preview PASS, Lifecycle 25/25, Overlay 65/65. 앱 자체 검사 61/62: `preview.playsAndEditPauses`(T246 계약 = 소리 Split은 멈춤)가 새 계약에서 FAIL(보존) → B2(v3) **63/63**.
- B2: **G1 PASS**(40/40 NOT_REPRODUCED, 키 입력 40/40), **G4(소유자 준비 확인, 1회) 413 검사 PASS 318 · RECORD 95 · FAIL 0**, 대조기 109/109, 다시 만들기·거부·대체 18/0/2. G1/G4는 기존 편집 경로를 강제한다.
- B4(v4): Split 자체 검사 legacy·P1 각 **58/58**(Spectrum 선택 ⌘K: 연결 소리·영상만 잘림, Spectrum 불변·선택 유지, 같은 항목·Seek 0; Undo 복원; 경계에서 안내만), Shortcut 44/44, Overlay 65/65, Lifecycle 25/25, Public 29/29. 앱 자체 검사는 2회 사용으로 다시 실행하지 않음(Spectrum 선택 없음).
- **NOT_RUN:** `SpectrumLaneSelfTest` 10i — 보호 DEBUG 구성에 컴파일되지 않음(`OTF_SPECTRUM_DIAGNOSTICS`, 그 구성은 컴파일 자원 문제 이력). 고친 코드도 컴파일되지 않았다.

**소유자 수동 시험 [실행, 격리 A/B 사본].** B2 legacy(M2) 5/5, B2 P1(M1) 5/5(재생·정지 Split/Undo/Redo, ⌘K 대상·경계, 조각 개별 편집, Spectrum·소리 연속), B4 legacy(M4) 5/5, B4 P1(M3) 5/5(Spectrum 선택 Split, 재생 중 Split/Undo/Redo, 경계, Spectrum 길이·이동, 삭제·복원). **합계 20/20 PASS.** 네 세션 모두 정상 종료·크래시 0·감시 중단 없음·사본 해시 전후 동일·저장/내보내기 파일 없음. 수동 PASS는 정확한 PCM 동일성을 세우지 않는다.

**판정.** R-52 **검증 범위 안에서 수락**(소리 연결·독립 소리·Spectrum 연결의 render-equivalent Split·Undo·Redo, 시험한 fixture와 A/B 사본). R-55 **수락**(D-058 ①–⑤). R-53·R-54 범위 유지. 유지: PCM 판정 불가 2, 10i NOT_RUN, 동등하지 않은 편집의 대체 경로(이음매 페이드·음량 변화·원본 재시작·Transform 차이·이미지·제스처·불안정 설치), 소리 트랙이 원본보다 짧은 경우의 무음 채움 나눔 한계, 내용 변경 편집의 덮개 기하·색·연속성 위험(T245 그룹 2 원인 UNCONFIRMED), Preview 교정 ACCEPTANCE_PENDING, P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, L-4 MEASURED_RECORD·성능 PENDING, CIContext NON_SHARED, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED, D-053–D-058, 형식 12, 알려진 화소·색 실패 4, A7·A14·A-010, 수명 주기·G4 guard 감사 의무. T246 원본 미디어 재확인은 NOT_RUN 그대로.

**다음 [제안, 미승인].** 원래 제품 개발 로드맵으로 복귀. UI 다듬기 단계 후보: 기본 작업 공간 비율, 세로 레인 확대·Fit All Tracks(유보 요구).

**증거.** `Results/SpExportE4d-SeamlessAV-T247-ER/`(Engine 실행기·후보 v1–v6)·`-E1/`…`-E6/`·`-B1/`…`-B4/`·`-V/`(실행 폴더 `v1/`–`v4/`, 실행기 `g5run247a–d.zsh`)·`-H/`(G1·G4)·`-ST/`(저장공간 후보·삭제 기록)·`-01/`(마무리), `SpExportE4d-Manual-T247-M/`(수동 실행기·결과). manifest `Results/SpExportE4d-SeamlessAV-T247-01/manifest-T247.sha256`.

### 0.75 Task 246 계속 — 끝 위치 표시 교정, R-52 부분 수락, R-53·R-54 범위 내 수락, 소유자 수동 6 PASS / 2 FAIL (2026-12-08)

[§0.74](#074-통합-편집-경험-개선--r-52-영상-split-유지소리-split-기존-경로-r-53-끝-길이-자동-정리-r-54-analog-both형식-12-task-246-2026-12-08-구현--자동-검증--g4-끝-위치-fail-2--소유자-수동-대기)의 계속이다(같은 task 246, 새 task 아님). §0.74의 기록과 판정(G4 FAIL 2, P1 정지 첫 Split INCOMPLETE 등)은 역사로 그대로 둔다.

**소유자 결정(2026-12-08, D-056).** 타임라인의 정확한 끝 위치에서 Preview는 마지막 유효 렌더 프레임을 보인다. 논리 재생 헤드는 실제 끝 시각에 둔다. 타임라인 밖의 원본 프레임은 보이지 않는다. 의도된 검은 출력·소리만 있는 구간·자막·Spectrum 의미는 보존하고, 이 표시 교정을 위해 내보내기 길이·프레임 수 규칙을 바꾸지 않는다. 같은 지시로 S2b 끝 프레임 문제(P1·legacy) 수정과 P1 Split 시험 결함 수정(탐색 완료 확인 뒤에만 시작 시각 기록, 판정 약화 없음)을 승인했다. R-52는 소리 없는 영상 Split의 검증 범위 안에서만 수락하고 부분 충족으로 둔다.

**구현 [소스, 커밋 없음].**
- `CompositionPlanner`: 타임라인 끝 D에서 끝나는 영상 세그먼트는 앞 프레임들을 전과 같이 넣고, 마지막 한 프레임만 그 프레임의 원본 샘플 안의 짧은 원본 구간(샘플 남은 길이의 절반과 반 프레임 중 작은 값, 1e9 시간 척도)을 정확히 한 프레임 길이로 늘여 넣으며 별도 지시를 둔다. 그래서 시각 D가 마지막 프레임의 원본 샘플 안으로 대응한다. 원본 트랙 시간은 원본 자신의 편집 세그먼트로 미디어(샘플) 시간으로 바꾼다(B 프레임 지연 등 시작 오프셋). 구간을 정할 수 없으면 이전 구성을 그대로 쓴다. 컴포지션·트랙 길이는 D 그대로이고 프레임 0…D−1의 원본 대응은 바뀌지 않는다. 끝 빈틈(검은 지시)·소리만 있는 끝은 대상이 아니다. 이미지 Preview 경로(`InternalImagePreview`)는 바꾸지 않았다(범위 밖).
- 새 Engine 시험 `EndFrameTests`(끝 세그먼트 = 한 프레임·원본 샘플 안, 끝 전 출력 샘플 바이트 동일, 한 프레임 끝·두 레이어 끝, 내보내기 프레임 수 121 그대로, 끝 빈틈·소리만 끝 불변, P1 어댑터 적격 유지). 새 DEBUG 앱 자체 검사 `-OTFEndFrameTest`(endframe-v1: Split 뒤 끝 삭제·자연 재생 끝·Undo·Redo·끝 트림·검은 끝·소리만 끝). `SeamlessSplitSelfTest`는 탐색이 자리 잡지 않으면 그 단계를 측정하지 않고 기록한다.

**자동 검증 [실행].**
- Engine E7(115 실행, 25 실패): 알려진 기존 실패(`CompositionEdgeCoverageTests` 3, 표기 없는 SD 색 Y 14·Cb 8 — 문구가 T211과 같음) + `EndFrameTests` 실패. 후자는 시험 설계 결함(25·29.97 fps 출력 샘플 수 비교, 끝 빈틈 트랙 계산, 소리 배치 겹침)과 구현 결함 1건(원본 트랙 시간으로 샘플 위치를 찾아 시작 오프셋이 있는 원본에서 조용히 이전 구성으로 돌아감)이었다. 수정 뒤 **E8: 115 실행, 건너뜀 13(T211과 같음), 실패 16 = 알려진 기존 실패만(문구 동일), `EndFrameTests` 3/3 통과.** **E9: Spectrum·자막 내보내기 등 114/114 통과.**
- 앱 빌드 B4(정규 4번째)·B5(교정 1번째): 모두 성공, 경고 41행 = 이전 집합, 컴파일러 최대 1241.5·1231.2 MiB. 최종 앱 B5 실행 파일 `2d11e001…`, debug.dylib `b227be7c…`.
- B4 endframe a1: P1·legacy 각각 6/7. `naturalEnd` FAIL은 측정 공백(재생이 멈춘 뒤 영상 출력이 끝 시각의 새 버퍼를 주지 않아 해독 값 없음; 잘못된 프레임이 아님)이며 기록은 보존한다. 시험을 "끝까지 재생하는 동안 보인 프레임의 마지막이 99이고 100 이상이 하나도 없음"으로 바꿔 B5를 만들었다.
- B5: **endframe P1 7/7·legacy 7/7**, **Split 자체 검사 P1 30/30·legacy 30/30**(P1 첫 탐색 대기 수정 확인), 회귀(legacy) Preview·Transform·SpectrumOverlay 65/65·앱 자체 검사 62/62·EditFix·SpectrumPublic 29/29·Lane·Shortcut 44/44·SpectrumLifecycle 25/25 PASS. **G1 PASS**(40/40 NOT_REPRODUCED). **G4(두 번째·마지막 허용 실행, 소유자 준비 확인): 413 검사 PASS 318 · RECORD 95 · FAIL 0**, S2b `splitDelete.latestFrame` P1·legacy 모두 해독 169 = 기대 169, 항목 시각 170/30 = 재생 헤드 = 끝.
- 실행 횟수 해석: 플래너 변경 뒤 재검증을 위해 영향 suite(Engine 내보내기·합성·P1·동등성 등, 앱 Split 검사)를 이 계속 단계에서 다시 실행했다. 소유자 계속 지시의 "남은 빌드 예산과 영향 회귀 검증 사용"을 그 근거로 해석했고, 같은 빌드에서 suite당 2회를 넘지 않았다. 전체 suite 반복은 하지 않았다.

**소유자 수동 시험 [실행, 빌드 5, 격리 A/B 사본].**

| 항목 | legacy(M2) | P1(M1) |
| --- | --- | --- |
| 소리 없는 영상의 끊김 없는 Split | PASS | PASS |
| 끝 길이 자동 조정·마지막 프레임 표시 | PASS | PASS |
| 소리 있는 영상의 재생 중 Split | FAIL(⌘K에서 재생 멈춤) | FAIL(같음) |
| Analog Spectrum(Both 프리셋·기준 비교) | PASS | PASS |

합계 6 PASS / 2 FAIL. 두 세션 모두 정상 종료, 크래시 0, 감시 중단 없음, 미디어 사본 해시 전후 동일, 저장·내보내기 파일 없음. 원본 미디어 경로는 증거에 기록돼 있지 않아 원본 해시 재확인은 하지 않았다(NOT_RUN, 개인 폴더 탐색 안 함). 앱에는 사본만 주었다. legacy 세션 사용성 관찰: 재생 헤드가 선택한 클립 밖에 있으면 같은 레인의 재생 헤드 위치에 다른 클립이 있어도 ⌘K가 동작하지 않는다(별도 사용성 개선 후보, PRODUCT R-55).

**판정.** R-52 **부분 충족**: 소리 없는 영상의 render-equivalent Split·Undo·Redo는 검증 범위 안에서 수락. 소리 있는 영상의 재생 중 Split은 정지·재구성(소유자 수동 FAIL 2)이며 소리를 포함한 끊김 없는 Split은 미해결 제품 요구다. 소유자가 처음 보고한 Cut 문제가 해결됐다고 하지 않으며, T245의 밝기·위치 이동 증상이 보편적으로 해소됐다고 하지 않는다. R-53 **검증 범위 안에서 수락**(D-053 + 끝 위치 표시 D-056). R-54 **검증 범위 안에서 수락**(Analog Both·프리셋·형식 12, 공개 Spectrum Export는 계속 BLOCKED). 유지: P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, Preview 교정 ACCEPTANCE_PENDING, E4-d NO-GO, R-51/D-052 미충족, A-010 등 §S.6 열린 문제.

**다음 통합 개발 묶음 제안 [제안, 미승인·미구현].**
1. 소리를 포함한 render-equivalent Split: 소리 조각을 이음매에서 샘플 단위로 이어 붙였을 때 Preview·내보내기 PCM이 Split 전과 같도록 하는 플래너 오디오 구성(또는 같은 PCM을 보장하는 다른 구성)을 먼저 Engine에서 PCM 동일성으로 증명한다. 같지 않으면 출력 변경으로 보고 소유자 결정을 받는다.
2. Cut 중 소리·영상 연속 재생: 1이 증명된 뒤에만 `ProjectStore` 항목 유지 경로를 소리 있는 Split·Undo·Redo로 넓힌다. 모르는 경우는 기존 경로. 시험: 소리 있는 A/B 형태 생성 fixture에서 재생 유지·소리 끊김 없음·덮개 0, G1/G4 기존 경로 계약 유지.
3. ⌘K 대상 선택 사용성(R-55): 선택한 클립 밖에 재생 헤드가 있을 때 재생 헤드 위치의 클립을 대상으로 할지 등 규칙을 소유자와 정한 뒤 구현한다(단축키 규칙 D-019·D-027 유지).
예산·감시·호환 규칙은 task 246과 같은 형식으로 별도 승인받는다.

**증거.** `Results/SpExportE4d-Integrated-T246-E7/`·`-E8/`·`-E9/`·`-B4/`·`-B5/`·`-V/`(실행 폴더 `v4/`·`v5/`, 실행기 `g5run246d.zsh`·`g5run246e.zsh`)·`-H/`(G1·G4)·`SpExportE4d-Manual-T246-M/`(수동 실행기·결과), manifest `Results/SpExportE4d-Integrated-T246-01/manifest-T246-v2.sha256`(이전 `manifest-T246.sha256`은 그대로 보존).

### 0.74 통합 편집 경험 개선 — R-52 영상 Split 유지·소리 Split 기존 경로, R-53 끝 길이 자동 정리, R-54 Analog Both·형식 12 (task 246, 2026-12-08) [구현 · 자동 검증 · G4 끝 위치 FAIL 2 · 소유자 수동 대기]

**소유자 승인(2026-12-08 KST).** 한 묶음 안에서 R-52 → R-54 → R-53 순서로 구현하고 표적·통합 회귀와 호환성 검사를 승인했다(감시 DEBUG 빌드 최대 4회 + 교정 2회, 영향 suite마다 실행 최대 2회, 자동 세션 최대 600초). 실행 중 추가 결정 두 가지를 받았다(질문 대화상자, 한국어).
- **R-52 범위 축소:** Engine 세션 E2에서 소리 있는 클립의 Split이 계획된 Preview·내보내기 PCM을 바꿨다(영상 프레임은 동일, 차이 크기 미측정). 소유자 결정: **소리가 걸린 Split은 기존 경로**(정지·재구성·덮개)를 쓴다. 소리 조각은 합치지 않는다.
- **추가 실행 1회:** E2가 해당 suite의 두 번째(마지막) 실행이었으므로 같은 필터의 E3 1회를 승인했다.

**구현 [소스, 커밋 없음].**
- R-52: Engine `Timeline.renderEquivalent`(새 `RenderEquivalence.swift`). 레인·미디어·길이·자막·Spectrum이 같고, 식별자만 다른 클립을 이어 붙인 정규형이 같을 때만 동등하다. 이어 붙이기는 같은 레인·같은 미디어·정지 이미지 아님·연속 원본·같은 Transform·이음매 페이드 없음·`ClipAudio.split`으로 정확히 되돌아갈 때만 하며, **소리 조각은 이어 붙이지 않는다**. `ProjectStore`는 동등하고 설치 상태가 안정적일 때(제스처 없음, 이미지 없음, applied = generation, 덮개·재구성 대기 없음, 설치된 영상 입력도 동등)만 Split·Undo·Redo에서 PlayerItem·재생 상태·덮개·generation을 건드리지 않는다. 그 밖은 모두 기존 경로다. 한쪽 조각만 바꾸는 편집은 동등하지 않아 다시 만든다.
- R-53(D-053): 편집 뒤 길이가 이전에 끝 빈틈이 없었을 때만 실제 내용 끝(영상·이미지 클립, 소리, 자막, Spectrum; 등록만 된 미디어 제외)으로 줄어든다. 가운데 빈틈·위치·리플 의미·Undo/Redo는 그대로다. 이전 규칙으로 저장된 끝 빈틈은 열 때 바꾸지 않고, 그 빈틈은 이후 편집에서도 유지한다.
- R-54: Analog 방향에 **위·아래 번갈아(Both)** 를 추가했다. 밴드 점을 실제 진폭으로 위·아래 번갈아 잇는 한 줄 선이며 평활·그림자는 없다. Mirror·위·아래·Digital은 그대로이고 Mirror를 Both로 해석하지 않는다. Digital + Both는 유효하지 않다. 조정 가능한 기준 프리셋(Both · 28 밴드 · −40 dB · 높이 80 · 두께 3)과 dB 바닥 숫자 필드를 추가했다. Both를 쓰는 문서만 **형식 12**로 저장하고(그 밖은 이전 형식 그대로), 12보다 낮은 형식에 Both가 있으면 거부하며, 13 이상은 더 새 형식으로 거부한다. 저장 안내는 형식 12를 알린다. 공개 Spectrum Export는 계속 차단이다.

**자동 검증 [실행].** 앱 빌드는 `Results/SpExportE4d-Integrated-T246-B1/`·`-B2/`·`-B3/`(모두 BUILD SUCCEEDED, 경고 41행 = T245-B2와 같은 집합, 컴파일러 최대 1231–1240 MiB). 최종 앱 B3 실행 파일 `9a0c926a…`, debug.dylib `34956490…`.
- Engine E1: 컴파일 실패(시험 소스 결함 1, 실행 0) → E2: 181개 중 20 실패(R-53 결함 1: 일반 삭제 `lifting`에 끝 규칙 누락, 승인된 기대값 개정 미반영, 시험 결함 1, R-52 PCM 불일치) → 수정·소유자 결정 → **E3: 181/181 통과**. E4: 기존 시험 `testMixedFrameRates`가 없어진 끝 빈틈을 탐색해 충돌(5개 실행) → 기대 의도 보존 수정 → **E5: 115 실행, 실패 0, 건너뜀 11(T211과 같음)**. **E6: Spectrum·자막 등 123/123 통과.** 알려진 기존 실패(`CompositionEdgeCoverageTests` 3, 표기 없는 SD 색)는 영향 범위 밖이라 이번에 실행하지 않았다(NOT_RUN).
- 앱 Split 자체 검사(`-OTFSeamlessSplitTest`, 새 DEBUG): legacy B2 **30/30 PASS**(소리 없는 영상 Split·Undo·Redo·반복 Split에서 같은 항목·교체 0·덮개 0·재생 유지 또는 정지 유지, 자막·Spectrum 옆 Split, 한쪽 Transform과 소리 있는 Split은 기존 경로). P1 B2 **29/30**: 정지 중 첫 Split 1건 FAIL은 시험의 탐색 대기 결함(시작 시각을 탐색 완료 전에 읽음, 끝 시각 = 탐색 목표)이며 마지막 허용 실행이어서 그 항목은 **INCOMPLETE**다. B1의 a1 두 실행은 같은 종류의 다른 대기 결함으로 각각 28/30(보존).
- 회귀(B2·B3, legacy): Transform·Lane·Shortcut 44/44·Preview·SpectrumOverlay 65/65·SpectrumLifecycle 25/25·SpectrumPublic 29/29(저장 형식 안내 포함) PASS. EditFix a1은 D-020 전제 기대값 1건 FAIL → 개정 후 a2 PASS. 앱 자체 검사 a1은 실행기 fixture 누락(도구 결함) → a2 **62/62**.
- G1(BlankReproV2, P1 플래그, 기존 편집 경로 강제): **PASS**, 40/40 NOT_REPRODUCED, 요청·활성 1:1, 거부·다시 만들기·대체 0(T244와 같은 양상).
- G4(covercontinuity-v5, 소유자 준비 확인 뒤 1회): 413 검사 PASS 316 · RECORD 95 · **FAIL 2**. FAIL은 S2b `splitDelete.latestFrame`(P1·legacy) 둘이다. T244에서는 지운 오른쪽 조각이 끝 빈틈으로 남아 재생 헤드 170에 클립이 없었다(PASS). 이제 길이가 170에서 끝나 재생 헤드가 끝 위치에 있고, 시험은 마지막 프레임 169를 기대하지만 Preview는 원본 프레임 170(타임라인·내보내기에 없는 한 프레임 뒤)을 보였다. 마지막 클립이 원본 중간에서 끝나면 전에도 생길 수 있었던 끝 위치 표시이며 R-53으로 일반 삭제에서도 생긴다. **열린 발견**이고 판정은 바꾸지 않았다. 끝 위치에서 무엇을 보여 줄지는 소유자 결정이 필요하다.

**소유자 수동 재시험 [대기, 실행 0].** 소리 있는 영상 A/B 격리 사본으로 P1·legacy에서 Cut, 끝 길이 조정, Analog Both와 기준 영상 비교. R-52는 소리 있는 영상의 Split에서 기존 경로이므로 T245 그룹 2 증상(덮개 구간 위치 이동·P1 밝기)은 이번 변경으로 해소되지 않는다.

**판정.** R-52 IMPLEMENTED(소리 없는 영상 한정) · 자동 VERIFIED(P1 정지 첫 Split 1건 INCOMPLETE) · 소유자 Cut 증상 미해소. R-53 IMPLEMENTED · 자동 VERIFIED · G4 끝 위치 발견 OPEN. R-54 IMPLEMENTED · 자동 VERIFIED · 기준 비교 소유자 대기. 유지: P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, L-4 MEASURED_RECORD·성능 PENDING, CIContext NON_SHARED, Preview 교정 ACCEPTANCE_PENDING, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 미충족. 증거 manifest `Results/SpExportE4d-Integrated-T246-01/manifest-T246.sha256`(639개, `d511c2b7…`). 관리 저장공간 28.54 GiB.

### 0.73 통합 회귀와 실제 영상 Preview 확인 — G5 7/7 PASS, 수동 M1 9/1, M2 8/1/1, Split 덮개 증상 원인 미확정 (task 245, 2026-12-08) [G5 PASS · 수동 FAIL 1씩 · 교정 ACCEPTANCE_PENDING]

**소유자 결정(2026-12-08).**
- T244를 수락했다(최종 G4 FAIL 0, 이전 FAIL·ACTIVATION_FAILED 보존).
- T244-03 앱 그대로 G5 회귀, 새 소유자 영상으로 수동 확인(그룹 1–10, P1·legacy), 일상 결함 회복 예산(감시 DEBUG 빌드 최대 3회, 영향 suite마다 회귀 최대 2회, 자동 세션 최대 600초), 저장공간 후보 평가(삭제 없음, 35 GiB에서 멈춤)를 승인했다.
- **후속(같은 날):** M1 그룹 2를 FAIL로 정정했고, M2 결과를 보고하며 Split 덮개 증상의 원인 조사와 국소 결함일 때만의 교정을 승인했다. 새 색 정책, 큰 구조 변경, render-equivalent Split 구현은 승인하지 않았다(평가만).

**G5 회귀 [확인, 실행 1회씩, 재시도 없음].** T244-03 앱(P1 플래그 없음 = 기본·legacy 경로)으로 7개 suite를 실행했다. 모두 앱이 스스로 끝났고 감시 중지 0, 충돌 0이다.

| suite | 앱 검사 | 독립 검증기 |
|---|---|---|
| EditFix | 30/30 | verify-editfix PASS |
| Transform | 11/11 | verify-overlay PASS |
| Lane | 18/18 | verify-lanes PASS |
| Shortcut | 44/44 | — |
| Preview | 5/5 | verify-preview PASS |
| SpectrumOverlay | 65/65 | — |
| SpectrumLifecycle | 25/25 | — |

자막 suite(`-OTFSubtitleTest`)는 진단 타깃이 필요해 NOT_RUN이고, A-010은 범위 밖이다.

**수동 확인 [소유자 관찰].** 소유자 지정 영상 두 개의 격리 사본을 썼다. A는 가로 FHD 29.97 fps H.264 BT.709, B는 세로 1080×1920 30 fps에 긴 GOP다. 세 번째 긴 영상(약 62분)은 저장공간 때문에 복사하지 않았다(긴 미디어 NOT_TESTED). 지정 오디오 파일은 없어서 영상의 소리를 썼다. 원본과 사본 해시는 세션 앞뒤로 불변이고, 충돌 0, 저장된 프로젝트 0이다.
- M1(P1 플래그, A): **9 PASS / 1 FAIL.** 그룹 2(재생 중 Split)에서 검정은 없지만 화면이 잠깐 밝아지고 조금 위로 움직였다가 약 0.6–0.7초 뒤 돌아왔다.
- M2(legacy, A·B): **8 PASS / 1 FAIL / 1 NOT_TESTED(자막).** 그룹 2에서 밝기 변화는 없지만 위치 이동이 약 0.2초 보였다. 재생 중과 정지 중의 방향이 다르고, 세로 영상과 거의 정지된 장면에서도 보였다.

**원인 조사 [측정 확인 / 미확정 구분].** 제품 코드를 바꾸기 전에 DEBUG 전용 측정 자체 검사(`-OTFCoverGeometryProbe`, 새 파일 1개와 진입 4줄)를 넣었다. 빌드 1차의 실행은 측정 도구 결함으로 데이터가 없었다(소리가 있는 영상을 오디오 레인 없이 놓아 불러오기 실패, 보존). 빌드 2차로 20개 사례(2 영상 × 정지 3·재생 2 × P1·legacy)를 측정했다. 조건은 클립 1개, 기본 창(뷰 1252×595 pt), backing scale 1, store에서 Split 호출이다.
- 확인 1, 층 배치: 덮개 canvas, 덮개 클립 층, AVPlayerLayer.videoRect가 모든 사례에서 (97.11, 0, 1057.78, 595)로 같다. frame·bounds·position·anchor·transform·aspect-fit 차이가 없다.
- 확인 2, 렌더 공간 내용 위치: 덮개 스냅숏과 Split 직전 출력 버퍼의 최적 이동이 20/20 (0, 0)이다(±6 px 탐색, NCC 0.994–0.998).
- 확인 3, 프레임 동일성: 내용으로 구분되는 곳(B 6000)에서 덮개와 출력이 같은 원본 표본이다. 나머지는 정지에 가까워 구분할 수 없다(반대 증거 없음).
- 확인 4, 재생 중 Split: rate가 1→0이 된다. 원인은 기존 제품 동작이다. 모든 편집이 `commit` → `pauseForEdit()`으로 재생을 멈추며, 덮개 결함이 아니다. 해제 뒤 표시 시각은 멈춘 프레임에 머문다(점프 없음).
- 확인 5, 덮개 유지: P1 49–76 ms, legacy 30–161 ms로 소유자 관찰(0.6–0.7초 / 0.2초)이 이 조건에서는 재현되지 않았다.
- 확인 6, 저장 값: 덮개(색 관리하며 sRGB로 그림)는 출력 버퍼 값보다 약 5–6단계 높다. 이 차이는 두 경로에서 같고, P1과 legacy 출력 값의 차이는 0.03 이내다. 따라서 **P1에서만 보인 밝기는 픽셀 값이 아니라 출력의 표시 색 처리(버퍼 색 태그·층 색 맞춤) 차이에서 생긴다고 추론한다**(화면을 직접 측정하지는 않았다).
- 미확정: **위치 이동(D-1)**. 층 배치와 렌더 내용이 같으므로 화면 표현 단계(1x 화면에서 소수 위치 CALayer 이미지 축소와 AVPlayerLayer 비디오 축소의 재표본·픽셀 격자 차이)나 재현하지 않은 조건(창 크기, 여러 클립, overlay, 키로 한 Split)에서 생긴다고 본다. 화면 수준 비교에는 화면 기록이 필요한데 승인되지 않았다.
- 미확정: **P1 밝기(C-1)**. 출력 버퍼 색 첨부를 경로별로 기록하는 측정을 제안한다(제품 변경 없음). 색 처리를 바꾸는 것은 소유자 승인이 필요한 색 정책이다.
- 미확정: **긴 P1 유지(R-1)**. 재현되지 않았다.

**교정 판단.** 국소 기하·전환 결함이 확인되지 않았으므로 제품 소스를 바꾸지 않았다(규칙: 확인된 국소 결함만 교정, 승인 없는 새 색 정책 금지). 빌드 예산은 3회 중 2회를 썼고(오류 0, T240 대비 새 경고 0), 제품 변경이 없어 회귀 재실행은 필요 없었다. 측정 파일과 진입 4줄은 DEBUG 전용으로 작업 트리에 남아 있다(Release 영향 없음).

**render-equivalent Split 평가 [제안, 미구현].** Split은 클립 ID와 구간을 바꾸므로 지금은 항상 player item을 다시 만든다. 다시 만들지 않으려면 계획 동일성(클립 ID 기반 `currentPlan`, Transform 끌기, 층 지시)을 ID와 분리해야 한다. 그러면 Transform·overlay·자막·Spectrum 시점, Undo/Redo, 내보내기 동등성을 다시 검증해야 하는 설계 변경이다. 소유자 결정 사항으로 두고 구현하지 않는다.

**상태.** P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED, L-4 MEASURED_RECORD(성능 수락 PENDING), CIContext NON_SHARED, blackout 원인 UNCONFIRMED, **Preview 교정 ACCEPTANCE_PENDING**, D-020 불변, E4-d NO-GO, 공개 Spectrum Export 차단, R-51/D-052 미충족이다. 범위가 한정된 수동 시험으로 보편적 연속성·원본 충실도·출시 준비를 주장하지 않는다. 저장공간은 33.85 GiB(35 GiB 미만)이고 정리 후보는 읽기 전용으로만 평가했다(삭제 없음). 증거는 `Results/SpExportE4d-G5Manual-T245-01/`, `…-GeometryProbe-T245-B1/`, `…-GeometryProbe-T245-B2/`에 있다.

**추가 소유자 요구사항(같은 날, 기록과 평가만, 구현 없음) [제안].** 아래 세 항목을 [PRODUCT](PRODUCT.md) R-52~R-54로 기록했다. 소스와 기존 증거만 검토했다(빌드·진단 확장·G5/수동 재실행 없음).
- **끊김 없는 Split (R-52).**
  - 원인: 모든 편집은 `commit` → `pauseForEdit()`로 재생을 멈춘다. 영상 Split은 클립 ID가 바뀌어 항상 항목을 다시 만든다.
  - 엔진 `splitting`은 원본 위치·Transform·페이드 모양·소리 계보를 보존하므로 렌더 결과가 같다.
  - 제안 S-1: 엔진 정규형(`renderCanonical`, ID 제외, 이어지는 같은 조각 합침)으로 기존 overlay-only 유지 조건을 넓혀 PlayerItem을 유지한다.
  - 제안 S-2: 정규형이 같은 편집에서만 재생을 멈추지 않는다.
  - 내보내기 동등성 증명과 소유자 동작 결정(새 D)이 필요하다. 다른 편집의 덮개 경로와 그 증상(D-1·C-1)은 그대로 남는다.
- **재생 끝 (R-53).**
  - 원인 확인: 길이는 따로 저장하고 늘리기만 하며 리플만 줄인다(D-020). composition 길이는 타임라인 길이와 같다. 독립 소리·자막·Spectrum의 끝도 길이에 포함되고, 등록 미디어는 영향이 없다. 결함이 아니라 정책의 결과다.
  - 추천: 명시적 명령 "타임라인 끝을 내용 끝에 맞추기"(Undo 가능, D-020 불변). 대안은 자동 축소(D-020 개정 필요) 또는 끝 표시·안내다.
- **Analog Spectrum (R-54).**
  - 기준 영상(정지 화면 추정): 이웃 점이 기준선 위·아래를 번갈아 오가는 한 줄 지그재그다. 점은 약 28개, 진폭은 작다. 조용하면 평평해지고, 시간 평활은 보이지 않으며, 그림자가 있다.
  - 현재: 한쪽 면 꺾은선이거나, 거울 모드에서 대칭 두 줄을 그린다. 기준선을 넘지 않는다. -60 dB 바닥 때문에 거의 평평해지지 않는다. 기본 64 밴드, 20–2000 Hz, 평활 없음, 그림자 없음이다.
  - 제안 A-1: Analog 전용 "교차" 면 옵션. Digital과 기존 옵션은 바이트 불변이다. 저장 값이 새로 생겨 형식 버전 결정이 필요하다.
  - 제안 A-2: 기존 밴드·바닥·높이 조합의 프리셋. A-3: 평활은 추가하지 않고, 그림자는 SPECTRUM-SHADOW-01 범위로 둔다.
- **순서 제안:** S-1·S-2 → A-1(+A-2) → R-53 명령 순으로, 각각 별도 승인을 받는다. 저장공간 33.85 GiB에서 구현 빌드 두 번째부터 35 GiB 정지선에 닿을 수 있어, 정리 후보에 대한 소유자 결정이 먼저 필요하다.

### 0.72 연속성 마무리 묶음 — 최종 G4 v5 19/19 실행 완료, S2b 정정·S3·S3d 연속성 확인 (task 244, 2026-12-08) [G1 PASS ×2 · 최종 G4 FAIL 0 · 이전 FAIL·ACTIVATION_FAILED 보존 · ACCEPTANCE_PENDING]

**소유자 결정(2026-12-08).**
- T243 결과를 수락했다. 그 판정은 보존한다.
- **다시 만들기 상한을 원래 편집 요청마다 2회로 올렸다.** 같은 차례 합치기는 유지하고, 상한을 다 쓴 뒤에는 기존 bounded fallback을 쓴다(fallback 정확성은 연속성 성공이 아니다).
- 해제 대기 중 탐색(S3)에도 최신 목표 다시 만들기를 넓힌다. 허용 파일은 `ProjectStore.swift`, `CoverContinuitySelfTest.swift` 두 개다.
- **계속 승인(같은 날):** 승인 범위 안의 일상적 결함(컴파일·타입·actor 격리 오류, 확인된 검증 도구 결함, 승인 설계 안의 국소 구현 결함)은 승인 없이 고친다. 확인된 원인을 고친 뒤에만 다시 시도하고, 실패한 시도는 따로 보존한다. 예산은 추가 빌드 3회, 실행 주기 2회였다.
- **최종 검증 계속 승인(같은 날):** T244-03 앱을 그대로 써서 G4만 실행한다(빌드·소스 변경·G1 재실행 없음). 실행은 최대 2회이고, 두 번째는 활성화 실패 회복용으로만 허용했다.

**구현 [코드]:**
- `ProjectStore.swift`
  - 상한 `coverRegenerationLimit = 2`.
  - 덮개가 해제를 기다리는 동안 온 탐색: 그 덮개가 아직 이 기다림을 소유하면(요청 번호·프로젝트 회차·해제 목표) 내리지 않는다. main queue에 재목표 작업 하나를 예약한다(`phase=releasePending`, 같은 차례 탐색은 합쳐짐).
  - 실행 때 소유를 다시 확인하고 최신 재생 헤드로 다시 만든다. 이때 진행 중 재구성은 버려진다.
  - 무대 회차가 그대로이므로 1000 ms 상한은 재설정·연장되지 않는다.
  - 상한을 다 쓰면 `cover.fallback … exhausted=true`를 기록하고 기존처럼 내린다.
- `CoverContinuitySelfTest.swift`(v5, 19개 유지)
  - S2b 기준 시각을 Delete `begin`으로 바꿨다. 보낸 키에 묶였는지는 KeyMatch 정수 나노초 규칙의 `deleteAnchor`로 확인한다.
  - S3·S3d 계약을 새 동작에 맞췄다.
  - S3d 안에 따로 이름을 붙인 `exhaustion` 하위 사례를 넣었다.

**시도와 결과 [관측] — 모든 시도의 판정을 기록 그대로 보존한다:**
- **빌드 1차** (`Results/SpExportE4d-ContinuityPackage-T244-01/`): BUILD FAILED, exit 65, 오류 1개(`CoverContinuitySelfTest.swift:995`). 중첩 함수 `unpublished()`가 main actor 격리를 벗어났다.
- **빌드 2차** (`…-T244-02/`)
  - 수정: `@MainActor`를 붙였다.
  - BUILD SUCCEEDED, 경고 41/31(T240 대비 새 경고 0).
  - 1주기 G1 PASS(대조기 109/109, 40/40, blank 0), G2 PASS, G3 COMPLETE.
  - G4 v5: 412검사(PASS 307, RECORD 92, FAIL 1, NOT_EXERCISED 12). S3 blank 0/0, S3d 상한 안 blank 0/0, exhaustion blank 7/3 RECORD, 디코드 22/22.
  - **S2b P1 `deleteAnchor` FAIL은 검증 도구 결함이다.** Double 비트를 그대로 비교했기 때문이다.
- **빌드 3차** (`…-T244-03/`)
  - 수정: S2b 귀속을 KeyMatch 정수 나노초로 비교하게 했다.
  - BUILD SUCCEEDED, 경고 차이 0.
  - 2주기 G1 PASS(109/109, 40/40, blank 0), G2 PASS, G3 COMPLETE.
  - G4 **ACTIVATION_FAILED**: 10초 관문 동안 Chrome이 앞에 있었다. 시나리오는 하나도 실행되지 않았다.
- **최종 G4** (`…-T244-04/`, T244-03 앱 그대로, 실행 1회, 회복 실행 미사용)
  - 활성화: 준비 관문 READY 75.5 ms(활성화 요청 0). 앞 창이 앱 PID이고, key/main 창이 편집기이며, 단축키를 받을 수 있었다. 대조기 109/109.
  - **검사 413개: PASS 318, RECORD 95, FAIL 0, NOT_EXERCISED 0.** 시나리오 19/19가 실행됐다(18 PASS, S11 RECORD는 색 기록 설계). H3 PASS.
  - **S2b**(P1·legacy): `deleteAnchor` PASS(begin·consumed 1개씩, 같은 ts 비트, localMonitor, mods 0, begin 먼저). 편집 겹침이 실제로 일어났다. 타임라인 즉시 재검증, 오래된 활성화·설치 없음, undoUndo 디코드 100, blank 0.
  - **S3**: 해제 대기 중 다시 만들기 90→200, **blank 0/205**(두 경로), 1000 ms 상한 재설정 없음, 오래된 재구성 폐기, 디코드 200.
  - **S3d**(상한 안): 다시 만들기 2회(210→260), **blank 0/121**(두 경로), 디코드 260.
  - **exhaustion**: 상한 2, `exhausted=true` fallback, 최종·디코드 300. 노출 blank는 6/2로 RECORD(부정 관측)이며 연속성 성공이 아니다.
  - 그 밖: 디코드 번호 22/22. S5b 소리 전용 184(proxy 적용 불가), S6 설계상 시간 초과 뒤 10, S7 주입 실패 뒤 9는 기존과 같은 RECORD다.

**판정 [관측 경계]:**
- 실제 실행으로 확인한 범위: T244-03 앱의 S2b 정정, S3·S3d 상한 안 연속성(blank-proxy 0), 상한 2와 소진 fallback.
- 생성 fixture와 DEBUG 자체 검사, 이 Mac에 한한다.
- 물리 화면, 보편적 연속성, 교정 수락은 주장하지 않는다.
- 교정 ACCEPTANCE_PENDING, P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED. 이전 판정(T235/T238/T243, T244-02 FAIL, T244-03 ACTIVATION_FAILED)은 바뀌지 않았다.

**남은 위험:**
- 해제 대기 단계의 상한 소진 경로(`phase=releasePending exhausted=true`)는 구현됐지만 실행되지 않았다.
- 상한 소진 뒤 fallback은 덮개를 내리므로 blank 노출이 있다(6/2).
- 디코드 시간에는 상한이 없다.
- exhaustion의 DEBUG 보류가 걸리지 않을 수 있다. 자연 지연이 창을 덮은 경우이며, 차례 증거 guard가 이를 확인한다.
- 출시 차단: 실제 소유자 영상 수동 확인(별도 승인), 교정 수락.

**다음(제안, 승인 필요):** 소유자 수동 확인 묶음과 교정 수락 검토를 하나로 묶는다. 해제 대기 단계 소진 경로의 검사 추가는 별도 범위로 판단한다.

**저장공간:** 관리 저장공간은 33,651,584 KiB(약 32.09 GiB)다. 최종 G4 폴더로 약 +655,700 KiB가 늘었고, 대부분 fixture 작업 사본이다. 30 GiB 조사선은 넘었고 35 GiB 소유자 검토선보다는 낮다. 정리 후보 평가는 읽기 전용으로만 했다(`…-T244-02/storage-assessment-pre-g4.txt`). 아무것도 지우거나 옮기지 않았다.

### 0.71 합치기 실행 검증 — G1 PASS, G4 v4 실행 (task 243, 2026-12-07/08) [G1 PASS · G4 17 PASS / S2b 도구 결함 FAIL / S11 RECORD · ACCEPTANCE_PENDING]

**소유자 결정(2026-12-07).**
- T241/T242의 PREPARATION_FAILED·NOT_RUN을 보존한다.
- **HIDIdleTime 출시 관문을 없앴다.** 처음 20초 준비 지연은 유지하고, HIDIdleTime은 참고 기록으로만 남긴다. 값이 낮다는 이유만으로 출시를 막지 않으며, 별도의 HID 조사는 하지 않는다.
- **새 개발 방식:** 이후 작업은 명시적으로 승인된 조건부 경계 안에서 조사·구현·guarded 빌드·자동 검증을 한 작업으로 묶는다. 그 안의 일상적 전환에는 따로 승인을 받지 않는다. 다음은 계속 소유자 승인이 필요하다: 큰 제품 변경, 데이터 호환 결정, 파괴적 작업, 출시 수락.
- 이 작업 자체는 빌드·소스 변경 0이다.
- 증거: `Results/SpExportE4d-CoalescedSeekVerify-T243-01/`.

**준비와 무결성 [관측]:**
- 세 번의 사전 점검(G1 직전, G4 직전, 사후)이 모두 PASS였다.
  - candidate240b 20/20, T240 스냅숏 336, git status 26, staged 0
  - 실행 파일 `9ce30a1b…`·dylib `6b10c277…` 일치, codesign strict, entitlements = T240
  - manifest T192–T242 불일치 0
- fixture는 T223 `br-`(G1·G4)와 T235 `fr-`(G4, 진행 판정 뒤)를 새로 복사했다. 해시는 기록과 같고, 보관된 검증 출력은 34개 PASS다.
- 세션마다 한국어로 소유자 준비 확인을 받았다.
- HIDIdleTime(참고): G1은 지연 전 7.06초·출시 27.25초, G4는 7.30초·27.48초.
- uptime 87,153–87,502초. 보고된 위험 구간 밖이다(안전 주장 아님).

**대조기·G1·G2·G3 [관측]:**
- 대조기 109/109 PASS(T234 이름 목록과 같고, T238 행과도 같음). READY까지 73.4 ms, V probe consumed. pid·frontmost·편집 창·first responder 정상.
- **G1 v2 PASS:**
  - 40/40 NOT_REPRODUCED, KEY_EVENT_VERIFIED 40, blank 0, 세션 실패 0, trace 손실 0
  - 세대 +1/+2 정확 40, g0+2에서 재구성·설치 각 1회 40
  - release ready 40, timeout 0
  - v1RuleOutcome INCOMPLETE 40은 별도 기록이다.
- **G2 PASS:** 요청·활성화 40/40, 재생성·거부·fallback 0. task 240 trace 종류(retarget·coalesce·revalidate)는 보통 편집에서 0이다.
- **G3 COMPLETE:** 모든 지표가 T235–T238 범위 안이다. deadline `noop` 5건은 ready 해제 뒤 현재 token이 발동한 것으로 RECORD다.
- 진행 판정 PASSED를 G4 준비 전에 기록했다(`analysis/progression-gate.txt`).

**G4 v4 [관측]:** 검사 355개(PASS 262, RECORD 87, INCOMPLETE 2, FAIL 4). 시나리오 19개 중 PASS 17, FAIL 1(S2b), RECORD 1(S11). H3 요약은 따로 PASS다.
- **S3c PASS(두 경로):**
  - 같은 차례 합치기가 실제로 일어났다: 재목표 하나 예약, 260이 합쳐짐, 260으로 한 번 실행
  - 210 디코드·활성화 없음, 다시 만들기 1회(260), fallback 0
  - blank 0/121(T238 7/2), 디코드 260, ready 해제
- **S3d:** fallback 정확성은 PASS다. 다른 차례가 증명됐고, 다시 만들기 1회 뒤 fallback(seek), 쓸모없는 활성화 0, 디코드 260이다. 연속성은 **부정**이다: blank 7/118(P1), 2/121(legacy).
- **S2b(FAIL 4·INCOMPLETE 2) = 검증 도구 결함, 제품 실패 아님:**
  - splitDelete 검사는 Delete 키의 `consumed` 기록을 기준 시각으로 쓴다. 이 기록은 처리기가 끝날 때(begin 뒤 12.5–13 ms) 남는다.
  - 즉시 재검증은 처리기 안에서 동기로 begin 뒤 0.35–0.37 ms에 일어나 기준보다 앞선다. 그래서 "기준 이후" 조건에 걸리지 않았다.
  - 원시 trace에서 확인한 사실(`analysis/s2b-anchor-analysis.txt`):
    - 완료 거부 0
    - 재검증 → 다시 만들기 → 활성화가 이어지고, 재구성 시작보다 덮개가 먼저 섰다
    - blank 0, ready 해제
  - undoUndo는 두 경로 모두 디코드 100, 현재 항목, applied==generation, 표시 시각 일치로 PASS다.
  - 앱 판정은 그대로 둔다.
- **S2c PASS:** 즉시 재검증, 다시 만들기 1회, 디코드 160, blank 0.
- **S3b PASS:** 90→200, blank 0, 디코드 200.
- **S3 PASS:** 덮개 내리기. 노출 blank 10/4가 남는다(사용자에게 보일 수 있는 깜빡임).
- **S5a PASS.** **S5b PASS:** 실제 audioOnly 해제에 도달했다(P1 플래그 켜짐, hasVideo=false, 영상 트랙 없음). 들리는지는 관측하지 않았다.
- **S6/S6b PASS:** 의도한 timeout 1010.9 ms, 오래된 deadline 무시. S6 밖의 최대 덮개 유지는 660 ms다.
- 디코드 번호 18/18 PASS(디코드 출력이지 물리 화면이 아님).
- S9/S10 전이 구간과 S11 색 첨부·덮개 속성은 RECORD다. 색 공간·ICC가 없는 것은 "absent"로 적었다.

**실행·자원:**
- G1: PID 90164, 36.1초, 최대 트리 519,216 KiB.
- G4: PID 91412, 47.7초, 395,168 KiB.
- guard 정지 0, crash 0.
- 관리 저장공간 29,882,572 KiB(약 28.50 GiB, +973,968 KiB). 30 GiB 조사 기준 아래다.

**남은 문제:**
- 제품: S3 덮개 내리기와 S3d 차례가 다른 재탐색 fallback에서 생기는 노출(연속성 부정 증거).
- 미해결: 디코드 시간 상한, 물리 화면 확인, 교정 수락(ACCEPTANCE_PENDING).
- 도구: S2b 기준 시각 결함.
- 유지:
  - P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED
  - L-4 MEASURED_RECORD, CIContext NON_SHARED
  - 검은 화면 원인 UNCONFIRMED, D-020 불변, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED
  - 화소·색 실패 4개, A7, A14, 감사 의무
  - T241/T242 PREPARATION_FAILED/NOT_RUN

**다음 묶음 작업(제안, 승인 필요) — "연속성 마무리 패키지":**
1. 허용 파일:
   - `CoverContinuitySelfTest.swift`: S2b 기준 시각을 Delete `begin` 기록으로 고친다. 기대값은 바꾸지 않는다.
   - `ProjectStore.swift`: S3/S3d 노출 축소 설계 중 소유자가 고른 안만 넣는다.
2. 정적 검토 → guarded DEBUG 빌드 최대 1회 → G1 1회 → 자동 진행 판정 → G4 1회(최대 2세션, 각 ≤ 600초).
3. 진행 조건: 정적 검토 PASS, 빌드 성공·새 경고 0, 대조기 109/109, G1 완전 PASS.
4. 멈춤 조건: 컴파일 실패, guard 정지, 무결성 불일치, G1 실패. 이때 수리·재시도는 하지 않는다.
5. 출시 차단 요소(필수)와 선택 진단을 나눈다.
   - 필수: S3/S3d 노출 정책 결정, 실제 소유자 영상 수동 확인(별도 승인), 교정 수락.
   - 선택: S9/S10 정확한 사건 시각 훅, S11 색 판정.

### 0.70 합치기 실행 검증 재시도 — 준비 관문 재미충족 (task 242, 2026-12-07) [PREPARATION_FAILED · 앱 실행 0 · matcher/G1–G4 NOT_RUN]

**승인 범위.** 소유자가 2026-12-07에 task 241의 PREPARATION_FAILED·NOT_RUN 결과를 수락했다. 그리고 다음을 승인했다:
- 같은 실행 계약으로 task 241을 다시 수행(세션 최대 2회, 같은 HIDIdleTime 관문)
- T241 G1 fixture 복사본의 읽기 전용 재사용 평가
- 관문이 다시 실패하면 즉시 멈춤

증거: `Results/SpExportE4d-CoalescedSeekVerify-T242-01/`.

**사전 점검 [관측]:** pre-prep, pre-launch-g1, post-run 모두 PASS였다(`preflight242.zsh` = preflight241 + T241 manifest).
- candidate240b 20/20, T240 스냅숏 336, git status 26, staged 0
- T240 실행 파일·dylib 해시 일치, codesign strict, entitlements = T240
- manifest T192–T241 불일치 0. T241 manifest SHA-256 `de4817a8…`는 보존됐다.
- G4 v4 목록은 19개(H3은 요약 행)다.

**fixture 재사용 판단** (`analysis/fixture-reuse-decision.txt`): T223 원본과 T241 복사본의 해시는 같다(3/3). 그러나 읽기 전용 재사용은 안전하게 성립하지 않는다고 판단했다.
- self-test는 `<실행 폴더>/sources/<파일>`을 읽고 결과 JSON을 실행 폴더에 쓴다. 그래서 T241 폴더를 넘길 수 없다.
- 앱은 App Sandbox 안에서 돌고 `open`으로 넘긴 폴더에만 권한을 받는다. symlink 대상이 그 범위 밖일 때 읽기가 성공하는지는 실행 전에 확인할 수 없다. 실패하면 유일한 G1 세션을 잃는다.
- 그래서 T223 원본에서 새로 검증한 복사본을 썼다(약 325,956 KiB, 절약 0). T241 복사본은 쓰지 않았고 실행 뒤에도 그대로다.

**준비 관문 [관측]** (`analysis/preparation-gate-g1.txt`):
- 소유자에게 한국어로 준비 확인을 받고(키보드·마우스·트랙패드·원격 입력 금지 안내 포함) 14:38:33Z에 시작했다.
- 시작 시 HIDIdleTime은 8.363초였다. 20초 지연 뒤 0.5초 간격으로 77회 관측했다.
- 최대는 10.100초(60.384초 시점)로 기준 20초에 못 미쳤다. 1초 미만 관측이 36/77, idle 재시작이 19회였다.
- 관측에서 추정한 입력 시각(준비 시작 기준):
  - 지연 끝 무렵 19.6초쯤
  - 20.9–23.7초에 여러 번
  - 34.4–50.3초에 여러 번
  - 마지막 입력은 약 50.3초
- 60초 한도에서 **PREPARATION_FAILED**로 판정했다. 앱을 실행하지 않았고, 우회·재시도는 하지 않았다. 입력의 출처는 추정하지 않는다.
- uptime 53,475–53,537초, 위험 구간 밖(안전 주장 아님). memory pressure 정상.

**결과:** 대조기, G1, G2, G3, G4는 모두 NOT_RUN이다. 진행 판정에 도달하지 않았고 G4 fixture는 복사하지 않았다.
- task 240 교정(합치기, 즉시 재검증, G4 v4)의 실행 증거는 여전히 없다. ACCEPTANCE_PENDING을 유지한다.
- 실패는 준비 관문 단계이고, 제품 실패도 검증 도구 실패도 아니다.

**사후 무결성:** T242·T241 복사본과 T223 원본 불변, 앱·log 프로세스 0, crash 0. 관리 저장공간 28,908,604 KiB(약 27.57 GiB), T241 대비 +325,956 KiB.

**유지:**
- T241 PREPARATION_FAILED/NOT_RUN
- T235/T238 판정 불변, T238 S3/S3c 부정 증거 보존
- P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED
- L-4 MEASURED_RECORD(성능 수락 PENDING), CIContext NON_SHARED
- 검은 화면 원인 UNCONFIRMED
- D-020 불변, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED
- 화소·색 실패 4개, A7, A14, 수명 주기·G4 guard 감사 의무

**가장 작은 다음 작업(제안, 승인 필요):** task 243은 별도의 읽기 전용 HIDIdleTime 조사다. 이번 작업에서는 하지 않았다.
- 앱을 실행하지 않고, 정해진 시간 동안 `ioreg` IOHIDSystem의 HIDIdleTime(과 읽기 전용으로 볼 수 있는 HID 속성)을 0.5초 간격으로 관측한다.
- 소유자가 입력하지 않는 구간에서 idle 재시작이 생기는지 기록한다.
- 입력 장치 연결 해제, 권한·설정 변경, 우회는 하지 않는다. 출처를 단정하지 않는다.
- 그 결과를 보고 실행 검증(task 241 계약)의 다음 시도를 따로 승인받는다.

### 0.69 같은 차례 탐색 합치기 실행 검증 — 준비 관문 미충족 (task 241, 2026-12-07) [PREPARATION_FAILED · 앱 실행 0 · matcher/G1–G4 NOT_RUN]

**승인 범위.** 소유자가 2026-12-07에 다음을 수락했다: task 240의 구현·정적 검토·빌드, 강화된 S2b/S2c 기대값, 표본 구간 overlay 전이. 그리고 다음을 승인했다:
- HIDIdleTime 준비 관문을 둔 앱 세션 최대 2회
- G1 v2 1회, G2/G3 평가, 조건부 G4 v4(19개) 1회
- T223/T235 fixture 재사용

빌드·소스 변경·재시도·fixture 생성은 없다. 증거: `Results/SpExportE4d-CoalescedSeekVerify-T241-01/`.

**사전 점검 [관측]** (pre-prep, pre-launch-g1, post-run 모두 PASS, `preflight241.zsh`):
- candidate240b 20/20, T240 소스 스냅숏 336 불일치 0, git status 26, staged 0
- T240 실행 파일 `9ce30a1b…`·dylib `6b10c277…`, codesign strict OK, entitlements = T240
- manifest T192–T240 불일치 0, frozen V3.2 0, memory pressure 정상
- G4 v4 목록: 소스 `scenarioInventory` 19개 = 승인 목록, H3은 목록에 없는 요약 행, 바이너리에 `covercontinuity-v4`가 있다.
- T240 manifest 제외 감사(`analysis/t240-manifest-exclusion-audit.txt`):
  - 제외 대상은 `tmp/` 30개(SwiftPM lock 3, 컴파일러 macro 확장 26, 빈 표시 파일 1)와 `build.xcresult/` 7개, 그리고 manifest 자신이다.
  - 빌드 부산물이고 증거 입력이 아니다. 앱 해시·build.log·소스 스냅숏은 manifest에 들어 있다.
  - 빌드 시점 해시가 없다는 한계가 있다. 이번에 보충 해시 37개를 기록했지만, 이는 지금부터의 내용만 증명한다.

**준비 관문 [관측]** (`analysis/preparation-gate-g1.txt`):
- 사전 점검 직후 소유자가 한국어 준비 확인에 "준비 완료"로 답했다(14:25:49Z 무렵). 20초 지연 뒤 0.5초 간격으로 77회 관측했다.
- HIDIdleTime 최대는 8.168초였다(기준 ≥ 20초). 1초 미만 관측이 50/77이었고, idle 값이 감소한 횟수(HID 활동이 기록된 횟수)는 22회였다.
- 60초 한도에서 **PREPARATION_FAILED**로 판정했다. 앱을 실행하지 않았고, 우회·반복 준비·재시도도 하지 않았다.
- HID 활동의 출처는 추정하지 않는다.
- uptime은 52,712–52,773초로 보고된 위험 구간 밖이었다(안전 주장 아님).
- 이 관문은 T238 G4 출시 때 관측된 HIDIdleTime 11.3초 같은 준비 중 입력을 출시 전에 걸러내려는 것이었다. 첫 적용에서 실제로 출시를 막았다.

**결과:** 대조기, G1, G2, G3이 모두 NOT_RUN이다. 진행 관문에 도달하지 않았으므로 G4 fixture는 복사하지 않았고 G4는 NOT_RUN이다.
- 그래서 S3c 합치기, S3d fallback/연속성, S2b/S2c 즉시 재검증, undoUndo frame 100, S5b audioOnly 도달, S6/S6b, S9/S10/S11 관측은 모두 미확인이다.
- 이것은 제품 실패도 검증 도구 실패도 아니다. 실행 증거가 없는 것이다.

**사후 무결성:** fixture 복사본과 T223 원본 불변, 앱·log 프로세스 0, crash 0. 관리 저장공간은 28,582,648 KiB(약 27.26 GiB)로, T240 대비 +325,972 KiB이며 대부분 G1 fixture 복사본이다.

**유지:**
- task 240 교정 ACCEPTANCE_PENDING
- T235/T238 판정 불변, T238 S3/S3c 부정 증거 보존
- P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED
- L-4 MEASURED_RECORD(성능 수락 PENDING), CIContext NON_SHARED
- 검은 화면 원인 UNCONFIRMED
- D-020 불변, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED
- 화소·색 실패 4개, A7, A14, 수명 주기·G4 guard 감사 의무

**가장 작은 다음 작업(제안, 승인 필요):** task 242는 task 241 실행 계약을 그대로 새 증거 폴더에서 다시 수행하는 것이다.
- 같은 관문(20초 지연, ≥ 20초, 60초 한도, 미달이면 출시하지 않음), 세션 최대 2회
- 준비 확인 전에 소유자가 입력 장치를 쓰지 않을 조건을 직접 마련한다.
- 관문 기준을 바꾸거나 우회하는 것은 이 제안에 포함되지 않는다.
- G5, A-010, 자막 진단 빌드, 실제 영상 수동 확인은 별도 승인이다.

### 0.68 같은 차례 탐색 합치기와 G4 v4 검증 정교화 (task 240, 2026-12-07) [구현 · 정적 검토 PASS · BUILD_SUCCEEDED · 새 경고 0 · 실행 0 · ACCEPTANCE_PENDING]

**승인 범위.** 소유자가 2026-12-07에 task 239 조사·설계를 수락했다. 승인 내용:
- §0.67의 1(a) 같은 차례 탐색 합치기
- 다시 만들기 상한 1회 유지
- 타임라인 변경 즉시 재검증
- S3의 덮개 내리기 유지, 디코드 시간 상한 보류
- S3c/S3d·S2b·S5b 검증 정정, 색·overlay DEBUG 관측
- task 241용 준비 HIDIdle 절차
- 조건부 guarded DEBUG 빌드 1회

실행 검증은 하지 않았다. 증거: `Results/SpExportE4d-CoalescedSeekBuild-T240-01/`.

**A. 제품 변경 (`ProjectStore.swift`만, 소스 해시 `ed8c07d4…`)**
- **합치기 [소스]:**
  - 디코드 중인 편집 덮개가 다시 만들 수 있는 상태(상한 미만, 재생·끌기 아님)에서 다른 프레임으로 탐색되면, 바로 다시 만들지 않는다. 대신 그 요청에 재목표 번호를 기록하고 `DispatchQueue.main.async` 작업을 정확히 하나 예약한다(`cover.retargetScheduled`).
  - 예약이 실행되기 전의 탐색은 재생 헤드만 바꾸고 `cover.coalesce`로 기록된다. 대상은 저장하지 않고, 예약이 실행될 때의 재생 헤드를 쓴다.
  - 예약 실행(`applyCoverRetarget`)은 다음이 모두 맞을 때만 동작한다:
    - 재목표 번호와 요청 번호가 같다(`stillRequest`)
    - 프로젝트 회차가 같다
    - 활성화·거부 전이다
  - 아니면 `cover.retargetDiscard`로 기록하고 아무것도 하지 않는다. 동작하면 task 237의 `followSeekNow`로 처리한다: 같은 프레임이면 다시 묶기, 상한 안이면 다시 만들기, 아니면 fallback.
- **합치기 경계 [소스]:** 예약 블록이 실행되는 순간이다.
  - main queue는 직렬 FIFO이고, 지금 실행 중인 main-thread 작업이 끝나기 전에는 블록이 실행되지 않는다. 그래서 같은 차례의 연속 호출은 항상 합쳐진다.
  - 다른 main-actor 작업과의 순서에는 기대지 않는다. 디코드가 먼저 끝나면 기존 거부 → 다시 만들기(최신 재생 헤드)가 처리하고 예약은 버려진다.
- **즉시 타임라인 재검증 [소스]:** `timelineChanged()`가 재생 헤드를 맞춘 직후, 자기 세대를 올리기 전에 `revalidateCoverForTimelineChange()`를 부른다.
  - 아직 띄우지 않은 덮개가 있고 상한 안이면, 지금 타임라인으로 다시 만든다(`cover.revalidate`, `cover.regenerate reason=timeline`). 같은 프레임에서도 그렇다.
  - 이때 직접 재구성은 건너뛰고, 다시 만든 요청의 콜백이 재구성한다. 다시 만들기의 세대 증가는 진행 중 재구성을 버린다.
  - 따라서 상한 안에서는 덮개 없는 직접 재구성이 먼저 설치되는 경쟁이 없다. 상한 밖이거나 다시 만들 수 없으면 기존 경로(완료 시 거부 → fallback, 노출 가능)다.
- **유지:**
  - 원래 요청마다 다시 만들기 최대 1회, 그 뒤 기록된 fallback
  - 다른 차례 탐색의 동작, S3 해제 대기 중 탐색의 덮개 내리기(다시 만들기 없음)
  - 1000 ms 덮개 상한, 재생 헤드 즉시 갱신, 정확한 최종 탐색, 재생 의도, 보통 편집 세대 의미
  - 새 시간 간격·sleep·대기열·시간 정책 없음. 디코드 시간 상한은 없고, 그 위험은 유지된다.
- **취소·소유:** 다음 경우 예약 블록은 아무것도 하지 않는다.
  - `dropStill`(Esc, 프로젝트 교체, 탐색 fallback, 이미지·빈 타임라인)이 `pendingCover`를 지운 경우
  - 덮어쓰는 편집이 새 요청을 만든 경우
  - 끌기 중인 경우(`gestureBase`)
  - 재생 중이면 다시 만들 수 없으므로 fallback이다(task 237과 같음).

**B. 검증 변경 (`CoverContinuitySelfTest.swift`만, 해시 `31580bca…`; schema `covercontinuity-v4`, 19개 시나리오)**
- **S3c(같은 차례):** 80→210→260을 연속 동기 호출로 보낸다(그 사이 await 없음). 첫 디코드는 보류(≤ 400 ms)한다.
  - 같은 차례였다는 증거: 첫 탐색 때 예약되고, 둘째 탐색이 같은 번호로 합쳐지며, 두 탐색 사이에 예약 실행·다시 만들기가 없다.
  - 기대: 다시 만들기 1회(대상 260), 210 디코드·활성화 없음, 260 덮개 활성화, ready 해제, fallback 0, 쓸모없는 활성화·stale install·timeout 0, blank 0, 최종 260과 디코드 260.
  - 판정을 바꿔 쓴 것이 아니라 새 동작의 trace를 검사한다.
- **S3d(다른 차례, 새 항목):** 80→210 뒤 예약이 실행될 때까지(`cover.regenerate`) 검사가 멈춘다. 다시 만든 디코드(210)는 보류한다. 그 뒤 210→260을 보낸다.
  - 기대(task 237 동작 그대로): 다시 만들기 1회(210), 합치기 없음, fallback(reason seek), 80·210 활성화 없음, 최종 260과 디코드 260.
  - 노출 blank는 RECORD이고, 0이 아니면 부정 증거다. fallback의 정확성과 연속성은 따로 판정한다.
- **S2b splitDelete:** Delete의 타임라인 변경이 즉시 재검증되는지 확인한다.
  - `timelineRevalidatedImmediately`: revalidate 뒤 reason=timeline 다시 만들기가 있고, 첫 요청의 완료 거부는 없어야 한다.
  - `noUncoveredRebuildBeforeCover`: Delete 뒤 첫 활성화 전에 재구성 시작이 없어야 한다.
  - `firstRequestSuperseded`는 즉시 재검증도 대체 증거로 받는다.
- **S2b undoUndo:** 최종 재생 헤드를 100으로 옮겼다(130은 fixture의 의도된 검정 구간 120–149).
  - `latestFrame`은 출력 소유가 맞을 때만 판정한다: 지금 항목의 출력, applied == generation, 표시 시각 == 재생 헤드 시각.
  - 검정 구간 프레임이면 NOT_ESTABLISHED다(무늬가 없다는 것은 번호 증거가 아니다). 400 ms 보류 계약과 S4 검정 프레임 검사는 그대로다.
- **S2c:** `timelineRevalidated`는 이제 즉시 재검증을 요구한다. 늦은 완료 거부는 FAIL이다.
- **S5b:** load 사전 조건만 소스 의미로 정정했다.
  - 조건: P1 플래그 켜짐, 이 load의 `rebuild.install` hasVideo=false, 경로 `legacyFlagDisabled`, 지금 항목에 영상 트랙 없음.
  - audioOnly 해제 기대와 라우팅·planner는 그대로다.
- **S11:** 다음을 RECORD로 기록한다. 없는 키는 "absent"로 적고 기본값을 가정하지 않는다. 허용 오차, 기준 선택, 색 교정은 없다.
  - 출력 buffer: pixel format, primaries/transfer/matrix/CGColorSpace/ICC 첨부
  - 덮개 CGImage: 크기, bpc/bpp, bytesPerRow, alpha/bitmap info, 색 공간
  - 원 바이트 평균: 원본 좌표 배경 x 520–599, y 395–454, 변환 없음
- **S9/S10(S5b 포함):** 표본마다 다음 model 레이어 상태를 기록하고, 바뀔 때마다 [이전 표본, 이 표본] 구간으로 남긴다.
  - 자막: sync 레이어 부착, host hidden/opacity, 내용 있는 레이어 수
  - Spectrum: canvas hidden/opacity, 보이는 내용 레이어 수
  - 이것은 사건 시각이 아니고 물리 화면도 아니다. 자막 표시는 항목 시각에 묶인 opacity 애니메이션이라 관측하지 않는다.
  - 정확한 사건 시각 훅은 ContentView·PausedSpectrumOverlay 변경이 필요해 넣지 않았다(범위 최소화).
- **목록(19):** S1 S2 S2b S2c S3 S3b S3c S3d S4 S5a S5b S6 S6b S7 S8 S9 S10 S11 S12, 그리고 H3 요약.

**C. 정적 검토와 빌드 [관측]**
- 정적 검토 PASS(26항목, `static-review/STATIC-REVIEW-T240.md`). 검토 중 수정 1건이 있었다: `coverFollowSeek`의 Release 미사용 바인딩. 이전 후보·스크립트는 보존하고 `240b` 사본을 썼다(`NOTE-script-copies-T240.txt`).
- guarded DEBUG 빌드 1회(`drive240b.zsh`, T237 절차):
  - **BUILD SUCCEEDED**, exit 0, 오류 0, 219 s
  - 컴파일러 최대 RSS 1,268,176 KiB(1280 MiB 한도의 약 97%), 트리 최대 1,927,856 KiB, 동시 컴파일러 최대 1, guard 정지 0
- 경고: raw 41 / 고유 31로 T237과 같다. 정규화 diff 0. ProjectStore의 위치 이동 2건(2953→3018, 4079→4144, +65줄)은 같은 문구·같은 열이다. **새 경고 0.**
- 산출물:
  - 실행 파일 `9ce30a1bea29eccc82ea3f1ba2e6788fba9d182394c7cfc594c1c48d601483d6`
  - debug.dylib `6b10c277bdc504faacb82fb6fba8280f31048efbea9a5a64c7b1da7d3d2f0988`
  - codesign strict OK, entitlements = T237
- 포함 확인: v4 문자열, 새 trace 종류 5개, 새 검사 이름, 새 함수 기호가 있다. 대조기(KeyMatchRegression/Corpus)·BlankRepro v1/v2·LaneSelfTest 기호 수와 L-4 문자열은 T237과 같다.
- 빌드 뒤 무결성:
  - candidate240b 20/20, 빌드 소스 스냅숏 336 OK, git status 26, staged 0
  - T237 앱 보존, manifest T223/T235/T237/T238/T239 불일치 0, frozen V3.2 0
- 저장공간: 28,256,676 KiB(약 26.95 GiB, +435,796 KiB).
  - 예측 정정은 새 기록 `storage-forecast-T240.txt`에 둔다: T239 기준 1주기 약 27.86, 2주기 약 29.19, 3주기 약 30.52 GiB.
  - T239 기록은 그대로 둔다.

**D. task 241 실행 계약(제안, 별도 승인 필요)**
- T240 앱을 사용하고, T223/T235 fixture를 재사용한다(생성 없음).
- 세션마다:
  - 대조기 109/109
  - 기존 10초 키보드 준비 관문
- G1 v2: 40/40 완전 NOT_REPRODUCED, 보통 편집 blank·timeout 0.
- G2: 소유·순서·해제 정확성.
- G3: 비교 가능한 시간 기록.
- 게이트 통과 시 G4 v4 전체 1회.
- **세션마다 준비 절차(승인된 향후 절차):**
  1. 소유자 준비 확인을 받는다.
  2. 처음 20초 준비 지연을 유지한다.
  3. 출시 직전에 HIDIdleTime ≥ 20 s를 요구한다. 준비 대기는 전체 최대 60 s다.
  4. 미달이면 출시하지 않고 준비 실패로 기록한다.
  5. 실제 idle 관측과 출시 시각을 기록하고, HID 활동의 출처는 추정하지 않는다.
- 세션 ≤ 600 s, guard는 기존 값 그대로다.

**E. 남은 위험과 한계**
- 실행 검증이 없다. 합치기·즉시 재검증의 실제 동작, S3c blank 0, S3d 노출, S2b frame 100, S5b audioOnly 도달은 모두 미확인이다.
- 디코드 시간 상한 없음(유지). 상한 밖 타임라인 변경과 다른 차례 반복 탐색은 노출 가능(S3d).
- S3 덮개 버림 노출(T235 8/5, T238 10/5)은 유지된다.
- 레이어 전이는 표본 경계다. 색 첨부는 관측일 뿐 정확성 판정이 아니다.
- G4 guard 집행 불일치는 미해결이다. 컴파일러 RSS 여유가 작다(약 3%).

**유지:**
- P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED
- L-4 MEASURED_RECORD(성능 수락 PENDING), CIContext NON_SHARED
- 검은 화면 원인 UNCONFIRMED, **Preview correction ACCEPTANCE_PENDING**
- T235/T238 판정 불변, T238 S3/S3c 부정 증거 보존
- D-020 불변, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED
- 화소·색 실패 4개, A7, A14, 수명 주기·G4 guard 감사 의무 보존
- G5, A-010, 자막 진단 빌드, 실제 영상 수동 확인은 별도 승인이다.

### 0.67 반복 탐색 연속성과 남은 G4 증거 설계 (task 239, 2026-12-07) [읽기 전용 · 설계 제안 · 구현 없음]

**범위.** 소유자가 2026-12-07에 task 238 관측과 과거 판정을 수락했다. S3b 교정 성공도 시험한 범위 안에서 수락했다.
- 이번 작업은 읽기 전용 원인 분석, 설계, 문서다. 소스 변경, 빌드, 실행, fixture 생성은 하지 않았다.
- 표시: [소스] 소스로 확인, [관측] 보존된 T238 실행 기록, [가설] 가설, [제안] 설계 제안.
- 증거: `Results/SpExportE4d-ContinuityDesign-T239-01/`. 분석 전후 무결성 점검 PASS(고정 소스 20/20, T237 스냅숏 0/336, 실행 파일·dylib, manifest T192–T238, git status 26, staged 0).

**A. S3c 노출의 정확한 경로 [관측 + 소스]** (`analysis/s3-s3c-trace.txt`, 명령 기준 µs, P1)
1. Split → `cover.decodeBegin frame=80`(2.2 ms), 세대 150, 요청 55.
2. 22.27 ms에 탐색 80→210. `coverFollowSeek`가 바로 다시 만든다(`cover.regenerate count=1`, 요청 56, frame 210, 세대 151).
3. 22.47 ms에 탐색 210→260. 첫 탐색과 0.2 ms 차이로, 자체 검사가 같은 main-actor 차례에 연달아 부른 것이다. 상한에 닿아 `cover.fallback` → `dropStill("seekFallback")` → `interactive.end()`. 콜백 shown=false라 덮개 없이 `timelineChanged()`(세대 152)로 넘어간다.
4. 31.29 ms `replaceCall`, 32.28 ms `install`. 35.23 ms `host.ready ready=false`(새 항목은 아직 표시 준비 전), 35.42 ms `seekDone frame=260`.
5. 62.88 ms `host.ready ready=true`. **blank 구간은 38.1–62.2 ms**다(덮개 없음, 새 항목이 설치됐지만 표시 준비 전).
- legacy는 같은 순서이고, 설치 33.3 ms → 준비 43.2 ms(blank 35.7–39.7 ms)다.
- **원인 [소스]:** blank 대리 표본은 `!still && !(ready && item)`다. 노출은 덮개 없이 항목을 바꾼 뒤 새 항목이 표시 준비될 때까지 생긴다. 바꾸기 전에는 기존 항목이 그대로 보인다(blank 아님).
- 보류 훅은 불리지 않았다: 대체된 디코드 둘 다 띄우기 전에 token 검사에서 끝났다. 쓸모없어진 덮개 활성화는 0이다.

**B. S3 노출 [관측 + 소스]**
- 덮개(frame 90)가 24.8 ms에 활성화됐다. 해제 대기 중이던 75.9 ms에 탐색 90→200이 와서 `dropStill(reason: "seek")`로 덮개를 내렸다(프레임 정확성).
- 재구성은 의도적으로 400 ms 지연됐다. 441 ms 설치, 488 ms 준비 → blank 448.6–484.7 ms(10 표본). legacy는 5 표본이다.
- T235의 8/5와 같은 경로다. 이것은 의도한 교환(틀린 프레임을 띄우지 않음)이며 결함 판정은 하지 않는다.

**C. S3c 선택지 비교 [제안]** (순위순)

| 순위 | 선택지 | 최신 프레임 | 연속성 | 작업량·메모리 | 굶주림 | 복잡도·위험 |
|---|---|---|---|---|---|---|
| 1 | **최신 요청 합치기(coalescing)**: 띄우지 않은 디코드 중 탐색이 오면 같은 원래 요청 안에서 대상을 최신 재생 헤드로 바꾼다. 상한은 두 단계: (a) 같은 main-actor 차례의 탐색은 하나로 합쳐 다음 차례에 한 번만 시작, (b) 차례가 다른 재목표는 고정 횟수 N까지 | 항상 최신 | 덮개 유지 → 설치 전후 노출 없음(기대) | 재목표마다 진행 중 디코드 1개가 뒤에서 끝남(취소 없음) → 원래 요청당 최대 N+1 디코드 | N 뒤 fallback으로 끝남 | ProjectStore만, 작음 |
| 2 | 다시 만들기 상한을 2 이상으로 올림 | 최신 | 1과 비슷 | 상한만큼 | 상한으로 끝남 | 매우 작음. 같은 차례 탐색 묶음을 구별하지 못해 낭비 |
| 3 | fallback 때 기존 항목의 마지막 화면을 새 항목 준비까지 유지 | 준비 전까지 이전 프레임이 보임(새로 디코드한 덮개는 아님) | blank 제거(기대) | 출력 스냅숏 필요 | 없음 | 제품에 비디오 출력·스냅숏 경로 추가. 중간 |
| 4 | 최신 항목을 미리 준비한 뒤 교체(2중 player/layer) | 최신 | 가장 좋음 | 항목 2개 메모리 | 없음 | PlayerNSView·재생·KVO 소유 변경. 큼 |
| – | 지금의 경계 있는 fallback | 최신 | 설치→준비 노출(T238 7/2) | 최소 | 없음 | 변경 없음 |

- **권장(제안):** 1(a)를 먼저 한다. 시간 정책이 없고, T238 S3c 같은 같은 차례 연속 탐색을 노출 없이 처리한다.
  - 1(b)는 새 횟수 정책이므로 소유자 승인이 필요하다(제안값 N = 2, 원래 요청당 디코드 최대 3).
  - 3·4는 범위가 커서 이번 제안에 넣지 않는다.
  - 오래된 덮개로 blank를 감추지 않는다. 1은 언제나 최신 대상만 활성화하고, 기존 항목을 바꾸지 않은 채 두는 것은 덮개 활성화가 아니다.
- **상태 전이(제안):**
  - Idle → Decoding(req, original, target, retargets=0, regenerations=0)
  - Decoding + 같은 프레임 탐색 → 재연결(지금과 같음)
  - Decoding + 다른 프레임 탐색:
    - 같은 차례: target만 바꾸고 시작 예약이 이미 있으면 그대로
    - 다음 차례에 예약을 실행: 요청 번호 증가 → `beginStill` → 세대 증가(진행 중 재구성 버림)
    - 다른 차례이고 retargets < N: 재목표. retargets == N: Fallback
  - Decoding + 디코드 완료:
    - 유효하면 Activated
    - 쓸모없어졌으면(seek/timeline) regenerations < 1일 때 Regenerate, 아니면 Fallback
  - Decoding + 재생 시작·끌기·프로젝트 변경 → Fallback/Drop(지금과 같음)
  - Activated → 콜백 → ReleasePending → ready/audioOnly/timeout/seek drop(지금과 같음, 1000 ms 상한 그대로)
  - 예약은 token으로 소유한다. 예약 실행 때 pendingCover·요청 번호·프로젝트 회차를 다시 확인하고, 다르면 아무것도 하지 않는다.
- **유지:** 재생 헤드는 바로 갱신하고, 최종 탐색은 정확하게 한다. 재생 의도, pause-for-edit, 보통 편집 응답, S3b·S2b·S2c 동작은 그대로 둔다. 무제한 다시 만들기·무기한 debounce·끝없는 대기 요청은 없다.
- **열린 위험(이번 설계 범위 밖, 소유자 결정):**
  - 디코드 시간 상한이 없다 [소스]. prefetch Task는 취소되지 않고, 대체되면 token 검사로만 끝난다. 디코드가 멈추면 덮개도 재구성도 나오지 않아 이전 항목에 머문다(blank 아님). 시간 상한은 새 시간 정책이라 승인이 필요하다.
  - 직접 재구성 선설치 경쟁 [소스·관측]: S2b splitDelete에서 Delete의 재구성(세대 81)은 다시 만들기의 세대 증가로 버려졌다(T238 discarded [81]). 그러나 그 재구성이 디코드보다 먼저 끝나면 덮개 없이 설치될 수 있다.
    - 제안(선택): 덮개가 디코드 중일 때 `timelineChanged()`가 오면 완료를 기다리지 않고 즉시 타임라인 재검증·다시 만들기를 한다(상한 1, 그 뒤 fallback).
- **S3 [제안, 소유자 결정]:** 해제 대기 중 탐색에도 다시 만들기를 넓힐 수 있다. 그러면 새 덮개가 뜰 때까지 이전 덮개(frame 90)가 몇 ms 남는다. 이것은 "오래된 내용 표시"이므로 지금의 버림(정확성 우선)을 유지하는 것을 기본 제안으로 한다.

**D. S2b undoUndo 프레임 증거 공백 [관측 + 소스] — 원인 확인**
- 두 경로 모두 출력 pixel buffer가 있었고(outputFrame true), 표시 시각은 130/30, 항목 시각도 130/30이었다.
- 그런데 frame 130은 번호 fixture의 의도된 검정 구간 120–149다(`fr-expected.json`: black true, band none). 그래서 `FramePattern.decode`가 nil이다.
- 출력 소유·준비 시각·디코더 문제가 아니라 **시나리오가 고른 프레임과 검사 계약의 한계**다.
- 두 `latestFrame`은 INCOMPLETE를 유지한다. 대체 증거(첫 요청 활성화 0, 콜백 무시, blank 0)는 그대로 보존한다.
- **설계(제안):**
  - undoUndo 최종 재생 헤드를 검정 구간 밖으로 옮긴다(예: 준비 분할 60·200, 재생 헤드 100).
  - 검정 구간 프레임을 쓰는 검사는 `fr-expected.json`의 black을 보고, 출력이 균일 검정인지 따로 검사한다(대역 없음 + 평균 검정). 이것은 디코드 번호 증거가 아니라는 표시를 붙인다.
  - 판독은 지금 항목의 비디오 출력, 적용 세대 = 세대, 표시 시각 = 재생 헤드 시각일 때만 한다. 덮개 대상·요청 탐색·타임라인 상태로 대신하지 않는다.

**E. S5b 경로와 audioOnly 도달 [소스 + 관측]**
- 경로 선택 [소스]: `p1Path`의 시작값은 `.legacyFlagDisabled`다. P1 선택(`SharedFramePreview.select`)은 `productionPreviewP1Enabled && plan.hasVideo`일 때만 돈다. 그래서 소리만 있는 계획은 플래그가 켜져 있어도 선택을 건너뛰고 `legacyFlagDisabled`로 기록된다.
  - `legacyIneligible(noVideo)`는 영상 없는 계획에 선택이 돌 때만 나오며, 제품에서는 생기지 않는다.
- T238 [관측]: P1 플래그는 켜져 있었다(argv에 `-OTFProductionPreviewP1`, 보고서 p1FlagEnabled). 소리만 타임라인은 준비 true, 영상 클립 0이었다.
- 판정: **검증 사전 조건이 틀렸다**(검증 도구 문제). 제품 경로와 시나리오 준비는 소스와 맞다.
- 도달성 [소스, 미실행]:
  - 소리만 타임라인은 `isEmpty`가 아니다(소리 클립 포함). `previewVideoInputs`는 소리 클립을 포함하므로, 소리 클립 Split의 Undo는 `stillRebuild`로 간다.
  - `beginStill`은 영상 클립이 없어 필요한 디코드가 없고 바로 준비된다(0층 덮개).
  - 재구성 뒤 `releaseStillIfDue`가 hasVideo=false이면 `hideStill(reason: "audioOnly")`를 부른다. 그래서 audioOnly 해제는 제품 조작으로 도달할 수 있어 보인다. 실행 확인은 없다.
- **설계(제안):** 사전 조건을 소스 의미에 맞춘다. `legacyFlagDisabled`는 (P1 플래그 켜짐 ∧ `apply.releaseCheck hasVideo=false` ∧ 영상 트랙 없음)일 때만 받는다. 기대 결과(audioOnly 해제)는 바꾸지 않는다.
  - 경로 라벨이 "플래그 꺼짐"으로 읽히는 문제는 제품 DEBUG 기록의 이름 문제로 남긴다(라우팅 변경 없음).
- 보존: S5b 검사 NOT_RUN / 시나리오 INCOMPLETE, T235 S5 FAIL, T238 S5a PASS.

**F. 색 비교 영역과 overlay 증거 [소스 + 관측]**
- 출력 측정:
  - `AVPlayerItemVideoOutput`, 32BGRA, 색 속성 키 없음. P1은 공유 프레임 compositor, legacy는 기본 경로다.
  - pixel buffer의 primaries/transfer/matrix 첨부는 기록하지 않았다.
  - 관측 60(P1)/61(legacy)은 신호 영역 기준 60.55와 가깝다. 그러나 변환이 정말 없었다는 증거가 없으므로, 이 일치는 **기준을 고른 근거가 되지 않는다**.
- 덮개 측정:
  - `AVAssetImageGenerator` CGImage → CALayer → `canvas.render(in:)` → sRGB 8-bit 문맥.
  - CGImage의 색 공간과 Core Animation 색 맞춤은 기록되지 않았다. 관측 68은 Y′ 코드 값과 같다. 범위 확장 없이 해석했을 가능성[가설]이 있지만 확인되지 않았다.
  - 이 측정은 레이어 모델 렌더링이며, 화면 합성 결과가 아니다.
- 지금 유효한 비교: 같은 경로 안에서 실행 사이 비교(RECORD), 덮개 대 출력의 차이 기록. 기준과의 일치·정확성 판단은 유효하지 않다.
- 추가 독립 증거(제안):
  - 출력 buffer의 CV 색 첨부와 pixel format(범위)
  - 덮개 CGImage의 colorSpace·bitsPerComponent·bitmapInfo, CA 렌더 전 CGImage 화소 직접 판독
  - 측정 영역 좌표의 방향 확인(가운데 영역에는 숫자가 있어 균일하지 않다)
- 색 교정은 범위 밖이다. R-51 미충족과 RECORD를 유지한다.
- overlay:
  - S9는 자막 레이어의 `playerItem` 결속 상태, S10은 Spectrum `confirmedFrame == playhead` 상태를 표본으로 본 것이다.
  - 표본 간격(중앙 4 ms, 최대 16–27 ms)만큼 구간이 불확실하다. 결속·프레임 가용성 ≠ 물리적 보임이다. 회복 PASS는 연속 보임이 아니다.
  - 최소 추가 증거(제안): 결속·확정 프레임 전이를 사건 시각으로 기록, 레이어 hidden/opacity/contents 유무 기록. 물리 화면 주장은 하지 않는다.

**G. 증거 재조정과 준비 감사 [관측]**
- **fixture 검증 수:** T235 `verify-output.txt`(`ea183009…`)는 35줄(PASS 34, FAIL 0, RESULT PASS)이다. 검증기 `verify_fr235.py`(`e5abd59c…`)는 check 호출 21곳이고, 실행되는 검사는 3+3+12×2+1+3 = 34다. 둘 다 T235 manifest와 일치한다.
  - T235 보고의 "36/36"은 집계 오류다. 원 보고와 manifest는 고치지 않고, 정정 기록만 둔다(`analysis/fixture-count-reconciliation.txt`).
- **G4 분류:** 검사 299 = PASS 226 + RECORD 70 + INCOMPLETE 2 + NOT_RUN 1. 18개 시나리오는 PASS 15, INCOMPLETE 2(S2b, S5b), RECORD 1(S11)이고 H3는 별도다.
  - S5b: 검사 NOT_RUN 1개 → 보고 규칙상 시나리오 INCOMPLETE.
  - S3c: 논리 검사는 PASS, exposure RECORD에 blank 7/2가 들어 있다. 집계 규칙은 RECORD 내용을 보지 않으므로 **연속성 부정 증거는 따로 표시해야 한다.**
- **준비 기간 입력:**

| 실행 | 지연 시작 시 HIDIdle | 출시 시 HIDIdle | 지연 중 입력 |
|---|---|---|---|
| T238 G4 | 2.79 s | 11.27 s(지연 20.10 s) | 있음: 지연 시작 약 8.8 s 뒤 |
| T238 G1 | – | 29.17 s | 없음 |
| T235 G1 / G4 | – | 28.95 / 31.35 s | 없음 |
| T233 G1 | – | 34.38 s | 없음 |
| T231 G1 | – | 17.56 s | 있음 |

  - 입력의 출처는 증거가 없어 추정하지 않는다.
  - 판정: T238 G4는 "20초 준비 지연 동안 입력 없음"이라는 의도를 충족하지 못했다. 그러나 기존 러너는 이를 기록만 하고 중지 조건으로 두지 않았으므로 절차 위반 판정이나 과거 판정 변경은 하지 않는다.
  - 실행 중 초점 이탈 0은 준비 조건 충족의 증거가 아니다.
- **향후 절차(제안, 승인 필요):** 출시 직전에 HIDIdleTime ≥ 지연 시간(20 s)을 확인한다. 미달이면 HIDIdle이 다시 20 s가 될 때까지 기다리되 최대 60 s까지, 넘으면 출시하지 않고 기록 후 중지한다(재시도 아님).

**H. 저장공간 [관측]**
- 관리 저장공간은 27,822,104 KiB(약 26.53 GiB)다. 30 GiB 조사 기준까지 3,635,176 KiB(약 3.47 GiB) 남았다.
- 예측:
  - 빌드 1회 +약 411,204 KiB(T237)
  - 검증 1회 +약 982,420 KiB(T238: g1 사본 325,708, g4 사본 653,764 등)
  - 한 주기 약 1.33 GiB → task 240·241 뒤 약 27.9 GiB(30 GiB 미만)
  - 그 뒤 한 주기 더 하면 약 29.2 GiB, 세 번째 주기에서 30 GiB를 넘는다.
- 정리 후보(읽기 전용, 결정은 소유자, 지금 정리하지 않음; `analysis/storage-review.txt`):
  - 옛 DerivedData 43개(지금 앱 T237 제외, 각 약 380–397 MB): 지금의 사전 점검이 의존하지 않는다. 지우면 그 앱을 다시 실행·검증할 수 없다.
  - 검증 실행의 fixture 사본(T227/T231/T233/T235/T238 g1·g4, 각 325,708 또는 653,764 KiB): 각 manifest에 들어 있어, 지우면 사전 점검의 manifest 검사가 실패한다(점검 변경 필요).
- APFS 복제 복사(`cp -c`)는 실제 사용을 줄이지만, `du` 기반 예산은 할당 크기로 계속 센다[가설: 측정 필요].

**I. 다음 구현 범위(제안, task 240)**
- 제품 `ProjectStore.swift`:
  - 같은 차례 탐색 합치기(1a)
  - 선택: 차례가 다른 재목표 N(1b, 횟수 정책 승인 시)
  - 선택: 디코드 중 타임라인 변경의 즉시 재검증
- 검증 `CoverContinuitySelfTest.swift`:
  - S3c 기대 변경: 같은 차례 연속 탐색 → fallback 없이 frame 260 덮개 활성화, blank 0. 승인 필요.
  - 새 S3d: 차례가 다른 반복 탐색 → N 재목표 뒤 fallback, 노출 RECORD.
  - S2b undoUndo 프레임 위치 변경, 검정 프레임 검사 분리.
  - S5b 사전 조건을 소스 의미로 수정.
  - 색: S11 색 첨부·CGImage 속성 기록.
  - overlay: S9/S10 전이 사건 기록.
- 러너: 준비 HIDIdle 확인(승인 시).
- 그 밖에는 정적 검토와 guarded DEBUG 빌드 1회만 하고 실행하지 않는다. 실행은 task 241에서 한다.
- **회귀 계약(task 241):**
  - 세션마다 대조기 109/109, 실제 키보드 준비·경로
  - G1 v2 40/40 NOT_REPRODUCED, 보통 편집 blank·timeout 0
  - G2 소유·순서, G3 비교 기록
  - G4 v3 전체와 승인된 새 항목
  - T223/T235 fixture 재사용

**소유자 결정 필요:**
1. S3c 권장안 1(a) 승인 여부와 1(b) 재목표 횟수 N(제안 2).
2. 디코드 중 타임라인 변경 즉시 재검증 포함 여부.
3. S3 해제 대기 중 탐색: 지금의 버림 유지(제안) 또는 다시 만들기 확장.
4. 디코드 시간 상한(새 시간 정책) 도입 여부.
5. S5b 사전 조건 수정과 S2b 프레임 위치 변경 승인.
6. 준비 HIDIdle 확인 절차 도입.
7. 저장공간 정리 후보는 30 GiB에 가까워질 때 다시 판단.

**유지:**
- P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED
- L-4 MEASURED_RECORD, L-4 성능 수락 PENDING
- CIContext NON_SHARED
- Preview 검은 화면 원인 UNCONFIRMED, **Preview correction ACCEPTANCE_PENDING**
- T235 판정 불변, T238 G1/G2 PASS, G3 RECORD, G4 15 PASS / 2 INCOMPLETE / 1 RECORD, S3c 연속성 부정 증거 보존
- D-020 불변, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED
- 화소·색 실패 4개, A7, A14, 수명 주기·G4 guard 감사 의무를 보존한다.

### 0.66 덮개 경합 교정 실행 검증 (task 238, 2026-12-07) [대조기 109/109 ×2 · G1 v2 PASS · 게이트 통과 · G4 v3 PASS 15 / INCOMPLETE 2 / RECORD 1 · FAIL 0]

**범위.** 소유자가 2026-12-07에 task 237 구현·정적 검토·빌드를 수락했다.
- S2b `undoUndo` 변형도 승인했다. 승인 전에 추가된 절차 기록(§0.65)은 그대로 보존한다.
- 실행: T237 앱으로 G1 v2 1회, 게이트를 통과한 뒤 G4 v3 1회. 앱 세션 2회, fixture 생성 0회, 빌드·소스 변경·재시도 0회.
- 증거: `Results/SpExportE4d-CoverRaceVerify-T238-01/`.

**A. 사전 점검과 무결성 [관측]**
- 점검 시점: 준비 전, G1 직전, G4 직전, 실행 뒤. 네 번 모두 PASS.
- 확인 항목:
  - 저장소: HEAD `f5b42093`, staged 0, git status 26
  - 소스: 고정 소스 20/20, T237 소스 스냅숏 0/336 불일치
  - 보호 파일: 설정·guard, `.claude`, frozen V3.2 불일치 0. manifest T192–T237 불일치 0
  - 앱: T237 runtime gate, 실행 파일 `7a24d70b…`, dylib `63b641dd…`, codesign strict, entitlements = T237 기록
- fixture: T223 `br-*`, T235 `fr-*` 해시가 기록과 일치한다. 사본만 만들었고 새로 생성하지 않았다.
- 기록 정정: T235 보고의 번호 fixture 검증 수 "36/36"은 집계 오류다. 보존된 검증 출력 기준으로 **34/34 PASS**다. T235 기록은 고치지 않았다(`NOTE-fixture-validation-count.txt`). 소유자가 이를 기록하고 진행하도록 결정했다.
- uptime(CLOCK_UPTIME_RAW): 49,410–49,847 s. 보고된 위험 구간 밖이며, 다음 구간까지 약 15,700 s 남았다. 구간 밖이라는 것이 안전을 증명하지는 않는다.
- HIDIdleTime(보조): G1 출시 시점 29.2 s. G4 출시 시점 11.3 s로, 20 s 준비 지연 중에 입력이 한 번 있었다. 세션 중 초점 사건은 G1·G4 모두 0이다.

**B. 대조기와 키 입력 [관측]**
- `keymatch-regression-v2`: 두 세션 모두 109/109 PASS, 행 109개가 서로 다르다. 이름은 T234 목록과 같고, 행은 T235 G1과 같다.
- 준비 READY(활성화 요청 0). V 탐침 consumed@localMonitor. 타임라인·Undo/Redo는 바뀌지 않았다.
- 키 쌍 41개(탐침 1 + 40): 기록 값 = trunc(보낸 값) 41/41. 분류는 정수 16, 1/3 14, 2/3 11.
- Space: keyDown 20개, 기록 40개(begin + consumed). 받은 쪽 기록만 있다. 보낸 시각은 추정하지 않았다.

**C. G1 v2 [관측] — PASS**
- 40/40 NOT_REPRODUCED, 키 입력 확인 40/40, blank 표본 0(창 전 0), 세션 실패 0, trace 손실 0.
- 세대·설치: +1/+2 전이 정확 40건. g0+2에서 시작·교체 호출·설치·적용이 각 1회씩 40건. 버림·실패·stale 0.
- 해제·순서: 해제는 [ready] 40건, timeout 0. show<call≤KVO 40건, call≤owned≤release 40건. seekDone은 완료·현재 40건.
- 표본 간격 최대 30.1 ms. `v1RuleOutcome` INCOMPLETE 40("generation delta 2")은 별도로 보존한다.
- 교정 경로(보통 편집): 요청 40, 활성화 40(frame = 재생 헤드, regenerations=0). 거부·다시 만들기·fallback·재연결·보류 모두 0이다.

**D. G2/G3 [관측] — G2 PASS, G3 RECORD 완료**
- deadline: 창 안 30회 + 세션 9회 발사. 모두 staleToken이고 덮개를 내린 경우는 없다.
- G3 중앙값(ms, n=20/20, T223 / T235 / T238):

| 측정 | P1 | legacy |
|---|---|---|
| 명령→교체 KVO | 23.35 / 29.25 / 32.64 | 22.88 / 34.16 / 32.56 |
| 교체→준비 KVO | 36.17 / 30.71 / 32.21 | 17.92 / 12.73 / 15.51 |
| 명령→applied | 30.52 / 35.47 / 38.94 | 30.79 / 38.84 / 38.80 |
| 명령→완료 | 75.61 / 75.56 / 75.78 | 75.17 / 75.50 / 76.78 |
| 명령→덮개 표시 | – / 26.74 / 29.38 | – / 30.37 / 29.12 |
| 덮개 유지 | – / 33.88 / 35.67 | – / 16.28 / 19.03 |
| 명령→해제 | – / 62.25 / 63.26 | – / 46.58 / 47.24 |
| blank 표본 | 157 / 0 / 0 | 67 / 0 / 0 |

- P1의 명령→덮개·교체는 T235보다 약 3 ms 늦다. 완료 차이는 1.3 ms 안이다.
- DEBUG trace 관찰자 효과는 분리하지 않았다. 성능 기준은 만들지 않는다.

**E. 진행 게이트 [결정 기록]**
- G4 준비 전에 `analysis/progression-gate.txt`에 기록했다: 모든 조건 충족 → **GATE PASSED**.

**F. G4 v3 [관측]**
- 판정 수: 18개 시나리오와 H3, 검사 299(PASS 226, RECORD 70, INCOMPLETE 2, NOT_RUN 1, FAIL 0).
  - 시나리오 PASS 15: S1 S2 S2c S3 S3b S3c S4 S5a S6 S6b S7 S8 S9 S10 S12
  - INCOMPLETE 2: S2b, S5b
  - RECORD 1: S11
- 작업 46개: 키 입력 확인 44, S12 저장소 호출 2(시나리오 설계). 초점 사건 0, trace 손실 0. 디코드 번호 일치 16/16 PASS.
- **S3b PASS (양 경로):**
  - frame 90 디코드가 시작되고 19.0–20.7 ms 뒤, 활성화 전에 frame 200으로 탐색했다.
  - 다시 만들기 1회. 탐색 뒤 활성화는 frame 200뿐이고 frame 90 덮개는 없었다.
  - blank 0, stale install 0, timeout 0, 디코드 번호 200.
  - T235 S3b FAIL은 역사로 보존한다.
- **S3c (양 경로):**
  - 경계가 있는 fallback 논리는 PASS다: 다시 만들기 1회 뒤 `cover.fallback reason=seek`, 두 번째 탐색 뒤 활성화 0, 최종 260, 디코드 번호 260.
  - **연속성은 부정 증거다.** 덮개 없는 교체 중 blank 대리 표본이 P1 7/120, legacy 2/120이었다.
  - 보류 훅은 불리지 않았다(대체된 디코드가 띄우기 전에 끝남). 이 창에는 타이밍만으로 도달했다.
- **S2b splitDelete PASS:**
  - Delete는 첫 덮개 디코드가 시작되고 19.6–22.4 ms 뒤에 들어왔다.
  - 첫 요청은 거부(timeline)되고 1회 다시 만들어졌다. 최신 세대만 설치됐고 ready 해제, blank 0이다.
- **S2b undoUndo:**
  - 두 번째 덮개 요청은 첫 요청의 디코드가 시작되고 20.2–24.4 ms 뒤에 들어왔다.
  - 첫 요청은 활성화되지 않았고, 그 콜백은 무시됐다. 두 번째 요청만 활성화됐고 ready 해제, blank 0이다.
  - `latestFrame` INCOMPLETE(양 경로): 출력 프레임 번호를 읽지 못했다(decoded nil, 기대 130, 항목 시각 일치). 증거 공백이며 실패를 보인 것은 아니다.
- **S2c PASS:** 같은 프레임에서 타임라인 거부, 1회 다시 만들기, frame 160 활성화, 디코드 번호 160.
- **S5a PASS:**
  - hasVideo true, 영상 클립 0, 항목에 영상 트랙과 videoComposition이 있다.
  - ready 해제, 덮개 층 0, blank 0, 출력 평균 0,0,0(RECORD).
- **S5b NOT_RUN (검증 도구 기대 불일치):**
  - 소리만 있는 타임라인은 준비됐지만, 설치 경로가 `legacyFlagDisabled`였다. 검사는 `legacyIneligible(noVideo)`를 요구했으므로 준비 단계에서 멈췄다.
  - 제품 동작은 시험되지 않았다. audioOnly 해제에 도달하는지는 NOT_ESTABLISHED다.
  - T235 S5 FAIL은 보존한다.
- **S6/S6b PASS:**
  - S6는 의도한 timeout이다: 1000.864 ms 뒤 해제됐고 회복했다. 해제 뒤 blank 10은 RECORD다.
  - S6b: A의 deadline이 staleToken으로 발사됐고, B는 ready로 해제됐다. timeout 0.
  - S6을 뺀 가장 긴 덮개 유지는 644.6 ms다(S6b가 의도적으로 늦춘 B, 1000 ms 미만).
- **blank 표본:** S3 10/5(프레임 정확성을 위해 덮개를 내림; T235 8/5), S3c 7/2(fallback), S6 10(의도한 timeout), S7 9(주입 실패; T235 8). 그 밖에는 0이다.
- **S9/S10:** 회복 PASS(P1·legacy).
  - 관측 구간: S9 P1 [[7.17, 13.39, 26.5]] ms, legacy [[3.77, 12.14, 41.7]] ms, S10 [[3.86, 24.24, 17.85]] ms.
  - 표본으로 본 상태이며 물리적 보임 시간이 아니다.
- **S11 RECORD(허용 오차 없음):**
  - 배경 Y′ 68 기준: 신호 60.55, BT.709 역 OETF + sRGB 75.88, BT.1886 + sRGB 49.85.
  - 출력 P1 60.00, legacy 61.00. 덮개는 둘 다 68.00.
- **DEBUG 보류:** S2b·S2c·S3b에서 8회. 모두 사건으로 풀렸고 14.9–59.4 µs였다. 지연 표시 작업 17개는 G3 비교에서 뺐다.

**G. 사후 무결성 [관측]**
- 사전 점검 PASS. T223 fixture와 결과 `abd95716…`, T235 `fr-*`, g1/g4 사본 모두 그대로다.
- v1 `056635e8…`, LaneSelfTest `53abb06a…` 그대로. 앱 프로세스 0개. 관리 저장공간 +982,420 KiB(27,822,020 KiB).

**H. 남은 실패와 공백**
- S3c fallback 노출(blank 7/2): fallback 논리는 맞지만 미리보기 연속성은 아니다.
- S5b NOT_RUN(검증 도구 경로 기대). undoUndo `latestFrame` INCOMPLETE ×2(디코드 증거 없음).
- 물리 화면·덮개 화소는 보지 않았다. 디코드 상한이 없는 것과 직접 재구성이 먼저 설치될 수 있는 위험은 열려 있다.

**I. 가장 작은 다음 작업(제안, 승인 필요)**
- task 239(읽기 전용 분석 + 설계): 세 가지를 원인 분석한다.
  - S5b 경로 기대 불일치(소리만인 계획이 `legacyFlagDisabled`로 분류되는 이유와, 올바른 검사 기대)
  - undoUndo 출력 프레임 판독 공백
  - S3c fallback 노출을 줄일 선택지(예: fallback 때 이전 덮개 유지 여부)
- 소스 변경·빌드·실행은 하지 않는다.
- G5·A-010·자막 진단 타깃·수동 확인(소유자의 다른 실제 영상 포함)은 별도 승인이다.

**유지:**
- P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED
- L-4 MEASURED_RECORD, L-4 성능 수락 PENDING
- CIContext NON_SHARED
- Preview 검은 화면 원인 UNCONFIRMED, **Preview correction ACCEPTANCE_PENDING**
- T235 G1/G2 PASS, G3 RECORD, G4 역사 판정 불변. T227/T231/T233 G1 FAIL, T223 40/40 REPRODUCED·blank 224 보존
- D-020 불변, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED
- 화소·색 실패 4개, A7, A14, 수명 주기 감사, G4 guard 감사 불일치, 과거 판정을 보존한다.
- 교정 최종 수락·물리 화면 검증·보편적 timestamp 안전을 주장하지 않는다.

### 0.65 덮개 경합 교정 구현과 guarded DEBUG 빌드 (task 237, 2026-12-07) [소스 구현 · 정적 검토 PASS · BUILD_SUCCEEDED · 새 경고 0 · 실행 0 · ACCEPTANCE_PENDING]

**범위.** 소유자가 2026-12-07에 task 236 설계를 수락하고 B안(상한이 있는 재목표)과 그 소유권 재검증을 승인했다.
- 승인 범위: 제품 소스 `ProjectStore.swift`·`InteractivePreview.swift`, 검증 소스 `CoverContinuitySelfTest.swift`. ContentView DEBUG trace는 필요하지 않아 바꾸지 않았다.
- 정적 검토 뒤 guard를 건 DEBUG 빌드 1회만 했다. 독립 typecheck, 시험, 앱 실행, fixture 생성, 키 입력, Release 빌드는 하지 않았다.
- 증거: `Results/SpExportE4d-CoverRaceBuild-T237-01/`.

**A. 교정 의미 [구현 · 정적 검토]**
- **요청 소유:** `stillRebuild`의 덮개 요청은 요청 번호, 원래 요청 번호, 대상 프레임, 재생 헤드, 세대(그 뒤 타임라인 변경 없음), 탐색 번호, 프로젝트 회차를 함께 기록한다(`CoverRequest`).
- **활성화 직전 재검증:** 비동기 디코드가 끝나 무대에 올리기 직전(`onItems`)에 정수 비교로 다시 확인한다. 순서: 요청 → 프로젝트 → 타임라인(세대) → 탐색(탐색 번호·재생 헤드) → 재생 중 → 끌기 중.
  - 하나라도 바뀌었으면 그 결과를 띄우지 않는다(`cover.reject`). 통과하면 `cover.activate frame=…`를 남기고 띄운다.
- **이전 요청 무효화 순서:** 요청 번호를 `begin`보다 먼저 올린다. `begin`이 기다리던 요청의 콜백을 동기로 끝내도, 그 콜백은 자신이 현재가 아님을 보고 아무것도 하지 않는다.
- **재목표(상한 1회):** 원래 편집 요청마다 최신 재생 헤드·타임라인으로 한 번만 다시 만든다(`cover.regenerate`, `coverRegenerationLimit = 1`).
  - 탐색으로 프레임이 바뀌면 탐색 시점에 바로 다시 만든다(`coverFollowSeek`). 같은 프레임이면 탐색 번호만 다시 묶는다(`cover.reassociate`).
  - 디코드 중 타임라인이 바뀌면 완료 때 거부하고 다시 만든다(§0.64의 선택 사항을 승인 범위로 포함).
  - 다시 만들 때 세대를 올려 진행 중인 덮개 없는 재구성을 버린다(stillRebuild와 같은 방식). 보이는 항목은 그대로다.
- **명시적 fallback:** 상한을 넘거나 덮개가 유효할 수 없을 때(재생 중, 끌기 중, 다른 프로젝트) `cover.fallback … exposure=possible`을 남긴다. 그다음은 기존처럼 덮개 없이 재구성한다. 탐색이면 `dropStill("seekFallback")`이다.
- **유지:** 고립된 편집의 세대 의미, 정확한 탐색, 재생 의도, pause-for-edit, 1000 ms 상한, P1 자격/legacy 대체, CIContext 비공유, D-020, 의도된 검정.

**B. 검토한 상호작용 [정적 검토]**
- 디코드 중 재생 시작: 거부 이유 `playing` → 다시 만들지 않고 fallback(노출 가능). 위험으로 기록한다.
- Transform/끌기: 거부 이유 `gesture` → fallback. 끌기 중 탐색은 따라가지 않는다. 끌기의 `begin`이 편집 prefetch를 대체하면 기존 shown=false 경로 그대로다.
- 디코드 자체에는 시간 상한이 없다(기존). fallback은 덮개 없는 교체를 다시 허용한다. 직접 재구성(Delete 등)이 다시 만들기 전에 설치될 수 있다. 이 세 가지는 실행으로 확인하지 않은 위험이다.

**C. DEBUG 디코드 보류 [구현]**
- `InteractivePreview.decodeHoldForTest`: DEBUG 전용이며 기본값은 nil이다. 제품은 설정하지 않고 CoverContinuitySelfTest만 설정한다.
- 원본 프레임 디코드가 끝난 뒤, 기다리던 요청을 띄우기 전에 await한다. 보류 뒤 token을 다시 확인한다.
- 시험 쪽 보류는 사건으로 풀린다. 최대 400 ms이며, 1 ms 간격으로 확인하는 suspension이라 main actor를 막지 않는다.
- 각 시나리오 본문이 끝나면 훅을 지운다. `finish()`도 지운다. 보류 시간은 `test.holdBegin/holdEnd heldNs`와 `artificialHoldNs`로 남긴다.
- 해당 작업은 `deliberateDelay`로 표시하고 G3 비교에서 뺀다. 제품 스케줄은 바뀌지 않는다.

**D. G4 계약 `covercontinuity-v3` [구현 · 실행 0]**
- 시나리오 18개와 H3 요약: S1 S2 S2b S2c S3 S3b S3c S4 S5a S5b S6 S6b S7 S8 S9 S10 S11 S12. 보고서에 `scenarioInventory`, `coverRegenerationLimit`, `decodeHoldCapMs`가 들어간다.
- **S2b**(키 Split→Delete, 첫 덮개 보류): 정적 검토에서 Delete는 `deleteSelection → commit → timelineChanged()`(직접 재구성)라 두 번째 덮개 요청을 만들지 않음을 확인했다.
  - 이 변형은 첫 덮개의 타임라인 재검증을 시험한다: 첫 요청 거부, 그 요청의 활성화 0, 그 요청이 해제 목표를 정하지 않음, 최신 프레임, blank, 최종 상태.
  - 두 번째 덮개 요청의 대체 증거를 얻으려고 검증 파일 안에 `undoUndo` 변형(분할 2회 준비, Undo 두 번, 둘 다 덮개 경로)을 더했다. 이 추가는 소유자 수락이 필요하다.
  - 창에 닿지 않으면 NOT_EXERCISED다(PASS 아님).
- **S2c**(T235 S2b의 Undo 변형): 같은 프레임에서 타임라인이 바뀐다. 기대값: 거부(timeline), 다시 만들기 ≤ 1, frame 160 덮개 활성화, fallback 0.
- **S3b**: 첫 덮개를 보류하고 그사이 frame 200으로 탐색한다. 기대값:
  - 탐색 뒤 활성화된 덮개는 frame 200만이고 frame 90 덮개는 없다.
  - 다시 만들기 ≤ 1, fallback 0, stale install 0, timeout 0, blank 0, 디코드 번호 200.
- **S3c**: 80→210(다시 만들기 1회) 뒤, 다시 만든 덮개가 아직 보류 중일 때 210→260으로 탐색한다. 기대값:
  - 다시 만들기는 정확히 1회이고, 그다음은 `cover.fallback reason=seek`이다.
  - 쓸모없어진 프레임의 덮개 활성화는 0이다.
  - 노출은 RECORD다(연속성 증거가 아님). 최종 frame은 260이다.
- **S5a**(영상 미디어 등록, 영상 클립 없음): `plan.hasVideo = true`, 항목에 영상 트랙과 videoComposition 있음, 해제 `ready`, 덮개 층 0(검정), blank 0, 원본 내용 없음, 검정 출력값 RECORD.
- **S5b**(진짜 소리만, `plan.hasVideo == false`): 소리 클립을 키로 Split(직접 재구성)한 뒤 키 Undo. `previewVideoInputs`가 소리 클립을 포함하므로 Undo는 덮개 경로로 간다.
  - 기대값: `audioOnly` 해제, 영상 트랙·videoComposition 없음, 소리 트랙 있음, 현재 프레임의 0층 덮개만, Spectrum 복귀.
  - blank 대리 표본은 표시 준비가 오지 않으므로 RECORD다. 덮개 경로가 아니면 NOT_EXERCISED다. planner는 바꾸지 않는다.
  - T235 "S5" FAIL은 역사로 보존하고 다시 판정하지 않는다.
- **S9/S10**: 표본 시각으로 구간을 남긴다(ms; 첫→마지막 영향 표본, 앞→뒤 비영향 표본, 명령부터 시작). 이것은 관측 구간이며 물리적 보임 시간이 아니다. S9는 P1과 legacy 둘 다 시험한다.
- **S11 독립 기준(RECORD, 허용 오차 없음)**:
  - 입력: fixture 배경 Y′ = `fr-expected.json` `geometry.background`(68), Cb = Cr = 128, 8-bit video range.
  - 선언: P1 BT.709(1/1/1), legacy SMPTE-C/601(6/1/6). 중립 chroma이면 두 행렬 모두 R′ = G′ = B′ = E′ = (Y′ − 16)/219다.
  - 영역 세 가지:
    - 신호 255·E′ ≈ 60.55
    - BT.709 역 OETF 뒤 sRGB OETF
    - BT.1886(γ 2.4) 뒤 sRGB OETF
  - 측정 영역은 출력 x1400–1599, y880–1039(원본 배경, 띠와 숫자 밖)다. 덮개(sRGB 8-bit 문맥)와 출력(BGRA video output)을 따로 기록한다.

**E. 빌드 [BUILD_SUCCEEDED · 새 경고 0]**
- **BUILD SUCCEEDED**: 종료 0, 오류 0, 216초, guard 정지 없음. 컴파일러 RSS 최대 1,259,968 KiB(한도 1,310,720 KiB 대비 여유 약 49.6 MiB), 트리 최대 1,912,352 KiB, 메모리 압력 정상. 동시 컴파일러 1개.
- 경고: 원시 41 / 정규화 31(T234와 같음). 정규화 비교 차이 0줄. 위치 비교의 4줄은 ProjectStore의 같은 경고 2개가 줄만 밀린 것이다(2834→2953, 3959→4079). **새 경고 0.**
- 산출물: 실행 파일 `7a24d70b…`, `OnTheFrame.debug.dylib` `63b641dd…`. `codesign --verify --strict --deep` OK, entitlements는 T234 기록과 같다.
- dylib 바이트·기호 검사: `covercontinuity-v3`, S2c/S3c/S5a/S5b, `cover.regenerate`/`fallback`/`activate`/`reject`, `test.holdEnd`가 있다. L-4 문자열(`selectNs=`, `startToInstallNs=`, `l4 rebuild installed`)과 v1/v2 진입점은 T234와 같다. 대조기·말뭉치·BlankRepro v2·LaneSelfTest 기호가 있다.
- 소스 해시:
  - 변경: ProjectStore `ab7016f0…`, InteractivePreview `a9ee8ce4…`, CoverContinuitySelfTest `dbc2c03f…`
  - 그대로: ContentView `6b3ec1c3…`, KeyRouting `934a56f8…`, KeyboardReadiness `e0b0f0b5…`, KeyMatchRegression `30fa1999…`, KeyMatchCorpus `d3c696cb…`, BlankRepro v1 `056635e8…`, v2 `fb8071f0…`, LaneSelfTest `53abb06a…`
  - 고정 목록 20개(`candidate237.sha256`)가 빌드 전후 모두 일치했다.
- 사후 무결성: git status 26(25 + InteractivePreview), staged 0, T234 앱 보존, T234–T236·T223 manifest 불일치 0, frozen V3.2 불일치 0, 남은 프로세스 0. 관리 저장공간 +411,204 KiB(26,841,768 KiB).
- 스크립트 사고(실행 전 발견): 첫 복사본 5개는 머리 주석이 shebang 위에 있었다. 이를 고친 `*237b`와 `drive237c.zsh`만 썼다. 첫 복사본과 `drive237b.zsh`는 바꾸지 않고 사용하지 않은 채 남겼다(`NOTE-script-copies-T237.txt`).

**F. 위험(열림)**
- 디코드 시간 상한 없음(기존). fallback 뒤 덮개 없는 교체. 직접 재구성이 다시 만들기 전에 설치될 가능성. 디코드 중 재생 시작은 fallback.
- 보류는 인위적인 지연이다. S5b 도달 여부는 미검증이다. S2b `undoUndo` 추가는 소유자 수락 대상이다.
- git status 26항목: 25항목 기준 + `InteractivePreview.swift`(승인된 추적 파일 수정).
- G4 guard 감사 불일치는 열린 채다.

**G. task 238 계약(제안, 승인 필요)**
- T237 앱을 재사용한다. T223/T235 fixture 격리 복사본을 쓰고 다시 생성하지 않는다.
- 세션마다 대조기 109/109, 준비 READY. G1 v2 40/40 완료, blank 0, timeout 0. G2 PASS, G3 RECORD(`deliberateDelay` 작업 제외).
- 진행 게이트를 통과하면 G4 v3 전체 1회. 재시도 없음.
- 판정 규칙: NOT_EXERCISED는 PASS가 아니다. fallback 노출은 연속성 증거가 아니다. 물리 화면 검증은 없다.

**유지:**
- P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED
- L-4 MEASURED_RECORD, L-4 성능 수락 PENDING
- CIContext NON_SHARED
- Preview 검은 화면 원인 UNCONFIRMED, **Preview correction ACCEPTANCE_PENDING**
- T235 G1/G2 PASS, G3 RECORD, G4 역사 판정 불변
- D-020 불변, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED
- 화소·색 실패 4개, A7, A14, 수명 주기 감사, 과거 판정을 보존한다. 교정 수락·결함 해결·물리 화면 검증을 주장하지 않는다.

### 0.64 덮개 경합 교정 설계와 G4 실패 분석 (task 236, 2026-12-07) [읽기 전용 · 설계 제안 · 구현 없음]

**범위.** 소유자는 2026-12-07에 task 235 관측을 수락했다. 대조기 성공은 시험한 범위 안에서만 수락했다.
- 이번 작업은 읽기 전용 원인 분석, 설계, 문서다. 소스 변경, 빌드, 실행, fixture 생성은 하지 않았다.
- T235 결과는 그대로 보존한다: 대조기 109/109 ×2, G1/G2 PASS, G3 RECORD, G4 PASS 11 / FAIL 2 / INCOMPLETE 1 / RECORD 1, 디코드 번호 일치 14/14.
- 증거: `Results/SpExportE4d-CoverRaceDesign-T236-01/`. 무결성 점검은 분석 전후 모두 PASS다.

**A. S3b 원인 [소스로 확인 + T235 trace]**
- 경로(행 번호는 HEAD `f5b42093` 기준 작업 트리):
  1. `rebuildPreviewAfterEdit`(ProjectStore.swift:1767) → `stillRebuild(from:)`(:1690)
  2. `beginStill`(:1672) → `InteractivePreview.beginSupported`가 `frame = 90`을 저장하고 원본 프레임을 비동기로 디코드한다(InteractivePreview.swift:55–75).
  3. `generation += 1`, `stillRequest += 1`, `interactive.request(target)`(:1710). 아직 준비되지 않아 `wanted`로 대기한다.
  4. 18.7 ms(P1) / 20.9 ms(legacy) 뒤 `seek(to: 200)`(:2991)이 들어온다.
     - 덮개를 내리는 조건은 `stillReleaseGeneration != nil`(:3007)뿐이다.
     - 이 값은 콜백(:1717)에서만 정해지므로 디코드 중에는 nil이다. 그래서 내리지 않는다.
     - `playhead = 200`이 되고, 이전 항목에서 정확 seek가 진행된다.
  5. 디코드가 끝나면(InteractivePreview.swift:69–74) **회차 번호(token)만** 확인한다. token은 begin·end에서만 바뀌므로 통과한다.
     - `show(wanted)` → `drawList`가 저장된 frame 90으로 그린다 → `showStage` → `cover.show`
     - trace에는 `decodeComplete playhead=200` 바로 뒤에 show가 있다.
  6. 콜백은 `request == stillRequest`만 확인한다(:1716). shown=true이므로 해제 세대를 정하고, deadline을 걸고, playhead 200으로 재구성한다. 이어서 `ready`로 해제된다.
- **빠진 검사:** 덮개 요청에 대상 프레임과 탐색 번호가 묶여 있지 않다. 탐색은 "해제 대기" 단계만 처리하고 "디코드 대기" 단계는 처리하지 않는다. 디코드가 끝난 뒤에도 프레임을 다시 확인하지 않는다.
- 유지 시간(show→release): P1 36.9 ms, legacy 15.1 ms. 최종 항목 시각과 디코드 번호는 200이다(PASS).
- **증거 경계:**
  - 덮개의 원본 프레임이 90이라는 것은 trace의 디코드 시작 프레임과 소스의 frame 저장으로 확인했다.
  - 덮개 화소와 물리 화면은 관측하지 않았다.
  - 번호 fixture에서 90과 200은 다른 그림이므로, 약 37 ms 동안 틀린 그림이 보였을 수 있다는 것은 **가설**이다.

**B. 같은 계열의 관측: S2b의 이전 타임라인 덮개 [trace + 소스]**
- S2b에서는 Undo가 덮개 디코드 중에 들어왔다(디코드 시작 뒤 27.2 / 19.5 ms, 완료 14.5 / 11.3 ms 전).
- 그런데도 Split 상태의 덮개가 Undo **뒤에** 표시됐다(callback `shown=true timelineChanged=true`).
- Split·Undo는 화소가 같으므로 눈에 보이는 차이는 예상되지 않는다. 다만 변형 편집이라면 틀린 상태가 보일 수 있다(가설).
- 원인 계열은 S3b와 같다. 디코드가 끝난 뒤 요청의 유효성을 다시 확인하지 않는다.

**C. S3b 교정 방식 비교(제안)**

| 방식 | 내용 | 장점 | 위험 |
| --- | --- | --- | --- |
| A. 버림 | :3007 조건을 디코드 대기까지 넓혀 `dropStill(reason: "seek")` | 기존 경로 재사용, 가장 작음 | 콜백이 shown=false로 와서 재구성이 **덮개 없이** 항목을 바꾼다. S3의 해제 뒤 빈 표본(P1 8, legacy 5, RECORD)과 같은 노출로, 원래 검은 화면 창을 이 경우에 되살린다 |
| **B. 새 목표로 다시 만들기(권장)** | 탐색 프레임으로 덮개를 다시 시작한다(새 `stillRequest`, 새 begin, 현재 타임라인 요청) | 덮개 연속성 유지, 최신 탐색 프레임 표시 | 디코드 1회 추가(T235 디코드 26–42 ms). 계속 탐색하면 재구성이 굶을 수 있다 → 횟수 상한 필요 |
| C. 기존 취소만 사용 | `interactive.end()`/token으로 이전 결과만 막음 | 이전 덮개는 막힘 | 실질적으로 A와 같다. B도 token·`finishWanted`·`stillRequest` 기존 장치를 재사용한다 |

**D. 권장 최소 설계(B, 상한 포함) — 제안, 소유자 승인 필요**
- `stillRebuild`가 대기 덮개를 기록한다: `pendingCover = (request, frame)`. 콜백, `dropStill`, `releaseStillIfDue`, 프로젝트 교체에서 지운다.
- `seek(to:)`에서 다음을 모두 만족하면 **한 번만** 다시 목표를 정한다:
  - `gestureBase == nil`, `stillReleaseGeneration == nil`
  - `pendingCover`가 있고 `pendingCover.frame != f`
  - 동작 순서:
    1. `playhead = f`를 정한 뒤
    2. `stillRequest += 1`을 **begin보다 먼저** 한다. begin 안의 `finishWanted(false)`가 동기로 부르는 이전 콜백이 guard에서 무시되게 하기 위해서다.
    3. 현재 타임라인으로 프레임 f에서 begin한다.
    4. 같은 콜백 본문으로 `request(현재 타임라인)`을 건다(본문은 함수로 분리).
- 두 번째 이후 디코드 중 탐색은 방식 A로 내리고, 노출을 기록한다(RECORD). 이렇게 해서 지연에 상한을 둔다: 최대 디코드 2회 + 재구성.
- 바꾸지 않는 것: `generation`(stillRebuild에서 이미 올렸다), deadline(지금처럼 표시 시점에 건다), 1000 ms 상한, pause-for-edit, 정확 seek, 재생 의도.
- 오래된 결과 차단:
  - 이전 prefetch Task의 게시는 begin의 token 증가로 막힌다.
  - 이전 콜백은 `request != stillRequest`로 막힌다.
  - 대체된 세대의 설치는 기존 `g == generation` 검사로 막힌다.
  - 표시 전에는 deadline을 걸지 않으므로 오래된 deadline이 생기지 않는다.
- 최신 탐색 보존: 재구성은 항목 설치 직후의 `self.playhead`로 정확 seek한다(:2735). 다시 정한 덮개도 f로 그린다.
- 연속성: 다시 디코드하는 동안에는 이전 항목이 화면에 남는다(항목 교체 없음). 따라서 원래 검은 화면 경로를 되살리지 않는다. 덮개 화소는 그대로 미관측이다.
- DEBUG 증거(동작 변경 없음): `cover.retarget` 사건, `cover.show` detail에 `coverFrame`과 seekToken 추가, 프레임 불일치 기록.
- **선택 사항(소유자 결정):** 디코드 중 타임라인이 바뀐 경우(B절)에도 완료 시 현재 타임라인으로 다시 그리는 재검증. 기본 제안 범위에는 넣지 않는다.

**E. S5 판정: 검사 가정 불일치 [소스로 확인] · audioOnly 분기는 NOT_EXERCISED**
- `Timeline.clips`는 영상 레인 클립만 담는다(Timeline.swift:364, 382).
- 영상 클립이 하나도 없으면 planner가 전체를 `t.clips.first?.mediaID ?? 영상이 있는 첫 등록 미디어`의 프레임으로 채운다. 그 위를 레이어 없는 검정 지시로 가리고 `hasVideo = true`로 둔다(CompositionPlanner.swift:141–158).
- S5 타임라인은 영상 클립을 지워도 fr-SD709가 등록된 채로 남는다. 그래서 다음이 된다:
  - `hasVideo=true`, P1 적격(SharedFramePreview.swift:172)
  - videoComposition이 있는 항목 → 표시 준비 → `ready`
  - trace: `apply.releaseCheck hasVideo=true`, `rebuild.install layerCount: 0 hasVideo=true`
- T225 계약(§T225 D, 설계 :3186)은 `plan.hasVideo == false`(영상 트랙 없는 항목)에서 `audioOnly`를 기대한다. 영상 클립은 없지만 의도된 검정 영상을 내는 항목은 그 경우가 아니다.
- **판정:**
  - 제품 계약 위반은 확인되지 않았다.
  - S5 검사의 기대값이 맞지 않는다(소스 확인).
  - T235 S5 FAIL은 역사로 보존한다.
  - 진짜 소리만 항목이 덮개 경로로 도달 가능한지는 NOT_ESTABLISHED다. 마지막 영상 미디어 등록을 없애는 되돌릴 수 있는 편집을 찾지 못했다(빠른 검색 범위).
- **계약 수정 제안(승인 필요):** PASS를 얻으려고 기대값을 바꾸지 않는다. 대신 이름이 다른 두 검사로 나눈다.
  - **S5a(영상 미디어 등록·영상 클립 없음):** `ready` 해제, 0-layer 검정 덮개, `hasVideo=true`, 디코드 결과는 의도된 검정(S4 규칙)
  - **S5b(진짜 소리만, `plan.hasVideo == false`):** `audioOnly`. 도달할 수 없으면 이유와 함께 NOT_EXERCISED
- 소리 재생은 audioMix가 그대로이지만 들어서 확인하지 않았다. 검정 위 자막·Spectrum은 무대 위 층이다. S5 상황 자체에서는 측정하지 않았다.

**F. S2b 재현 설계 [trace + 소스] · INCOMPLETE 유지**
- 시간상으로는 실제로 겹쳤다. Undo가 디코드 완료 14.5 / 11.3 ms 전에 들어왔다.
- 하지만 Undo는 설치된 항목과 같은 영상 입력으로 돌아간다(`appliedVideoSnap`은 아직 Split 전). 그래서 `rebuildPreviewAfterEdit`(:1767–1774)가 `edit.directRebuild videoInputsChanged=false` → `timelineChanged()`로 갔다. 덮개 요청을 대체하는 경로가 아니다.
- 앱의 판정 조건(첫 콜백 shown=false)은 대체 경로를 전제하므로, NOT_EXERCISED는 계약대로 맞다. **S8 PASS는 S2b를 대신하지 않는다.**
- **재현 설계(제안):**
  - 두 번째 편집은 설치된 항목과 영상 입력이 달라야 한다. Split(⌘K, code 40) 뒤 Delete(⌫, code 51)로 한다. Split의 focus가 오른쪽 조각이므로 재생 헤드가 빈틈이 되고, 두 번째 덮개는 의도된 검정이다.
  - 필요한 trace 증거:
    1. req1 `cover.decodeBegin`
    2. req1 콜백 전에 `edit.delete`와 req2 `cover.begin`·`cover.request`
    3. req1 콜백 shown=false(begin 안의 `finishWanted`)
    4. 그 콜백이 시작한 세대의 `rebuild.discard`, 그 세대의 install 없음
    5. req2 덮개(layers 0), `ready` 해제, 디코드 nil(의도된 검정)
    6. 오래된 deadline은 staleToken, timeout 0
  - 시간 여유는 T235에서 11–15 ms뿐이었다. 그래서 **DEBUG 전용 디코드 보류 훅**을 제안한다.
    - 위치: `InteractivePreview` prefetch에서 디코드 뒤, 게시 전
    - 조건: `#if DEBUG`, 기본 nil, CoverContinuitySelfTest만 설정한다.
    - 풀림: trace에 req2 `cover.request`(또는 S3b의 `seek.request`)가 보이면 풀고, 상한 400 ms(< 1000 ms)를 둔다.
    - 제품 스케줄링은 바꾸지 않는다.
  - 관측자 효과: 디코드 창이 길어진다. 그동안 이전 항목이 보이고 deadline은 걸리지 않는다. 보류 시간을 기록하고, G3 시간 비교에서는 제외한다.
- 현재 Undo 변형은 `S2b-direct`(RECORD)로 남겨 직접 경로를 기록할 수 있다.

**G. S9/S10/S11 [T235 기록 + 소스 구조]**
- 층 순서: AVPlayerLayer → 덮개 → Spectrum → 자막. 오버레이는 덮개 위에 그려진다.
- S9:
  - 확인한 것: 해제 뒤 자막 층이 새 항목에 다시 묶였다.
  - 2/115 표본에서 현재 항목에 묶이지 않았다. 표본 간격 중앙값 4.0 ms, 최대 23.7 ms이고 시간은 직접 재지 않았다.
  - 묶이지 않음이 안 보임을 뜻하지는 않는다. 보이는 연속성은 확립되지 않았다.
- S10:
  - 확인한 것: Spectrum 확정 프레임이 100으로 돌아왔다.
  - 2/118 표본은 확정 프레임이 없었다. 그 동안 이전 그림이 남았는지 비었는지는 기록되지 않았다.
- S11:
  - 덮개 평균은 709·601 모두 103.07이었다. 출력은 96.57(P1, 709) / 97.60(legacy, 601)이었다.
  - 두 경로 모두 덮개와 출력이 약 6 코드값 다르다. 덮개 파이프라인은 선언 색역과 관계없이 같은 값을 냈다.
  - 어느 쪽이 맞는지, 해제 순간에 화면 밝기가 바뀌는지는 확립되지 않았다. 허용 오차는 만들지 않는다. R-51을 면제하지 않는다.
- 교정 B는 새 색·오버레이 경로를 만들지 않는다. 같은 디코드와 같은 무대를 쓰며, 틀린 프레임 활성화를 맞는 프레임으로 바꿀 뿐이다(소스 판단, 실행 미확인).
- **최소 추가 증거(제안):**
  1. 자막 미결속·Spectrum 미확정 구간을 표본 수가 아니라 시간(ms)으로 기록하고, 층의 표시 내용 유무를 함께 기록한다.
  2. 재생 헤드에 자막이 보이는 S9를 legacy 경로에도 둔다.
  3. 색은 fixture의 알려진 Y′CbCr 값으로 선언 행렬별 기준 RGB를 계산해 덮개·출력과 나란히 기록한다(RECORD, 허용 오차는 소유자 결정).
  4. 물리 화면은 계속 미관측이다.

**H. 소스 변경 경계(task 237 제안)**
- 바꿀 파일:
  - `ProjectStore.swift`: stillRebuild·콜백 함수 분리, seek의 재목표/대체 버림, `pendingCover` 수명, DEBUG 사건
  - `InteractivePreview.swift`: `frame` 읽기 전용 공개, DEBUG 디코드 보류 훅
  - `CoverContinuitySelfTest.swift`: S3b 재목표 증거, S2b Delete 변형과 보류, S5a/S5b, 오버레이 시간 기록, 색 기준 기록
  - 필요하면 `ContentView.swift`: DEBUG trace 필드만
- 건드리지 않을 것: CompositionPlanner, SharedFramePreview·엔진, KeyMatch*·KeyboardReadiness, BlankReproV2의 판정, deadline·1000 ms, pause-for-edit, 정확 seek, CIContext
- task 237 정적 검토에서 확인할 것: `commitGesture`(끌기) 경로가 `pendingCover`와 겹치지 않는지, Space 재생 시작이 디코드 중에 오는 경우, Delete 경로가 `rebuildPreviewAfterEdit`를 쓰는지

**I. 회귀·수락 계약(교정 뒤 실행 task)**
- 기존 유지:
  - 대조기 109/109, 실제 키 준비·경로
  - G1 v2 40/40 완료 NOT_REPRODUCED, 빈 표본 0, 일반 편집 timeout 0
  - G2 소유·순서·ready 해제, G3 비교 가능한 시간 기록
  - G4 전 시나리오(S2b·S3b·S5a/S5b·S6b·오버레이·색·Transform), 현재 세대 디코드 번호 일치
  - S6 의도된 timeout 의미 유지. 스케줄링 지연과 1000 ms 안전 상한을 구분한다.
- S3b 새 기준:
  - 디코드 중 탐색 뒤 `cover.show`의 `coverFrame`이 최신 탐색(200)과 같다.
  - 재목표 ≤ 1회. 이전 콜백은 무시된다.
  - 대체 세대 install 0, `ready` 해제, 빈 표본 0
  - 최종 항목 시각과 디코드 번호 200, 유지 시간 < 1000 ms
- S2b: F절 증거 전부. 도달하지 못하면 INCOMPLETE를 유지한다.
- 실행 fixture: T223 `br-*`와 T235 `fr-*`를 복사해 재사용한다. 다시 생성하지 않는다.

**J. 다음 작업 제안**
- **task 237(제안):** D·F·E의 소스 변경을 H 경계 안에서 하고, 정적 검토와 guard를 건 DEBUG 빌드 1회. 실행은 없다.
- task 238(제안): 대조기·G1 v2·G2/G3·G4 실행, 앱 세션 최대 2회
- G5, A-010, 자막 진단 타깃, 실제 영상 수동 확인은 계속 별도 승인이다. 이후 수동 시험은 통제 fixture와 함께 서로 다른 실제 소유자 영상으로 한다.

**유지:**
- P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED
- L-4 MEASURED_RECORD, L-4 성능 수락 PENDING
- CIContext NON_SHARED
- 원래 Preview 검은 화면 원인 UNCONFIRMED, Preview correction ACCEPTANCE_PENDING
- T235 G1/G2 PASS, G3 RECORD, G4 11/2/1/1
- D-020 불변, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED
- 화소·색 실패 4개, A7, A14, 수명 주기 감사, G4 guard 감사 불일치, 과거 판정을 보존한다.

### 0.63 실제 이벤트 대조기와 조건부 Preview 검증 (task 235, 2026-12-07) [회귀 109/109 ×2 · G1 v2 PASS · 게이트 통과 · 번호 fixture PASS · G4 PASS 11 / FAIL 2 / INCOMPLETE 1 / RECORD 1]

**범위.** 소유자는 2026-12-07에 task 234 구현, 정적 검토, 빌드를 수락했다.
- 승인 범위: T234 앱(재빌드 없음)으로 G1 v2를 1회 실행하고 G2/G3를 분석한다. 진행 게이트를 통과하면 번호 fixture 생성 1회와 G4 1회(15 시나리오)를 한다.
- 실제 수행: 앱 세션 2회(G1, G4), fixture 생성 1회. 빌드·재시도·소스 변경·삭제·덮어쓰기는 모두 0이다.

**A. 사전 점검과 uptime [관측]**
- 사전 점검 4회 모두 PASS:
  - 저장소: HEAD `f5b42093`, staged 0, Git 상태 25
  - 소스: 고정 목록 19/19, T234 스냅숏 336개 불일치 0
  - 보호 파일·manifest(T192–T234) 불일치 0
  - 앱: 실행 파일 `7e5b724d…`, dylib `98bf9b2c…`, 엄격 서명 통과, entitlement는 T234와 같음
- uptime(CLOCK_UPTIME_RAW): 전체 41,677~42,844 s, G1 세션 41,746~41,781 s, G4 세션 42,696~42,734 s
  - 보고된 산술 위험 구간 안에 들어간 적이 없다. 다음 구간 [65,536, 70,368) s까지는 약 22,700 s 남아 있었다.
  - 이 구간들은 정밀도 위험 구간이지 실패 구간이 아니다. 구간 밖이었다는 사실만으로 안전하다고 보지 않는다.

**B. 대조기 회귀와 준비 관문 [PASS]**
- 두 세션 모두 `keymatch-regression-v2`가 109행, 서로 다른 109개, 109 PASS였다. 행 이름도 T234 목록과 정확히 같았다.
- 두 세션 모두 준비 관문 READY, V 탐침 `consumed@localMonitor seq 4`, 타임라인·Undo·Redo는 그대로였다.
- **이 결과는 T234 회귀 행을 처음으로 실제 실행한 결과다.**

**C. 키 이벤트 증거 [관측]**
- 완전한 쌍 41개(V 탐침 + Split/Undo 40):
  - 보낸 값은 게시 전 read-back이다. 요청 값은 따로 저장되지 않는다.
  - 41/41에서 기록이 `trunc(보낸 값)`과 같았고, 기록 timestamp는 각각 하나였다.
  - 소수 부분 분류: 정수 15, 1/3 15, 2/3 11. T233에서 실패한 2/3 분류 11개가 모두 확인됐다.
  - Double 비트가 정확히 같은 것은 11개뿐이었다.
- Space: keyDown 20개, 기록 40개(begin+consumed), 앱 귀속 실패 0
  - 보낸 값이 없는 **기록 전용** 관측이다. 값을 재구성하지 않았다.
- 보편적인 변환 안전성은 주장하지 않는다.

**D. G1 v2 [PASS]**
- 결과: 40/40 완료 NOT_REPRODUCED, 40/40 키 입력 확인, 빈 표본 0(사전 창 0), 세션 실패 0, trace 손실 0
- 원시 기록 재확인:
  - 정확한 +1(`stillRebuild.invalidate`)·+2(`timelineChanged`) 전이 40/40
  - g0+2에서 start·replaceCall·install·applied 각 1회 40/40
  - discard·failure·stale 0
  - `[ready]` 해제 40/40, timeout 0
  - 순서 유효 40/40, seekDone(finished, current) 40/40
  - 편집 효과·경로 40/40, 재생 20/20
  - 표본 간격 최대 28.12 ms
- v1 규칙 분류는 40/40 INCOMPLETE("generation delta 2")다. 별도로 보존한다.
- 세션: 36.2초, 최대 RSS 521,264 KiB, guard 중지 없음, crash 0

**E. G2 [PASS] · G3 [RECORD]**
- G2: 덮개 소유, 순서, 현재 세대 설치, 정확한 seek, `ready` 해제, deadline 1회가 모두 맞았다.
  - 이전 deadline은 작업 창 안에서 30회, 세션에서 9회 울렸고 모두 staleToken이었다.
  - 그중 17회는 새 덮개가 표시된 동안이었고, 덮개를 해제한 경우는 없었다.
  - RECORD이며 S6b 판정을 대신하지 않는다.
- G3: 단위 ms, 왼쪽이 v2(n=20), 오른쪽이 T223(키 입력, n=20)이다.

| 경로 | 명령→교체 KVO | 교체→준비 | 명령→적용 | 명령→완료 | 덮개 유지(최대) | 명령→해제 |
| --- | --- | --- | --- | --- | --- | --- |
| P1 | 29.25 / 23.35 | 30.71 / 36.17 | 35.47 / 30.52 | 75.56 / 75.61 | 33.88 (43.52) | 62.25 |
| legacy | 34.16 / 22.88 | 12.73 / 17.92 | 38.84 / 30.79 | 75.50 / 75.17 | 16.28 (21.60) | 46.58 |

  - 빈 표본: v2 0, T223 224.
  - 관측자 효과는 분리하지 않았다. 성능 기준은 만들지 않는다.

**F. 진행 게이트: 통과.** G4 준비 전에 `analysis/progression-gate.txt`로 기록했다.

**G. 번호 fixture [생성 1회, 독립 검증 PASS]**
- 생성기 `gen_fr235.py`:
  - Python 표준 라이브러리만 쓴다. I_PCM 작성 방식은 `gen_ipcm.py`를 따랐고, `gen_ipcm.py`(`d15f76b5…`)는 바꾸지 않았다.
  - guard 실행 1회, 5.1초, 최대 RSS 873,904 KiB
- 검증기 `verify_fr235.py`(별도 판독 코드): 36/36 PASS
  - 360프레임, 30 fps, 모두 sync, 640×480
  - colr와 SPS VUI가 1/1/1(BT.709)과 6/1/6(SMPTE-C/601)
  - 330프레임에서 띠 판독 번호 = 프레임 번호, 번호는 모두 유일
  - 120–149는 띠 없는 완전 검정
  - 두 변형의 그림 데이터가 같음
  - wav 1 kHz
- 사람이 읽는 숫자는 그렸지만 기계로 검사하지는 않았다.

**H. G4 [1회, 15 시나리오]**
- 세션 38.9초, 최대 RSS 393,856 KiB, 작업 39개(키 입력 확인 37, 설계상 store 호출 2(S12)), focus 사건 0, trace 손실 0
- 디코드 프레임 번호 일치 14/14 PASS
- 일반 편집의 timeout 0. S6의 의도된 timeout은 1009 ms 유지됐다. timeout이 아닌 가장 긴 유지는 653.9 ms(S6b의 의도된 지연)로 1000 ms 상한 안이다.
- 시나리오 판정:

| 판정 | 시나리오 |
| --- | --- |
| PASS (11) | S1, S2, S3, S4, S6, S6b, S7, S8, S9, S10, S12 |
| FAIL (2) | S3b, S5 |
| INCOMPLETE (1) | S2b |
| RECORD (1) | S11 |

- 확인 항목 179개: PASS 133, RECORD 33, NOT_EXERCISED 10, FAIL 3
- **S3b FAIL (H-1 창 실제 도달, 두 경로 모두) — 관측된 제품 동작:**
  - 덮개 디코드(frame 90)가 시작되고 18.7 / 20.9 ms 뒤, 표시되기 전에 90→200 탐색이 들어왔다.
  - 그런데 frame 90용 덮개가 탐색 **뒤에** 표시됐고, 약 37 / 15 ms 뒤 `ready`로 해제됐다.
  - 최종 항목 시각과 디코드 번호는 200으로 PASS였다.
  - 근거는 trace의 디코드 시작 프레임이다. 덮개 화소와 물리 화면은 관측하지 않았다.
- **S5 FAIL:** 소리만 남는 Redo가 `audioOnly`가 아니라 `ready`로 해제됐다. 덮개는 0-layer 검정이었고, layerCount 0인 P1 항목이 설치됐으며, 빈 표본은 0이었다. 제품 결함인지 계약 기대값이 맞지 않는 것인지는 **NOT_ESTABLISHED**다.
- **S2b INCOMPLETE:** 두 번째 편집이 대기열에 들어가 첫 덮개 디코드 창에 들어가지 못했다. H-2 겹침은 **NOT_EXERCISED**다.
- 확인된 것:
  - S6b(H-3): 이전 deadline이 staleToken으로 무시됐고, 새 덮개는 `ready`로 해제됐다.
  - S8: 대체된 재구성이 버려졌다.
  - S9: 자막이 다시 묶였다(2/115 RECORD).
  - S10: Spectrum이 회복됐다(2/118 RECORD).
  - S11: 색은 RECORD만이다. 기록된 색 값만으로 정확성을 세우지 않는다.

**I. 사후 무결성 [관측]**
- T223 fixture와 결과, 복사본과 생성 fixture, v1 `056635e8…`, LaneSelfTest `53abb06a…` 모두 그대로다. 앱 프로세스 0개.
- 관리 저장공간 +1,310,188 KiB(26,431,036 KiB)
- 증거: `Results/SpExportE4d-KeyMatchTruncVerify-T235-01/`(manifest `9f2304a7…`, 123개)

**J. 다음 작업 제안(승인 필요)**
- **task 236(제안, 읽기 전용 분석 + 설계):**
  - S3b: 덮개 디코드가 끝났을 때 탐색으로 바뀐 재생 헤드를 다시 확인하지 않는 경로를 원인 분석하고, 교정 설계를 낸다.
  - S5: 소리만 남는 해제 판정을 분석하고, 제품과 계약 중 어느 쪽을 고칠지 판단 근거를 정리한다.
  - S2b: 겹침 창을 실제로 일으킬 방법을 설계한다.
  - 소스 변경·빌드·실행은 하지 않는다.
- G5, A-010, 자막 진단 타깃, 실제 영상 수동 확인은 별도 승인이다.

**유지:**
- P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED
- L-4 MEASURED_RECORD, L-4 성능 수락 PENDING
- CIContext NON_SHARED
- Preview 검은 화면 원인 UNCONFIRMED, **Preview correction ACCEPTANCE_PENDING**(G4 FAIL 2·INCOMPLETE 1)
- T227 G1 FAIL, T231 G1 FAIL, T233 G1 v2 FAIL
- D-020 불변, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED
- 화소·색 실패 4개, A7, A14, 수명 주기 감사, G4 guard 감사 불일치, 과거 판정을 보존한다.
- 빈 표본 0만으로는 교정 수락이 아니다. 물리 화면 검증은 없다.

### 0.62 timestamp 버림 규칙 수정과 실제 이벤트 회귀 (task 234, 2026-12-07) [DEBUG 구현 · 말뭉치 일관 · 정적 검토 PASS · BUILD_SUCCEEDED · 회귀 v2 109행 미실행 · 실행 0]

**범위.** 소유자는 2026-12-07에 task 233 관측을 수락했다. **G1 v2 FAIL 판정은 유지한다.**
- 승인 범위: DEBUG 대조기의 timestamp 변환을 증거에 맞게 고치고, T231·T233에 보존된 실제 이벤트로 회귀를 강화한 뒤, 정적 검토를 통과하면 guarded DEBUG 빌드를 1회 한다.
- 실제 수행: 빌드 1회(성공). 앱 실행·테스트 실행·키 게시·재시도·삭제·덮어쓰기는 모두 0이다.

**A. 결함 [관측 + 산술]**
- KeyRouting 기록의 timestamp는 정수 ns N을 `Double(N)/1e9`로 표현한 값이다(62/62).
- 전달되는 N은 보낸 값 t에 대해 `trunc(binary64(t × 1e9))`다(42/42).
- task 232 `KeyMatch`는 보낸 값을 **반올림**했다. 그래서 소수 부분이 0.67인 17개가 1 ns 차이로 빠졌다.
- 다른 규칙과의 비교:
  - 정확한 유리수 floor는 4쌍에서 N−1이 된다. 정수 tick 값인데, Double 값이 N보다 0.0003~0.001 ns 작은 경우다.
  - 반올림은 17쌍에서 어긋난다(= T233에서 거부된 17개).
  - T230의 비트 일치 규칙은 33쌍에서 어긋난다.
- 보낸 값 42개는 모두 mach tick(125/3 ns)의 배수다. 소수 부분 분류: 정수 13, 1/3 12, 2/3 17.
- 게시 전 NSEvent를 다시 읽으면 요청 값이 그대로 나온다. 이것은 전달된 표현의 증거가 아니다. task 232의 주석은 잘못이었고 이번에 정정했다.

**B. 실제 이벤트 말뭉치 [관측, 읽기 전용]**
- 보낸 값–기록 쌍 42개:
  - T231 탐침: 당시 거부(비트 일치 규칙)
  - T233 탐침: 수락
  - T233 Split/Undo 40개: 수락 23, 거부 17
  - 각 쌍에 기록 timestamp는 하나뿐이고, 같은 계층에 begin과 consumed가 있다.
- Space:
  - keyDown 20개, 기록 40개(begin 20, consumed 20), 재생 시작 키 실패 11건
  - **보낸 값은 보존되지 않았다**(v2 `startPlayback`이 저장하지 않음). 그래서 기록 쪽만 포함했고 값을 지어내지 않았다.
  - 9/11 대응은 시간 간격 추론으로만 확인했다(관측이 아님). 다음 키까지 약 280 ms인 11개와 약 590 ms(확인 후 300 ms warm-up)인 9개가 완전히 갈렸고, 그 11개는 tick 소수 부분 2/3로 유도한 값과 일치한다.
- **버림 규칙은 보존된 대응 이벤트를 모두 설명한다.** 모순은 없다.

**C. 정규화 계약 [구현, DEBUG]**
- 보낸 쪽 `KeyMatch.nanoseconds`: 0 쪽으로 버린다.
- 기록 쪽 `KeyMatch.recordedNanoseconds`: 가장 가까운 정수 N을 후보로 잡고, 기록이 `Double(N)/1e9`와 **비트까지 같을 때만** 받는다. 아니면 malformed → ambiguous.
- 기록 쪽을 버림으로 처리하지 않는 이유(산술): 일부 uptime 구간([8192,8796), [16384,17592), [32768,35184), [65536,70368) s)에서는 정확한 표현 기록의 약 23%가 버림하면 N−1이 된다. 반올림 후보로는 시험한 모든 구간에서 N이 복원됐다.
- 허용 창, ±1 ns 무조건 수락, 넓은 시간 창은 없다.
- 속성 대조 규칙은 그대로다: 키 코드·수정 키·작업 id·순서, begin/consumed 관계, 한 번만 쓰는 확인 기록, 충돌·중복 거부.

**D. 회귀 v2 [구현, 미실행]**
- `keymatch-regression-v2`, **109행**. 행 수가 다르면 FAIL이다.
- 행 구성:
  - 역사 행 30개: 이름과 기대값 그대로
  - `representation.readBack` → `representation.prePostReadBackIsRequested`
  - `round.*` → `trunc.fractionDropped`, `trunc.belowIntegerIsPreviousNs`, `trunc.adjacentDistinct`, `trunc.tenDaysRoundTrip`, `trunc.zero`
  - 신규:
    - `record.*` 4행
    - `corpus.inventory` 1행
    - 말뭉치 쌍 42행. 각 행에서 기록과 보낸 값이 같은 정수가 되는지, 원본 기록으로 consumed가 되는지, 당시 규칙으로 당시 결과가 재현되는지를 함께 본다.
    - 분류 3행
    - 말뭉치 전체 부정 3행: 다른 키의 기록, 다른 작업, 재사용된 확인 기록
    - Space 기록 전용 20행
- **task 232/233에 기록된 35행 결과는 그대로 둔다.**
- 정적 검토용 Python 재구현으로 계산한 결과: 108 PASS, 0 FAIL, 1 NOT_EMULATED(NSEvent 행). task 232의 반올림 규칙을 넣으면 말뭉치 행이 17쌍을 거부한다(대조군).
- **이것은 Swift 회귀를 실행한 것이 아니다.**

**E. 변경 파일 (DEBUG 전용, 전체 SHA-256)**
- `KeyboardReadiness.swift` `e0b0f0b512ccf94d81c92beb33b1422f065020053e1117e822c8878f3b120120`(이전 `0ade353a…`)
- `KeyMatchRegression.swift` `30fa1999bc0a9eff505207b45c6673474865f45eefdc43d1ce09c07b232bb27b`(이전 `b38b7b5d…`)
- 신규 `KeyMatchCorpus.swift` `d3c696cbbc2fb8f03ba45ee11cd1c34a208c91efcbbced2b886b626d7990aee1`(생성 스크립트로 만든 값)
- 바뀌지 않은 것: 제품 KeyRouting·ProjectStore·ContentView·OnTheFrameApp, v1·v2·G4·LaneSelfTest. 세 파일 모두 `#if DEBUG`다. 공유 경로 `routeResult`(탐침·v2·G4)도 그대로다.

**F. 빌드 [관측]**
- preflight PASS, exit 0, `** BUILD SUCCEEDED **`, 오류 0, 210초
- 컴파일러 최대 RSS 1232.1 MiB, 트리 1,915,600 KiB, 동시 컴파일러 1, guard 중지 없음
- 경고 41줄/31종, T232와 차이 0, 변경 파일 경고 0
- 서명 엄격 검사 OK, entitlement는 T232와 같음. v1·v2·G4(15 시나리오)·L-4 문자열이 T232와 같이 존재한다.
- 산출물: 실행 파일 `7e5b724d4b7f05cbe7e23c0dcfb3ad31fad5e61f24bd82f880987747e866681d`, dylib `98bf9b2c7db0be3d599aab82be1900713a348714425514ba30f171f19604b54f`
- 관리 저장공간 +398,128 KiB(25,120,732 KiB)
- 증거: `Results/SpExportE4d-KeyMatchTruncBuild-T234-01/`(manifest `582605c7…`, 132개)

**G. 남은 실행 위험**
- 전달 변환은 uptime 37,883~39,773 s 구간의 제한된 관측이다. 위 구간들에서 정수 tick 값을 보낼 때의 동작은 관측하지 않았다.
- 게시 전 read-back 행은 실행하지 않은 기대값이다.
- Space의 보낸 쪽은 오프라인으로 검증하지 못했다.
- 회귀가 하나라도 실패하면 관문이 닫힌다(fail-closed).
- 빌드 시점 uptime은 약 40,600 s였고, [65,536, 70,368) s 구간은 부팅 후 약 18.2시간에 시작한다.

**H. task 235 실행 계약(제안, 승인 필요)**
1. T234 앱. 두 세션 모두 회귀 v2 109/109 PASS가 필요하다.
2. 기존 10초 준비 관문
3. G1 v2 1회: 40/40 완료, NOT_REPRODUCED
4. G2/G3: 기존 진행 요건
5. 게이트 통과 시에만 번호 fixture 생성 1회 → G4 1회(15 시나리오)
- 최대 앱 세션 2회, 재시도·재빌드 없음. G5, A-010, 자막 진단 타깃, 수동 확인은 별도 승인이다.

**유지:**
- P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED
- L-4 MEASURED_RECORD, L-4 성능 수락 PENDING
- CIContext NON_SHARED
- Preview 검은 화면 원인 UNCONFIRMED, **Preview correction ACCEPTANCE_PENDING**
- T227 G1 FAIL, T231 G1 FAIL, T233 G1 v2 FAIL
- D-020 불변, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED
- 화소·색 실패 4개, A7, A14, 수명 주기 감사, G4 guard 감사 불일치, 과거 판정을 보존한다.

### 0.61 키 대조기 회귀와 조건부 Preview 검증 (task 233, 2026-12-07) [회귀 35/35 PASS · 준비 READY · G1 v2 FAIL(검증 도구) · 게이트 미충족 · G4 NOT_RUN]

**범위.** 소유자는 2026-12-07에 task 232 구현, 정적 검토, 빌드를 수락했다.
- 승인 범위: T232 앱(재빌드 없음)으로 G1 v2를 1회 실행하고 G2/G3를 분석한다. 진행 게이트를 통과한 경우에만 G4 fixture 준비, 번호 fixture 생성 1회, G4 1회를 한다.
- 실제 실행: 앱 세션 1회. fixture 생성 0, G4 0, 재시도·빌드·소스 변경·삭제·덮어쓰기 모두 0.

**A. 사전 점검과 준비 [관측]**
- 사전 점검 3회 모두 PASS(`preflight233.zsh`).
  - 저장소: HEAD `f5b42093`, staged 0, Git 상태 24
  - 소스: 목록 18/18, T232 스냅숏 335개 불일치 0
  - 보호 파일·manifest(T192–T232) 불일치 0
  - 앱: T232 실행 파일 `228599c7…`, dylib `875fd644…`, 엄격 서명 통과, entitlement는 T232와 같음
  - 환경: 충돌 프로세스 0, 메모리 압력 정상
- fixture: G1용 T223 fixture만 복사했다. G4 폴더는 만들지 않았다.
- 소유자 조작: 한국어로 안내했고 확인을 받았다. 20초 고정 대기 뒤 실행했다. HIDIdleTime은 실행 시 34.38초였다(보조 증거).
- 세션: argv는 계약과 같았다(suite `blankrepro-T233-G1`). PID 32007, 인스턴스 1, 32.7초 뒤 스스로 종료, 최대 트리 RSS 519,664 KiB, guard 중지 없음, crash 0.

**B. 대조기 회귀와 준비 관문 [PASS]**
- 회귀 결과는 35줄이고, 모두 서로 다르며, 35/35 PASS였다(`analysis/matcher-regression-g1.txt`).
- 준비 관문: 창 조건이 첫 확인부터 참이었다(활성화 요청 0, 72 ms). V 탐침은 `consumed@localMonitor seq 4`로 귀속됐다. 타임라인·Undo·Redo는 그대로였다.
- **T231의 1 ULP 문제는 이번 탐침에서 재발하지 않았다.**

**C. G1 v2 [FAIL — 원인은 검증 도구 결함]**
- 결과 파일 판정: `g1v2 = FAIL`.
  - NOT_REPRODUCED 23/40, INCOMPLETE 17/40(모두 `KEY_NOT_ROUTED: missing`)
  - KEY_EVENT_VERIFIED 23/40
  - 세션 실패 11: 재생 시작 Space 키의 확인 실패(`missing`)
  - **판정은 그대로 둔다.**
- **검증 도구 결함 [관측, `analysis/g1-keymatch-analysis.txt`]:**
  - KeyRouting 기록의 timestamp는 정수 ns로 **버림(truncation)** 된 값이다.
  - task 232 `KeyMatch`는 **반올림**한다.
  - 보낸 값은 mach tick(125/3 ns)의 배수라서 ns 아래 소수 부분이 0.00, 0.33, 0.67 가운데 하나다.
  - INCOMPLETE 17개는 모두 소수 부분이 0.5 이상이었다. 반올림한 값은 기록과 1 ns 차이 났고, 버림한 값은 기록과 같았다.
  - 확인된 23개는 모두 소수 부분이 0.5 미만이었다.
  - 17개 모두 KeyRouting의 begin+consumed 기록이 있고, 편집도 실제로 적용됐다(17/17).
  - Space 실패 11개도 같은 종류다. Space 기록 40개는 begin 20, consumed 20이었다.
  - task 232의 `representation.readBack` 사례는 이 결함을 잡지 못했다. NSEvent 객체를 다시 읽으면 요청 값이 그대로 나오고, T231 쌍의 소수 부분(0.004)은 버림과 반올림 결과가 같았기 때문이다.
  - **결론:** 제품 결함이 아니라 task 232 검증 도구의 결함이다. 다만 이것으로 G1 PASS를 주장하지 않는다.
- **제품 쪽 기록(40개 모두) [관측]:**
  - 빈 표본 0(사전 창 0), T223은 224
  - generation: `g0→g0+1 stillRebuild.invalidate`와 `g0+1→g0+2 timelineChanged`가 정확히 맞음 40/40
  - 재구성: g0+2에서 start·replaceCall·install·applied 각 1회 40/40, discard·failure·stale 0
  - 해제: `[ready]` 40/40, timeout 해제 0, deadline arm 1회씩
  - 순서: 표시 < 교체 호출 ≤ KVO 40/40, 교체 호출 ≤ 소유 준비 ≤ 해제 40/40
  - seekDone(finished, current) 40/40
  - 편집 효과·경로 40/40, 재생 작업은 명령 시점에 재생 중 20/20
  - 확인된 작업의 완료 23/23, timeout 0
  - 표본 간격 최대 29.2 ms, 중앙값 4.0 ms, 손실 0
  - v1 규칙 분류는 40/40 INCOMPLETE("generation delta 2")다. 별도로 보존하고 v1 판정은 바꾸지 않았다.
- **deadline [관측]:**
  - 이전 작업의 deadline이 작업 창 안에서 27회, 작업 사이에서 12회 울렸다. 모두 `outcome=staleToken`이었다.
  - 그중 7회는 **새 덮개가 표시된 동안** 울렸지만 덮개를 해제하지 않았다(H-3 유형의 상황이 G1에서 우연히 관측됨).
  - G4 S6b 판정을 대신하지는 않는다.

**D. G3 시간 비교 [RECORD]**
확인된 작업만 비교했다(P1 12개, legacy 11개). 단위 ms, 왼쪽이 v2, 오른쪽이 T223(키 입력, 덮개 없는 경로)이다.

| 경로 | 명령→교체 KVO | 교체→준비 KVO | 명령→적용 | 명령→완료 | 명령→덮개 표시 | 명령→seekDone | 덮개 유지(최대) | 명령→해제 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| P1 | 30.85 / 23.35 | 30.95 / 36.17 | 35.91 / 30.52 | 75.65 / 75.61 | 27.59 | 35.28 | 34.18 (40.22) | 64.28 |
| legacy | 32.86 / 22.88 | 13.54 / 17.92 | 38.92 / 30.79 | 75.93 / 75.17 | 29.78 | 37.42 | 16.73 (22.53) | 46.52 |

- 소유 준비 → 해제 중앙값은 0.04 ms다.
- DEBUG trace의 관측자 효과는 분리하지 않았다. 성능 기준은 만들지 않는다. T227 시간은 관측 기록으로만 둔다.

**E. 진행 게이트: 미충족.** G1 v2가 PASS가 아니다. 따라서 G4 fixture 준비, 번호 fixture 생성, **G4는 NOT_RUN**이다(H-1/H-2/H-3 경합 창 미실행). 두 번째 세션 승인은 쓰지 않았다.

**F. 사후 무결성 [관측]**
- T223 fixture와 G1 복사본은 바뀌지 않았다. v1 `056635e8…`, `LaneSelfTest` `53abb06a…`는 그대로다. 앱 프로세스 0개.
- 관리 저장공간 +325,216 KiB(대부분 fixture 복사본).
- 증거: `Results/SpExportE4d-KeyMatchVerify-T233-01/`(manifest `31ffc8f4…`, 64개, 자기 자신과 `.DS_Store` 제외)

**G. 다음 작업 제안(승인 필요)**
- **task 234(제안, DEBUG 검증 도구만):** `KeyMatch.nanoseconds`의 반올림을 버림(0 쪽)으로 바꾼다. 실제 관측(T231·T233)이 버림과 일치한다. 이벤트를 게시하면 timestamp가 정수 ns 버림으로 바뀌므로 보낸 쪽과 기록 쪽에 같은 규칙을 적용한다.
- 회귀 사례에 T233 관측 쌍을 추가한다(소수 부분 0.67·0.34, 예: 보낸 값 39747.01509091667 → 기록 39747.015090916). 반올림 경계 사례는 버림 규칙에 맞게 고친다.
- `representation.readBack`은 게시 전 객체가 요청 값을 그대로 돌려준다는 사실을 기록하는 사례로 바꾼다.
- 범위: 정적 검토 → guarded DEBUG 빌드 1회.
- 이후 별도 승인: task 233과 같은 계약으로 G1 v2 1회 → G2/G3 → 게이트 → fixture 1회 → G4 1회.
- G5, A-010 실행 경로, 자막 진단 타깃, 실제 영상 수동 확인은 별도 승인이다.

**유지:**
- P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED
- L-4 MEASURED_RECORD, L-4 성능 수락 PENDING
- CIContext NON_SHARED
- Preview 검은 화면 원인 UNCONFIRMED, **Preview correction ACCEPTANCE_PENDING**, T227 G1 FAIL, T231 G1 FAIL, T233 G1 v2 FAIL
- D-020 불변, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED
- 알려진 화소·색 실패 4개, A7, A14, 수명 주기 감사, G4 guard 감사 불일치, 과거 판정을 보존한다.
- 빈 표본 0만으로는 교정 수락이 아니다.

### 0.60 키 이벤트 대조 수정과 guarded DEBUG 빌드 (task 232, 2026-12-07) [DEBUG 구현 · 정적 검토 PASS · BUILD_SUCCEEDED · 회귀 사례 미실행 · 실행 0]

**범위.** 소유자는 2026-12-07에 task 231 관측을 수락했다(T231 G1 FAIL은 유지). 승인 범위는 공용 DEBUG 키 대조기 수정, 회귀 사례 소스 추가, 정적 검토 게이트 통과 시 guarded DEBUG 빌드 1회다.
- 실제로 한 것: 빌드 1회, 재시도 0.
- 하지 않은 것: 앱 실행, 시험 실행, 제품 동작 변경.

**A. 결함 추적 [확인]**
- T230 `KeyboardReadiness.post`는 요청한 `systemUptime` 값을 그대로 돌려줬다.
- 그런데 이벤트(그리고 `EditTrace.key`가 기록하는 KeyRouting 값)는 timestamp를 정수 나노초 해상도로 들고 있다.
- `routeResult`는 `ts=<Double 비트>`가 정확히 같아야 일치로 봤다. T231에서 보낸 값은 `…224`(37883.497382375004 s), 기록된 값은 `…223`(37883.497382375 s)이었다. 기록은 code 9, localMonitor, consumed, 0.913 ms였지만 일치하지 않아 `seen=false`가 됐고, 결과는 `PROBE_FAILED`였다.
- 같은 함수를 v2 `sendKey`와 G4 `verify`도 쓴다.

**B. 수정 [구현, DEBUG 전용 — 4개 파일 모두 전체가 `#if DEBUG`]**
- `KeyboardReadiness.swift` `0ade353aae82bbdc88aab3cf36ad10e7030f20b27b36fb2e521c482ad54366e5`(이전 `d7f70561…`):
  - `post()`가 만든 keyDown 이벤트 자신의 `.timestamp`를 돌려준다. 이벤트를 만들지 못하면 NaN이다.
  - `KeyMatch`를 추가했다(정규화·해석·귀속).
  - `routeResult(code:mods:op:timestamp:since:)`로 바꿨다.
  - 이미 쓴 확인 기록 집합을 둔다(`EditTrace.start`에서 초기화).
  - 탐침에 `matchDetail`을 기록한다.
  - Gate에 `matcherRegressionOK`·`matcherRegression`을 추가했다.
  - `establish()`가 준비 창을 열기 전에 회귀 사례를 실행한다. 실패하면 `MATCHER_REGRESSION_FAILED`로 끝나고 준비 창을 열지 않는다.
- `BlankReproV2SelfTest.swift` `fb8071f0483d7319ea1be8b548fb6ee2be43246081b906b951895d61767d8729`(3줄): 보낼 때의 수정 키와 작업 id를 넘기고, 판정 이유를 문구에 넣는다.
- `CoverContinuitySelfTest.swift` `048ab9b70ee4d6e287aa6304652d61da233f32a81391f0f6a0f89ddb75e2001c`(7줄): 같은 변경이다. 결과 튜플에 `mods`·`op`를 추가했다.
- 새 파일 `KeyMatchRegression.swift` `b38b7b5de73f730be852e9bdafd7280314e74647adef203476aaaee30a245920`

**C. 정규화와 귀속 규칙**
- **정규화:** 유한하고 0 이상인 값만 받는다. `t × 1e9`를 가장 가까운 정수로 반올림한다(반은 0에서 먼 쪽). 2^63 ns 이상이거나 NaN, 무한대, 음수면 nil(`invalidTimestamp`)이다.
  - 보낸 쪽과 기록 쪽에 같은 규칙을 적용한다. 허용 오차나 시간 창은 없다.
  - 시계 영역은 부팅 이후 초로 같다(`systemUptime`, `NSEvent.timestamp`).
- **귀속(`consumed`가 되려면 모두 필요):**
  1. 보낸 직전 표식 이후의 trace만 본다.
  2. 그 구간에 형식이 깨진 `key.route` 기록이 있으면 ambiguous다.
  3. 키 코드와 ns가 같은데 수정 키나 작업 id가 다르면 ambiguous다(충돌 이벤트).
  4. 일치하는 기록 가운데 `consumed`가 정확히 1개이고, 같은 층의 `begin`이 그보다 먼저 있어야 한다. `already`는 그 `consumed` 뒤에만 허용한다(다른 층이 이미 처리된 이벤트를 본 경우).
  5. `consumed`가 2개이거나, `already`가 먼저 오거나, 이전 키에 이미 쓴 확인 기록이면 ambiguous다.
  6. `consumed`가 없으면 `passed`(KeyRouting이 보기는 했지만 처리하지 않음)이고, 그것도 없으면 missing이다.
- 수정 키 마스크는 `EditTrace.key`와 같다(command·shift·option·control).

**D. 회귀 사례 [소스만, 실행 안 함]**
실행 한 번에 결과 줄 35개가 나온다.
- T231 쌍: 비트는 다르고 ns는 같음, 탐침 consumed
- 이벤트 표현 확인: 보내지 않는 NSEvent를 만들어 timestamp를 다시 읽고 ns를 대조
- 양성: 정확 일치, command 수정 키, 다층 `already`, `passed` 뒤 다른 층 consumed
- 음성 14개: 다른 키 코드, 다른 수정 키, 다른 작업, 이전(stale) 이벤트, 재사용 확인, 중복 consumed, `begin` 없는 consumed, `already`만 있음, `passed`, 기록 없음, `begin`만 있음, 무관한 키만 있음, 깨진 기록, 기록 쪽 NaN
- 잘못된 보낸 값 4종 × 2: NaN, 무한대, 음수, 오버플로
- 반올림 경계 5개: ±0.4 ns, 인접 ns 구별, 인접 ns 불일치, 10일 가동 시간 왕복, 0
- **실행 방식(task 233):** 같은 앱 세션 안에서 준비 관문(`KeyboardReadiness.establish`)이 창을 열기 전에 실행한다. 별도 세션이나 실행 인수는 없다. 결과 줄은 v2·G4 결과 파일의 `readiness.matcherRegression`에 남는다.
- 정적 보조: 반올림 사례의 binary64 산술을 Python으로 확인했다(`arith232.py`). Swift 사례를 실행한 것은 아니다.

**E. 정적 검토 게이트 [PASS, 빌드 전]**
- 결함 추적: 소스와 T231 증거로 확인
- 변경 경계: DEBUG 파일 4개뿐
- 제품 파일: `KeyRouting`·`ProjectStore`·`ContentView`·`OnTheFrameApp` 해시가 T230과 같음
- 보존: v1 `056635e8…`, `LaneSelfTest` `53abb06a…`
- 계약 유지: 10초 제한, V 탐침, 타임라인·Undo/Redo 확인, 창·맨 앞 앱·pid 확인, 초점 손실 처리, 직접 경로 없음, +2 계약, 40작업, G4 15개
- 목록: `candidate232.sha256` 18개
- 무결성: 보호 파일 불일치 0, T231 manifest 0, `git diff --check` 통과
- 회귀 결과 줄 수는 처음 기록(41)과 첫 정정(27개 호출)이 틀려, 정정 기록 2개를 덧붙여 35로 확정했다. 원래 파일은 그대로 두었다.

**F. 빌드 [관측]**
- 실행기: T230 실행기를 복사하고 경로·목록·기대값만 바꿨다(`copy-diff-*.txt`).
- 결과: 사전 점검 PASS, 종료 0, `** BUILD SUCCEEDED **`, 오류 0, 213초.
- 자원:
  - 최대 컴파일러 RSS 1,260,816 KiB(1231.3 MiB, 한도 1280 MiB)
  - 최대 트리 1.82 GiB
  - 동시 컴파일러 1
  - guard 중지 없음
  - 저장공간 +0.39 GiB(관리 저장공간 24,396,924 KiB)
- 경고: 41/31로 T230과 같은 집합이고 위치도 같다. 바뀐 파일의 경고 0, 새 경고 0이다.
- 산출물:
  - 바뀐 파일 4개가 모두 컴파일됐다.
  - 대조기·회귀·`MATCHER_REGRESSION_FAILED` 문자열과 심볼이 있다.
  - v1·v2·G4(15개)·LayerDiag·L-4 문자열이 남아 있다.
  - 서명은 엄격 검사를 통과했고, entitlement는 T230과 같다.
- 실행 파일 해시: `OnTheFrame` `228599c7fdb69f755b53dfa136fcc7de55e97bff2d61994970fc1ac628ddc19f`, `OnTheFrame.debug.dylib` `875fd6448a9605245e3b46b65bf99cee5e19f2aa8e9c333bfab7f56dae14de58`
- 빌드 뒤 무결성: 목록 18/18, 스냅숏 335개 불일치 0, T192·T217·T222·T226·T230 앱 그대로, Git 상태 24, staged 0
- 증거: `Results/SpExportE4d-KeyMatchBuild-T232-01/`(manifest `c673bb87…`, 120개, 자기 자신과 `.DS_Store` 제외)
- 컴파일 성공은 실행 중 이벤트 대조가 올바르다는 증거가 아니다.

**G. 남은 실행 위험 [미검증]**
1. 회귀 사례 하나라도 실행에서 실패하면 관문이 멈춘다. 특히 표현 확인 사례는 OS가 NSEvent timestamp를 다루는 방식에 달려 있다. 이 경우 G1은 다시 FAIL이며, 고치지 않고 보고한다.
2. 실제 키가 `consumed`로 귀속되는지는 실행해야 알 수 있다.
3. 작업 id는 보낸 시점 값을 쓴다. 실행 중 id가 바뀌는 경로가 있으면 ambiguous가 날 수 있다.
4. 10일 넘는 가동 시간에서의 반올림 왕복은 사례로 확인하지 않았다. 대신 보낸 쪽과 기록 쪽 모두 이벤트 자신의 timestamp를 쓴다.
5. G1 v2·G4의 기존 위험(초점 감시, S2b·S3b·S6b NOT_EXERCISED, trace 부하, 컴파일러 RSS 여유, G4 guard 불일치)은 그대로다.

**H. task 233 실행 계약(제안)**
1. 실행 전 점검: 목록 18개, T232 앱 해시·서명, 보호 파일, T223 fixture 격리 복사
2. 소유자에게 한국어로 조작 중지를 안내하고 고정 대기를 둔다.
3. **G1 v2 1회(T232 앱):** 세션 안에서 먼저 회귀 사례 35줄이 모두 PASS여야 한다. 아니면 `MATCHER_REGRESSION_FAILED`로 멈춘다. 그다음 준비 관문(10초, V 탐침)과 40작업을 실행한다.
4. G2/G3 분석 → 기존 진행 게이트
5. 게이트를 통과한 경우에만 번호 fixture를 1회 생성한다.
6. **G4 1회:** 15개 시나리오 모두. G4 세션에서도 같은 회귀 사례가 다시 실행된다. 미실행 경합 창은 PASS가 아니다.
- 최대 앱 세션 2회, 재시도·재빌드 없음
- 필요한 소유자 승인: task 233 실행(세션 2회 한도, fixture 생성 1회 포함)
- G5, A-010 실행 경로, 자막 진단 타깃, 실제 영상 수동 확인은 별도 승인이다.

**유지:**
- P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED
- L-4 MEASURED_RECORD, L-4 성능 수락 PENDING
- CIContext NON_SHARED
- Preview 검은 화면 원인 UNCONFIRMED, **Preview correction ACCEPTANCE_PENDING**, T227 G1 FAIL, T231 G1 FAIL
- D-020 불변, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED
- 알려진 화소·색 실패 4개, A7, A14, 수명 주기 감사, G4 guard 감사 불일치(미해결), 과거 판정을 보존한다.

### 0.59 BlankRepro v2·조건부 G4 검증 (task 231, 2026-12-07) [G1 v2 FAIL(PROBE_FAILED) · 게이트 미충족 · fixture·G4 NOT_RUN]

**범위.** 소유자는 2026-12-07에 task 230 빌드·정적 검증과 17개 고정 목록을 수락했다. 승인 범위는 T230 앱(재빌드 없음)으로 G1 v2 1회, G2/G3 분석, 진행 게이트, 그리고 게이트 통과 시에만 번호 fixture 생성 1회와 G4 1회다. 앱 세션은 최대 2회, 재시도는 없다.

**실제 실행:** 앱 세션 1회(G1 v2). fixture 생성 0, G4 0, 재시도 0, 빌드·컴파일 0, 소스 변경 0, 삭제·덮어쓰기 0.

**A. 사전 점검과 준비 [관측]**
- 사전 점검 3회(준비 전, 실행 직전, 실행 뒤) 모두 PASS(`preflight231.zsh`).
  - 저장소: HEAD `f5b42093`, staged 0, Git 상태 23개(T230 끝 상태)
  - 소스: 목록 17/17, T230 스냅숏 334개 불일치 0
  - 보호 파일: 설정·`.claude`·frozen V3.2 불일치 0, manifest(T192–T227, T230) 불일치 0
  - 앱: T230 실행 시점 게이트 통과, 실행 파일 `4d3603b3…`, dylib `328c40fb…`, 엄격 서명 통과, entitlement는 T230 기록과 같음
  - 환경: 충돌 프로세스 0, 메모리 압력 정상
- fixture: T223 fixture 3개(`br-SD709.mp4` `5b0e4e0b…`, `br-SD601.mp4` `1a6e4b08…`, `br-reference.json` `f2331710…`)를 G1용과 G4용 폴더에 따로 복사했다. 복사본은 원본과 같고, 원본은 바뀌지 않았다.
- 소유자 조작: 한국어로 조작 중지를 안내했고 소유자가 확인했다. 사전 점검 뒤 20초 고정 대기를 두고 실행했다.
  - HIDIdleTime은 대기 전 1.19초, 실행 시 17.56초였다(보조 증거).

**B. G1 v2 [FAIL — 중지 조건 PROBE_FAILED]**
- 세션:
  - argv는 계약과 같았다(`-OTFLayoutReset -OTFLayoutSuite dev.ontheframe.test.blankrepro-T231-G1 -OTFBlankReproV2Test -OTFProductionPreviewP1`). PreviewDiagnostics·KeyTrace는 꺼져 있었다.
  - PID 1개, 인스턴스 1개, 실행 파일 해시는 T230과 같았다.
  - 3.1초 뒤 앱이 스스로 종료했다. 최대 트리 RSS 132,112 KiB, guard 중지 없음, crash 보고 0.
- 준비 관문: 창 조건은 첫 확인부터 모두 참이었고 활성화 요청은 0회였다.
  - 확인된 조건: 앱 활성, 맨 앞 앱 pid = 자기 pid, 키·주 창 = 편집기, 첫 응답자 `PreviewOverlayView`(텍스트 입력 아님), 시트·모달·알림 없음, `editorAcceptsShortcuts` true
- V 탐침: `routed=false consumed=false`로 판정됐다(타임라인·Undo 깊이·Redo는 그대로).
  - 결과적으로 `PROBE_FAILED`, 40작업 모두 NOT_RUN(`inputOutcome = ACTIVATION_FAILED`), 세션 실패 1, trace 4개(손실 0)였다.
  - 결과 파일의 판정은 `g1v2 = FAIL`이다. **이 판정은 바꾸지 않는다.**
- **독립 분석 [관측]:** 같은 결과 파일의 trace에 탐침 키의 KeyRouting 기록이 **있다**.
  - `code=9 layer=localMonitor result=begin`과 `result=consumed`가 키를 보낸 뒤 0.913 ms에 기록됐다.
  - 기록된 timestamp 비트는 `4675439481817297223`(37883.497382375 s)이다. 보낸 값은 `…224`(37883.497382375004 s)다. 이벤트가 timestamp를 정수 나노초로 반올림해 들고 왔고, 그 결과 1 ULP 작다.
  - `KeyboardReadiness.routeResult`는 보낸 Double의 비트를 정확히 비교한다(`ts=<bits> `). 그래서 기록을 찾지 못했다.
  - **결론:** task 229에서 만든 DEBUG 검증 도구의 결함이다(제품 키 라우팅 결함이 아님). 실제 V 키는 소비됐다는 관측이 있다. 다만 이것으로 준비 관문 PASS나 키보드 검증 완료를 주장하지 않는다.
  - 같은 비교 함수를 v2의 모든 키(`BlankReproV2SelfTest.swift:208`)와 G4의 모든 키(`CoverContinuitySelfTest.swift:562`)가 쓴다. 따라서 이 결함을 고치지 않고 G4를 실행해도 같은 오판이 날 수 있다. 오판 빈도는 측정하지 않았다.
- 작업별 결과, generation 전이, 재구성 수, 빈 표본, v1 규칙 분류는 측정 작업이 0개라 **없다(NOT_RUN)**.

**C. G2/G3 [NOT_RUN]**
- 측정 작업이 없어 덮개 소유, 순서, 해제 이유, deadline, 시간 비교를 할 수 없다.
- T223(40/40 REPRODUCED, 빈 표본 224)과 T227(G1 FAIL, 40/40 INCOMPLETE, 빈 표본 0, direct-store-action 40/40) 판정은 그대로다.

**D. 진행 게이트: 미충족.** G1 v2 PASS가 아니다. 따라서 번호 fixture 생성은 NOT_RUN, **G4 NOT_RUN**(H-1/H-2/H-3 경합 창 미실행)이다. 두 번째 앱 세션 승인은 쓰지 않았다.

**E. 사후 무결성 [관측]**
- T223 fixture·결과, G1·G4 fixture 복사본은 바뀌지 않았다. `g4/runtime`은 없다.
- v1 `056635e8…`, `LaneSelfTest` `53abb06a…`는 그대로다. OnTheFrame 프로세스 0개.
- 관리 저장공간은 23,335,416 → 23,987,108 KiB(+0.62 GiB)다. 대부분 fixture 복사본이다.
- 증거: `Results/SpExportE4d-V2Verify-T231-01/`(manifest `bee5d632…`, 65개, 자기 자신과 `.DS_Store` 제외)
- 분석 스크립트 출력 한 줄에 `%.3f`가 그대로 찍혔다. 파일은 그대로 두고 값(0.913 ms)은 RESULT.md에 계산해 적었다.

**F. 다음 작업 제안(승인 필요)**
- **task 232(제안):** DEBUG 검증 도구만 고친다. `KeyboardReadiness.routeResult`의 키 확인 비교를 이벤트가 실제로 들고 오는 값 기준으로 바꾼다.
  - 방법 예: 정수 나노초로 반올림해 비교하거나, 게시한 이벤트를 다른 독립 표지로 구별한다.
  - 대상은 탐침·v2·G4 공용 경로다.
  - 범위는 정적 검토, guarded DEBUG 빌드 1회, 고정 목록 갱신이다.
  - 제품 키 라우팅, v1, `LaneSelfTest`, 계약값은 바꾸지 않는다.
- **이후(별도 승인):** task 231과 같은 계약으로 G1 v2 1회 → G2/G3 → 게이트 → 번호 fixture 1회 → G4 1회.
- G5, A-010 실행 경로, 자막 진단 타깃, 실제 영상 수동 확인은 계속 별도 승인이다.

**유지:**
- P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED
- L-4 MEASURED_RECORD, L-4 성능 수락 PENDING
- CIContext NON_SHARED
- Preview 검은 화면 원인 UNCONFIRMED, **Preview correction ACCEPTANCE_PENDING**, T227 G1 FAIL
- D-020 불변, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED
- 알려진 화소·색 실패 4개, A7, A14, 수명 주기 감사, G4 guard 감사 불일치(미해결), 과거 판정을 보존한다.
- 빈 표본 0만으로는 교정 수락이 아니다(이번에는 측정 자체가 없다).

### 0.58 BlankRepro v2 guarded DEBUG 빌드 (task 230, 2026-12-07) [BUILD_SUCCEEDED · 새 경고 0 · 실행 0 · ACCEPTANCE_PENDING]

**범위.** 소유자는 2026-12-07에 task 229 구현과 정적 검토를 소스 수준에서 수락했다. guarded DEBUG 빌드 1회를 승인했다. 빌드 호출은 실제로 1회였고 재시도는 없었다. 소스 변경, 시험, 앱 실행, fixture 생성은 하지 않았다.

**A. 고정 목록 16/17 대조 [확인]**
- 경로 집합은 정확히 17개이고 중복이 없다.
  - T226 목록 14개: 변경 4개, 불변 10개
  - 추가 3개: `KeyRouting.swift`, `BlankReproV2SelfTest.swift`, `KeyboardReadiness.swift`
- task 229 변경·신규 7개는 기록된 전체 해시와 모두 같다. 누락된 보호 소스는 없다.
- §0.57 J 제목과 K 본문의 "16"은 **보고(산수) 오류**였다(J에 나열한 항목은 4+3+10=17). 이 문서에서 17로 고쳤다.
- 빌드 실행기의 목록 `candidate.sha256`은 17개다.

| 상태 | 경로 | SHA-256 |
| --- | --- | --- |
| 변경 | `app/OnTheFrame/ProjectStore.swift` | `95818c4748f9a489bd9174a09dd8f993a144895bfa57f5524d38ce1d29ae175e` |
| 변경 | `app/OnTheFrame/OnTheFrameApp.swift` | `53462cce9c1e22961e51aecf70cb8c6ddd484740150fcc48085beca1cd01ac12` |
| 변경 | `app/OnTheFrame/ContentView.swift` | `6b3ec1c390312a901c4ddcf493b82b2670ca491e12530ae41f1f690d2150c674` |
| 변경 | `app/OnTheFrame/CoverContinuitySelfTest.swift` | `f72e2cc85bc530d4e23cb4e3c4b28244a0beab83de9ed3e096c0fb31099da3fb` |
| 추가 | `app/OnTheFrame/KeyRouting.swift` | `934a56f8fd1bf114a4eba660f2e25ee047358e7698c2e3b61ef2abc8eb1a09c6` |
| 추가 | `app/OnTheFrame/BlankReproV2SelfTest.swift` | `a01aef1b825bb408dc731b51b695922db67f5c448843f4531a29b157b42df47b` |
| 추가 | `app/OnTheFrame/KeyboardReadiness.swift` | `d7f70561c85f1a5c8f6045c56d65ddce76b44659819af05295c19e9b2e17c581` |
| 불변 | `app/OnTheFrame/BlankReproSelfTest.swift` | `056635e82ebb6e12cb875dba845f211718c0990fdb8f449350d8806b70fc543c` |
| 불변 | `app/OnTheFrame/P1PreviewReaderParity.swift` | `e6a2e87c07d170a569faf551b01d69157b240315d09d01c85b0c87e5de444671` |
| 불변 | `app/Engine/Sources/OnTheFrameEngine/SharedFramePreview.swift` | `9a1da6d04390999ca769a5f45766ece23e3ff85819ef468a088371a4ca4fa7f1` |
| 불변 | `app/Engine/Sources/OnTheFrameEngine/SourceColorNormalizer.swift` | `daca8afde6d278577ee22fedb977b91465fabd6b39415c32bafa79fb7d877aa6` |
| 불변 | `app/Engine/Tests/OnTheFrameEngineTests/SharedFramePreviewTests.swift` | `4920b29b8f2e6e3dbb6873a025d66501dc4b8bbc2f90e7a5626f5031801ff797` |
| 불변 | `app/Engine/Tests/OnTheFrameEngineTests/ProductionContentSafetyTests.swift` | `fd96e98795403eabbc3c434f942b05622300cb2a82a0db0b557c92916b94d4d8` |
| 불변 | `app/Engine/Tests/OnTheFrameEngineTests/ClipAudioTests.swift` | `47e3b69ec938f56b82008996bc869e81fb40f12b014893253ca586eda8b54a14` |
| 불변 | `app/Engine/Tests/OnTheFrameEngineTests/OperationalStillImageTests.swift` | `bd60e9f73fa41a7fa24811d85a8580091c9a4af4ce5095b1300b70c2e558f261` |
| 불변 | `app/Engine/Tests/OnTheFrameEngineTests/StillImageImportTests.swift` | `73cd6a49e1eacc3ee407d8892bc31e07b29b70a8893f46d5b9d4f72c0850b738` |
| 불변 | `app/Engine/Tests/OnTheFrameEngineTests/SpectrumModelTests.swift` | `c95f8a97dceaabc67bcfaa77c27047d46c975cc6f6279321f712e1385db9e943` |

**B. 사전 점검 [관측]** PASS(`preflight230.txt`).
- 저장소: HEAD `f5b42093`, staged 0, Git 상태 23개(T226 20개 + `KeyRouting.swift` M + 새 파일 2개)
- 소스: 목록 17/17. T211 추적 스냅숏 차이는 문서화된 5개(이번에 `KeyRouting.swift` 추가)
- 보호 파일: 설정·guard·`.claude`·frozen V3.2 불일치 0, manifest T192–T227 9개 불일치 0
- 환경: 컴파일러·색인·빌드·앱 프로세스 0, 메모리 압력 1(정상), 외부 APFS 정상, 관리 저장공간 22,926,644 KiB(조기 중지 39.25 GiB 미만), DerivedData 없음

**C. 빌드 [관측]**
- 실행기: T226 실행기를 복사하고 정확한 줄 단위로만 바꿨다(`copy-diff-*.txt`). 바꾼 줄은 R/D 경로, 스크립트 이름, 미추적 새 파일 2개(P1 배열), source-git 해시 대상(`KeyRouting.swift`·새 파일), 사전 점검 기대값이다. xcodebuild 명령, 플래그, guard 값은 그대로다.
- 결과: 종료 0, `** BUILD SUCCEEDED **`, 오류 0, 207초(T226 206초). guard 중지 기록 없음.
- 자원:
  - 최대 컴파일러 RSS 1,266,144 KiB(1236.5 MiB, 한도 1280 MiB. T226은 1,254,592 KiB)
  - 최대 트리 1,912,864 KiB(1.82 GiB, 한도 2.7 GiB)
  - 동시 컴파일러 최대 1
  - 저장공간 증가 396,780 KiB(0.38 GiB), 빌드 뒤 관리 저장공간 23,323,424 KiB(22.24 GiB)
- 컴파일러 RSS 여유는 약 43.5 MiB로 작다(RECORD).

**D. 경고 비교 [관측]**
- 원시 41줄, 정규화 고유 31개로 T226과 같은 집합이다(차이 0줄). 정규화 스크립트(`warnings-normalize230.zsh`)는 T226 파일을 그대로 재현한다.
- 위치가 바뀐 경고 3개(`ProjectStore.swift` 2744→2834, 3866→3959, 569→575)는 HEAD에 있던 기존 코드다. 위쪽 DEBUG 삽입 때문에 줄 번호만 밀렸다.
- task 229 코드(v2, 준비 관문·trace, G4, KeyRouting, ContentView, OnTheFrameApp)의 경고는 0이다.
- 분류: 기존 31/31, 새 경고 0. 따라서 소유자 처분이 필요한 경고는 없다.
- 이는 컴파일 시점 증거일 뿐이다. 실행 중 actor 동작, 활성화, 초점 알림, KVO 소유, 타이머 처리를 입증하지 않는다.

**E. 산출물 확인 [관측, 정적]**
- 컴파일 포함: task 229 소스 7개, v1, `LaneSelfTest`, `LayerDiagSelfTest`의 컴파일 줄이 있다.
- 문자열·심볼이 확인된 항목:
  - v2: `-OTFBlankReproV2Test`, `blankrepro-v2`, `blankrepro-v2-result.json`
  - 준비 관문·trace: `EditTrace`, `KeyboardReadiness`, `FocusMonitor`
  - 전이 식별자: `stillRebuild.invalidate`, `timelineChanged`, `g0→g0+1`, `duplicateRebuild`, `rebuild.replaceCall`
  - 실패 분류: `ACTIVATION_FAILED`, `PROBE_FAILED`, `FOCUS_LOST`, `KEY_NOT_ROUTED`
  - G4: S1–S12 각 시나리오의 고유 문자열, S2b·S3b·S6b·H-3 함수와 판정 이름
  - 기존 실행 인수: `-OTFCoverContinuityTest`, v1 `-OTFBlankReproTest`·`blankrepro-v1`, `-OTFLayerDiag`
  - L-4 D4/D5 계측: `l4 rebuild installed`, `selectNs=`, `startToInstallNs=`
- 짧은 시나리오 이름(`S1` 등)은 Swift가 15바이트 이하 문자열을 코드 안에 직접 넣기 때문에 `strings`로 보이지 않는다. 그래서 길이가 긴 시나리오별 문자열로 확인했다.
- 서명: `codesign --strict --deep` 유효(ad hoc, `dev.ontheframe.spectrumfx02c.flickerfix02`). entitlement는 T226과 같다(app-sandbox, bookmarks.app-scope, user-selected.read-write, get-task-allow).
- 실행 파일 해시:
  - `OnTheFrame` `4d3603b3c0aa9d6fef8aaa5390bfaaf2a6674ecaa0989a79c4a0ecb7ba80f980`
  - `OnTheFrame.debug.dylib` `328c40fbb84b8351b866b0f065db30176fa095cfbd8b39190d637415350f4cf8`
  - `__preview.dylib` `dde7a1850ce802d1a49d47f253c2101eb031e5b4fb753f3ab1b23eba25c0a301`
- 빌드 뒤 무결성: 목록 17/17, 소스 스냅숏 334개 불일치 0, v1 `056635e8…`·`LaneSelfTest` `53abb06a…` 그대로, Git 상태 그대로, T192·T217·T222·T226 앱 그대로
- 증거: `Results/SpExportE4d-V2Build-T230-01/`(manifest `3b9acaec…`, 93개, 자기 자신과 `.DS_Store` 제외)

**F. 남은 실행 위험 [미검증]**
1. 정적 포함은 실행 중 올바름이나 키보드 활성화 성공을 뜻하지 않는다.
2. 준비 관문이 실제 세션에서 READY가 될지 모른다. T227은 `appActive=false`였고 원인은 UNCONFIRMED다.
3. 초점 감시가 프로젝트 교체 때 작동해 세션이 멈출 수 있다.
4. S2b·S3b·S6b는 NOT_EXERCISED가 나올 수 있다. H-1이 실제라면 S3b는 FAIL이 날 수 있다.
5. trace 부하 때문에 G3 시간 비교에 한계가 있다.
6. 컴파일러 RSS 여유가 작다.
7. G4 guard 강제 불일치는 미해결이다.

**G. task 231 조건부 실행 계약(제안)**
1. T223 fixture를 격리 복사(해시 확인)한다. 소유자에게 키보드·마우스·다른 앱을 조작하지 말라고 안내한다. T230 앱(위 해시)으로 G1 v2 세션을 1회 실행한다.
2. G2/G3 증거와 시간을 분석한다. trace로 순서, 해제 이유, 대체, 늦은 callback 거절을 보고, 키 이벤트로 실행한 v2 결과를 T223과 공통 구간에서 비교한다. T227 시간은 관측 기록으로만 둔다.
3. 진행 게이트는 G1 v2 PASS다: 40/40 완전한 NOT_REPRODUCED, 40/40 KEY_EVENT_VERIFIED(실제 KeyRouting 처리), 덮개 경로의 정확한 generation +2 전이, 세션 실패 0, trace 손실 0.
4. 덮개 순서(표시 < 교체 호출 ≤ KVO)가 유효하고 해제가 `ready`여야 한다. 일반 편집 timeout 해제는 0이어야 한다.
5. 게이트를 모두 통과한 뒤에만 번호 fixture를 1회 생성한다.
6. G4(`covercontinuity-v2`)를 1회 실행한다. 15개 시나리오(S1–S12, S2b, S3b, S6b)와 H-3 요약을 모두 유지한다.

조건:
- H-1/H-2/H-3 경합 창은 실제로 실행돼야 한다. 실행되지 않은 시나리오는 PASS가 아니다.
- 색, 자막, Spectrum, 프레임 동일성, 물리 화면 증거 요구는 그대로다.
- 재시도는 없다.
- G5, A-010 실행 경로 선택, 자막 진단 타깃 빌드는 별도 승인이다.

**유지:**
- P1 CONDITIONALLY_ACCEPTED_TECHNICAL, P2 INCOMPLETE, P3 NOT_STARTED
- L-4 MEASURED_RECORD, L-4 성능 수락 PENDING
- CIContext NON_SHARED
- Preview 검은 화면 원인 UNCONFIRMED, Preview correction ACCEPTANCE_PENDING, T227 G1 FAIL
- D-020 불변, E4-d NO-GO, 공개 Spectrum Export BLOCKED, R-51/D-052 UNFULFILLED
- 알려진 화소·색 실패 4개, A7, A14, 수명 주기 감사 의무, G4 guard 감사, 과거 회귀 판정을 보존한다.

## 1. 범위와 비목표

**범위.** 승인된 D3 방향(D-046, encodedDomain)의 공유 프레임 경로를 제품 Preview에 잇기 위한 가장 작은 경계, 생명주기 계약, 단계별 구현·검증 계획.

**비목표:**
- 재생 구조 전체 교체, 넓은 렌더링 리팩터링, UI 재설계, 새 프레임워크
- 사용자가 고르는 합성 모드
- 공개 Spectrum Export 활성화, Export gate 변경
- D2 확정, D6 최종 호환성 결정
- 4K·HDR·새 형식 지원
- linearLight의 제품화(D-046에 따라 DEBUG 실험 경로로 남는다)

## 2. 현재 제품 Preview 구조 [확인]

| 단계 | 현재 동작 | 위치 |
| --- | --- | --- |
| 상태 | `ProjectStore`(`@MainActor @Observable`, 싱글턴)가 `history`, `timeline`, `player = AVPlayer()`, `generation`, `appliedGeneration`, `currentPlan`, `seekToken`, `projectSession`을 가진다 | `OnTheFrame/ProjectStore.swift:11-14, 80, 118, 297-315, 2751, 3307` |
| 재구성 시작 | 모든 편집·Undo·Redo·레인 편집·제스처 확정·프로젝트 교체가 `timelineChanged()`로 모인다 | `ProjectStore.swift:806, 883, 893, 961, 1967, 3323` → `:2423` |
| 지원 범위 검사 | `supportedProductionTimeline(ProductionContent(timeline))`. 정지 이미지가 있으면 거부하고 nil item을 둔다 | `:2451`, `E/ProductionContent.swift:32-35`, `:2050-2062` |
| overlay만 바뀐 경우 | 영상 입력이 같으면 item을 유지하고 자막·Spectrum만 갱신한다 | `:2470-2480`, `PausedSpectrumOverlay.swift:740-745` |
| 합성 계획 | `generation += 1` 뒤 `Task { CompositionPlanner.plan(snap, media:, settings:) }`. 1920×1080, 1/30. 레인 깊이별 영상 트랙, **정적** `setTransform`, 검정 배경, 오디오 믹스 | `:2454-2484`, `E/CompositionPlanner.swift:69-250, 132, 243-246`, `E/RenderSettings.swift:9-12` |
| 합성기 | **AVFoundation 기본 합성기.** `customVideoCompositorClass`가 없다 | `E/CompositionPlanner.swift:48-57, 243-246` |
| item 설치 | `guard g == generation`(늦은 재구성 폐기) → `AVPlayerItem(asset:)`, `videoComposition`(영상이 있을 때만), `audioMix` → `replaceCurrentItem` → 자막 설정 → `seekToken += 1` → 정확 seek → `appliedGeneration = g` | `ProjectStore.swift:2488-2517` |
| 화면 표시 | `PlayerNSView`의 layer 순서: `AVPlayerLayer(.resizeAspect)` → 드래그용 정지 화면 `stageLayer` → `spectrumCanvas` → `subtitleHost`. Metal과 `AVPlayerView`는 없다 | `OnTheFrame/ContentView.swift:302-360` |
| 재생·정지·seek | `startPlayback`(끝이면 0으로) / `pause()` / `seek(to:)`(0...durationFrames로 제한, 허용 오차 0). 이전 seek의 대체는 AVPlayer의 취소에 맡긴다(`pendingSeeks`) | `ProjectStore.swift:2672-2788`, `ContentView.swift:482-514` |
| 끝 처리 | end 알림에서 재생을 멈추고 `playhead = durationFrames`로 둔다. D-018의 마지막 프레임 유지는 AVPlayer 표시에 의존한다(실제 표시는 미확인). 끝까지 가는 자막은 +1프레임 | `:2651-2652`, `ContentView.swift:633` |
| 오디오 | 계획의 `audioMix` 하나(레인 음량 × 클립 gain × 페이드), 음소거 레인 제외, 빈틈은 무음 | `E/CompositionPlanner.swift:175-242` |
| 소리만 있는 프로젝트 | `hasVideo == false`이면 videoComposition이 없고 화면은 검정이다 | `ProjectStore.swift:2497` |
| 정지 이미지 | `imageImportEnabled`는 `DEBUG && OTF_IMAGE_IMPORT`와 실행 인수가 모두 있어야 켜진다. Release에서는 이미지 Preview(`InternalImagePreview`, `ImagePreviewMetal`)에 도달하지 못한다 | `ProjectStore.swift:655-662, 2551-2633` |
| 자막 | `AVSynchronizedLayer` 안에 자막마다 CALayer 하나. 표시는 item 시각 기준 opacity 애니메이션. 이미지는 `SubtitleRenderer.shared.raster`(sRGB) | `ContentView.swift:599-665`, `E/SubtitleRenderer.swift:233-240` |
| Spectrum | 재생 중: `CADisplayLink` → `AVPlayerItemVideoOutput.itemTime(forHostTime:)`과 PTS 일치로 프레임을 고른 뒤 CALayer 교체. 정지 중: 정확 seek 완료나 자연 종료 때 요청. `serial`·`epoch`·`revision`·`seekToken`으로 늦은 결과를 차단 | `PausedSpectrumOverlay.swift:85-186, 523-700`, `PlaybackSpectrumController.swift:27-35, 116-204, 577-645` |
| 프로젝트 교체 | `stopAllScopes`(`generation += 1`, overlay 무효화, `spectrumPreview.resetProject()`) → `replaceProject`(일시정지, `projectSession += 1`, 자막 캐시 비움, seek 0, `timelineChanged`). 이전 item은 다음 item이 설치될 때 교체된다 | `ProjectStore.swift:3249-3327` |
| 창 닫기 | 배경 작업만 정리한다. `replaceCurrentItem(nil)`은 부르지 않는다(플레이어는 싱글턴) | `:3044-3049, 3099-3108`, `ContentView.swift:307, 383-388` |
| 색 처리 | Preview에는 색 처리가 없다. videoComposition 색 속성, AVPlayerLayer 색·EDR 설정, CIContext가 모두 없다 | `E/CompositionPlanner.swift:243-246` |
| 원본 검사 | codec(avc1/hvc1/hev1), 트랙 수, edit list, 회전 90° 단위, **긴 변 1920·짧은 변 1080 이하**, AAC. **색 표기·range·bit depth는 검사하지 않는다** | `E/Media.swift:170-235, 208` |

## 3. 현재 DEBUG 증명 구조 [확인]

| 구성 요소 | 상태 | 내용 |
| --- | --- | --- |
| `SourceColorNormalizer` | Release에 컴파일되지만 **Release 호출자 없음** | 선언된 원본 색 → 확장 선형 sRGB → BT.709 표기 420v 출력(Core Image). 거부 조건: 표기 누락, full range, 허용 외 값(원색 709/SMPTE-C/EBU, 전달 709, 행렬 709/601), 420v가 아닌 버퍼, 버퍼 행렬 불일치. 스레드 안전하지 않다(`E/SourceColorNormalizer.swift:19-35, 113-174`) |
| `SourceNormalizingCompositor`, `replacingVideoCompositionWithSourceNormalizer` | **파일 전체가 `#if DEBUG`** | 계획의 명령을 복사하고 합성기를 교체한다. 거부 조건: 정지 이미지 전용, 영상 없음, **자막 있음, Spectrum 있음**, 이미 사용자 정의 합성기, 1920×1080이 아님, transform·opacity ramp, 트랙 안의 형식 불일치. 출처 gate(원색·전달·행렬·420v). 직렬 큐, `generation`(렌더 전·후 검사 → `finishCancelledRequest`), `cancelAllPending…`이 `generation += 1; queue.sync {}`(`E/SourceNormalizedComposition.swift:1, 110-187, 197-260`) |
| `FrameCore` / `RenderSnapshot` / `FrameOverlayMode` | **파일 전체가 `#if DEBUG`** | encodedDomain: 영상을 먼저 렌더한 뒤 CPU로 overlay를 섞는다. sRGB EOTF → `pow(·, 1/1.9609375)` → BT.709 행렬 → video-range 코드 → `(1-a)·code + a·overlayCode`. **overlay는 합성용 사각형이며 실제 자막·Spectrum이 아니다**(`E/SharedFrameCore.swift:1-23, 54-95`) |
| `ExperimentalCompositor` | 클래스는 Release에 컴파일되지만 앱은 쓰지 않는다. 연결 확장은 DEBUG | D-041 목표 기준의 BGRA 재구현(`E/ExperimentalCompositor.swift:8, 289-303`) |
| 증명 실행기 | DEBUG self-test | task 145(프레임 1개), 155(V3.2 14개 시나리오, `V3_REVIEW_REQUIRED`) |

## 4. Preview와 Export의 현재 차이 [확인]

| 항목 | Preview | Export(Release) |
| --- | --- | --- |
| 영상 합성 | 기본 합성기(같은 `plan.videoComposition`) | 같다. 세션 경로는 `ExportService.swift:305`, 자막 경로는 `SubtitleExport.swift:41` |
| 자막 | CALayer, Core Animation과 화면 합성 | **CPU 4:2:0 발자국 합성.** sRGB로 인코딩된 값을 BT.709 R′G′B′처럼 바로 쓰고 Kr/Kb 709를 적용한다. 선형화나 원색 변환은 없다(`E/SubtitleExport.swift:352-414`) |
| Spectrum | CALayer(display link와 video output 시각) | **Release에서는 불가.** UI와 엔진 양쪽에서 거부한다(`ProjectStore.swift:3208-3214`, `ExportService.swift:231`) |
| 인코더 | 해당 없음 | 자막이 없으면 `AVAssetExportSession` 1080p preset, 있으면 `AVAssetWriter` H.264 10 Mb/s(709 표기) |
| 색 | 시스템 색 관리에 맡김(미검증, DISPLAY-INDEPENDENCE R-4) | 709 표기 강제. 601 원본은 변환하지 않는다(알려진 문제, `SubtitleExport.swift:8-10`) |

**[소스 근거] 핵심 차이.** 제품 Export 자막 합성(구조 R)과 DEBUG encodedDomain 공식은 **같은 수식이 아니다.**
- 구조 R: sRGB 값을 BT.709 R′G′B′로 바로 쓴다.
- `SharedFrameCore`: sRGB EOTF로 디코딩하고 γ1.9609375로 다시 인코딩한다.
- 둘 다 "인코딩 영역에서 섞는다"는 점은 같지만, overlay 색 변환이 다르다. → §10, 소유자 결정 O-2.

## 5. 후보 통합 경계

| 후보 | 바뀌는 부분 | 장점 | 위험 |
| --- | --- | --- | --- |
| **B1.** `ProjectStore.timelineChanged`에서 item 생성 직전에 `videoComposition`만 교체 | 앱 1곳 | 가장 작다 | Preview만 바뀌어 **현재 Export와 오히려 멀어진다.** 교체 규칙이 앱에 흩어진다 |
| **B2.** 엔진의 `PlannedComposition` 어댑터(Release 버전의 `replacingVideoCompositionWithSourceNormalizer`). 앱은 그 결과를 한 곳에서 선택한다 | 엔진 어댑터와 합성기 1개, 앱 1곳 | 같은 어댑터를 나중에 Export 리더(`AVAssetReaderVideoCompositionOutput`)와 세션에 그대로 쓸 수 있다(task 145 증명 구조). 적격성을 엔진 한 곳에서 판정한다 | DEBUG 진단 코드를 걷어 내고 Release로 옮겨야 한다. 합성기 수명 문제가 새로 생긴다 |
| **B3.** `CompositionPlanner.plan`이 직접 사용자 정의 합성기를 만든다 | planner 전체 | Preview와 Export가 자동으로 같아진다 | **Export 동작이 즉시 바뀐다**(gate 변경 필요). 모든 미디어가 영향을 받는다 |
| **B4.** 화면 표시를 AVPlayerLayer에서 video output + Metal 같은 다른 방식으로 바꿈 | 표시 계층 전체 | 표시 화소를 직접 다룬다 | 범위가 크다. R-50과 HiDPI 위험. 비목표 |

## 6. 권고하는 가장 작은 경계 [제안]

**B2를 Preview에만, 내부 플래그와 적격 미디어로 제한하고, base 영상만 다룬다.**

1. 엔진에 Release용 어댑터 `PlannedComposition.sharedFramePreviewComposition(...)`(가칭)을 둔다.
   - DEBUG 파일에서 **진단 로그와 hook을 뺀 최소 부분**만 새 Release 파일로 옮긴다: `SourceNormalizingCompositor` 본체, `SourceNormalizedInstruction`, `FrameCore`의 encodedDomain base 경로.
   - 기존 DEBUG 파일과 증명 실행기는 그대로 둔다. 과거 증거와 동결 대상을 보존하기 위해서다.
2. 앱의 변경은 `ProjectStore.swift:2496-2497`의 `item.videoComposition` 선택 **한 곳**이다.
   - 기본값은 지금 동작(기본 합성기)이다.
   - 내부 플래그(DEBUG 실행 인수, 사용자에게 보이지 않음)가 켜져 있고 적격성(§11)을 통과할 때만 공유 경로를 쓴다.
3. 활성 경로를 `currentPlan`과 함께 기록한다(`.builtin` / `.sharedFrame` / `.builtinFallback(reason)`). 진단과 표시 상태는 이 값으로 판단한다.
4. **overlay(자막·Spectrum)는 지금의 CALayer를 그대로 쓴다.** 실제 overlay를 프레임에 넣는 일은 별도 단계(P4)다.
5. **Export는 바꾸지 않는다.** Export에 같은 어댑터를 쓰는 것은 P5에서 별도 승인을 받는다.

**정직한 한계.** P1 단계에서 Preview(공유 경로)와 Export(기본 합성기)는 서로 다른 합성기를 쓴다. 그래서 P1은 **Preview/Export parity를 주장할 수 없다.** P1의 증거는 "공유 경로 Preview = 같은 composition의 Reader 프레임"(task 145·155 방식)까지다.

## 7. 상태와 생명주기 소유권 [제안]

| 대상 | 소유자 | 규칙 |
| --- | --- | --- |
| 계획과 활성 경로 | `ProjectStore`(MainActor) | 지금처럼 `generation`이 같을 때만 설치한다 |
| 합성기 인스턴스 | AVFoundation(`customVideoCompositorClass`로 item마다 생성) | 앱 상태(ProjectStore·UI·Spectrum)를 **참조하지 않는다.** 입력은 명령 안의 불변 snapshot뿐이다 |
| normalizer / CIContext | 합성기 인스턴스(직렬 큐 전용) | 전역 공유를 금지한다. 해제는 AVFoundation이 인스턴스를 놓을 때다 |
| 렌더 결과 | 요청 객체(`finish(withComposedVideoFrame:)`) | 앱 상태를 바꾸는 경로가 없다 |

## 8. Generation과 취소 안전성 [소스 근거 + 제안]

**기존 장치 [확인]:**
- 앱 수준: `ProjectStore.generation`이 오래된 재구성 item의 설치를 막는다(`:2488`). seek 완료 뒤에도 다시 검사한다(`:2516`).
- 합성기 수준: 렌더 전과 후에 `generation`을 검사하고, 바뀌었으면 `finishCancelledRequest()`. `cancelAllPending…`은 `generation += 1; queue.sync {}`.

**보장해야 할 것과 근거:**
1. **오래된 렌더 결과가 현재 Preview 상태를 바꾸지 않는다.** 결과는 그 요청에만 전달되고, 합성기는 앱 상태를 모른다. 요청이 속한 item은 AVFoundation이 관리한다. [소스 근거]
2. **이전 프로젝트의 결과가 새 프로젝트에 나타나지 않는다.** item과 합성기 인스턴스가 다르다. 새 item은 새 인스턴스를 만든다. [소스 근거. 인스턴스를 재사용하지 않는다는 점은 가정이므로 P2에서 확인한다]
3. **완료를 중복하지 않는다.** 요청마다 정확히 한 번 `finish*`를 부르는 구조를 유지한다. 현재 `process`는 모든 분기에서 return한다. [소스 근거]
4. **취소된 요청에는 `finishCancelledRequest`.** 렌더 후 취소도 마찬가지다.
5. **자원 해제가 "teardown 뒤 callback이 없다"는 가정에 기대지 않는다.** task 155/156에서 item 분리 표시 뒤에 render hook이 들어온 사례 1건이 기록됐다(원인은 관측 불가). 인스턴스는 큐가 끝날 때까지 살아 있어도 안전해야 한다.

**추가 제안:**
- **(L-1) DEBUG 진단 hook 제거.** Release 합성기에 `SourceNormalizationLog`와 inspector hook을 두지 않는다. task 156에서 본 늦은 hook 같은 부수 효과를 원천적으로 없앤다.
- **(L-2) 명령에 계획 revision 기록.** 명령에 `revision`(= 설치 시점의 `generation`)을 넣는다. 정확성 장치가 아니라 진단용 식별자다. 요청과 계획의 대응을 나중에 관측할 수 있게 한다.
- **(L-3) [열린 질문] 메인 스레드 정지 위험.** `cancelAllPending…`의 `queue.sync {}`는 호출 스레드를 진행 중인 렌더가 끝날 때까지 막는다. AVFoundation이 어느 스레드에서 호출하는지는 관측되지 않았다. 메인 스레드라면 렌더 1회 시간(task 155 hash 측정 기준 ms 단위, 렌더 자체는 미측정)만큼 UI가 멈출 수 있다. P2에서 측정한다.
- **(L-4) [열린 질문] CIContext 생성 비용.** 편집마다 새 item이 생기므로 normalizer와 CIContext도 매번 새로 만들어진다. 비용과 메모리는 P2에서 측정한다. 인스턴스 사이 공유는 L-1의 격리 원칙과 충돌하므로, 측정 전에는 도입하지 않는다.
- **(L-5)** 기존 overlay 장치(`seekToken`, `serial`/`epoch`/`revision`, `projectSession`)는 바꾸지 않는다. 합성기 쪽 generation이 이 장치들을 대신하지 않는다.

**기존 generation 검사만으로 전체 생명주기가 안전하다고 주장하지 않는다.** P2에서 아래 순서 각각을 V3 개념(정확 유리수 시각, 획득 무결성, 구간 분할, STALE/AHEAD 0)으로 확인한다.

## 9. 생명주기 순서도와 늦은 callback 처리 [제안]

```mermaid
sequenceDiagram
    participant UI as ProjectStore (Main)
    participant AV as AVPlayer/Item
    participant C as SharedFrame 합성기(직렬 큐)
    Note over UI,C: 정상 재생
    UI->>AV: replaceCurrentItem(item g) (g == generation)
    AV->>C: startRequest(t) [gen 캡처]
    C->>C: 렌더 → gen 같음 → finish(frame)
    C-->>AV: frame(t) → AVPlayerLayer
    Note over UI,C: seek
    UI->>AV: seek(t2, tol 0), seekToken+1
    AV->>C: cancelAllPending (gen+1, 큐 비움)
    C-->>AV: 진행 중 요청: 렌더 후 gen 다름 → finishCancelledRequest
    AV->>C: startRequest(t2)
    Note over UI,C: item 교체(편집·Undo/Redo)
    UI->>UI: generation+1, plan(g+1)
    UI->>AV: replaceCurrentItem(item g+1) → 새 합성기 C'
    C-->>AV: (C의 남은 요청은 item g에만 귀속, 화면 반영 경로 없음)
    Note over UI,C: 프로젝트 교체
    UI->>UI: stopAllScopes(generation+1), projectSession+1
    UI->>AV: 새 item 또는 nil
    Note over UI,C: teardown 뒤 늦은 완료
    C-->>AV: 늦은 finish → 분리된 요청 → AVFoundation이 버림 (앱 상태 변경 없음)
```

마지막 단계("AVFoundation이 버림")는 **[가정]**이다. P2에서 item 분리 뒤 늦은 완료가 화면이나 상태에 나타나지 않는지 증거로 확인한다(합성기 쪽 카운터만으로 판단하지 않는다).

## 10. D2 의존성 [소스 근거]

| 층 | P1(base 영상)에서의 의존 |
| --- | --- |
| 원본 전달 해석 | S1 normalizer가 선언된 원본(709 전달)을 Core Image 색 공간으로 해석한다 |
| 원본 정규화 | 확장 선형 sRGB 작업 공간 → BT.709 표기 출력. 출력 곡선이 Apple HDTV 프로필(γ≈1.961)이다(`SourceColorNormalizer.swift:145-169`). **D2에 의존한다** |
| overlay 합성 영역 | P1에는 없다(P4) |
| 목적 화소 | 420v video range, 709 표기 |
| Preview 화면 색 관리 | AVPlayerLayer와 시스템. 내부 프레임이 같다고 물리 화면 색이 같은 것은 아니다 |
| Export 메타데이터 / 인코딩 해석 | P1에서 Export는 바뀌지 않는다 |

- Apple γ1.961과 정식 BT.709 전달 함수는 **같은 것이 아니다**(D-045).
- P1은 D2를 확정하지 않고 **내부 플래그 범위에서** 구현·검증할 수 있다. 근거: 사용자 기본 동작과 Export는 그대로이고, 검증 대상이 "공유 경로 Preview = 같은 composition의 Reader"라는 내부 일치다.
- 다만 기본 합성기에서 공유 경로로 바꾸면 **같은 원본의 Preview 화소가 지금과 달라질 수 있다.** 그 차이(709 표기 원본의 왕복 오차 등)는 측정된 적이 없다. P1 증거에 "기본 합성기 대비 차이 기록(판정 아님)"을 넣을 것을 제안한다.
- 기본 경로로 전환하려면(P5·P7) D2 조건이 필요하다: 외부 플레이어 해석, 출력 메타데이터 의미, R-50, Cp13.

## 11. D6 호환성 표와 대안 [확인 + 제안]

| 원본 | 현재 제품 Preview | 공유 경로(DEBUG S1) | P1 제안 | 정규화 검증 | parity | 사용자 처리 | 필요한 증거 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 709 표기, video range, 8-bit 420v(H.264) | 재생 | 허용 | 적격(플래그 켜짐 시) | fixture만 | Reader 기준만 | 변화 없음(내부) | 실제 미디어 비교 |
| SMPTE-C/EBU 원색 또는 601 행렬 표기 | 재생(변환 없음) | 허용(변환) | 적격 후보 | task 126 단위 시험만 | 없음 | 내부 | 전용 fixture |
| 표기 없음 | 재생 | 거부 | **기존 경로로 fallback** | 없음 | 없음 | 경로 상태만 기록 | D6 조사 |
| 모호한 메타데이터 | 재생 | 거부(불일치 throw) | fallback | 없음 | 없음 | 상동 | D6 조사 |
| full range | 재생 | 거부 | fallback | 없음 | 없음 | 상동 | 전용 fixture |
| HEVC / 10-bit / HDR 표기 | 재생(codec만 검사) | 420v 요구. 변환 여부 **미확인** | fallback | 없음 | 없음 | 상동 | 조사 |
| 1080p 초과(4K) | 가져오기 거부(`Media.swift:208`) | 해당 없음 | 해당 없음 | — | — | 기존 메시지 | 범위 밖 |
| 정지 이미지 | Release 불가(DEBUG gate) | 거부 | 해당 없음 | — | — | 기존 | 별도 |
| 소리만 | 영상 없음(검정) | 거부(`hasVideo`) | 해당 없음 | — | — | 기존 | — |
| 자막·Spectrum 포함 | 재생(CALayer) | 거부(`subtitles/spectra` 비어야 함) | **적격.** overlay는 CALayer 유지, 어댑터 검사에서 overlay 조건을 분리 | base만 | 없음 | 내부 | P4 |

**fallback 원칙(제안, 미승인):**
- 적격성은 계획 단계에서 한 번 판정한다. 근거: 트랙 형식 설명의 색 표기와 range, 입력이 420v인지, ramp 없음, 단일 형식.
- 결과는 활성 경로 상태(§6-3)에 사유와 함께 남긴다.
- fallback은 **기존 기본 합성기 동작 그대로**이며 색을 추측하지 않는다.
- fallback 상태에서는 어떤 shared-path parity도 주장하지 않는다. 진단 보고는 경로별로 따로 집계한다.
- 프레임마다 경로를 바꾸지 않는다. item 하나는 하나의 경로만 쓴다. 이렇게 해서 섞인 출력이나 모호한 출력을 막는다.
- Export 적격성 gate는 바꾸지 않는다.
- **앱 전체가 지금 재생되는 미디어를 거부하게 만들지 않는다.** 실험 경로의 좁은 적격성을 제품 전체에 적용하지 않는다.
- 이 원칙을 사용자에게 보이는 정책으로 바꾸는 것은 소유자 결정 O-4다.

## 12. D3: 실제 자막·Spectrum 통합 계획 [제안, P4]

**현재 [확인]:**
- 두 overlay 모두 Preview와 Export가 **같은 래스터 함수**를 쓴다. 자막은 `SubtitleRenderer.shared`, Spectrum은 `SpectrumFrameRenderer`. 둘 다 sRGB premultiplied, `tightCrop`/`drawRect`, 1920×1080 출력 화소 좌표다.
- 쌓는 순서는 자막 > Spectrum > 영상(SPECTRUM-DESIGN.md:78)이고, 여러 항목은 아래 레인부터 그린다.
- Preview는 Core Animation이 비율 `k`로 리샘플해 화면에서 합성한다. Export는 4:2:0 발자국 합성이다.

**제안:**
- **P4는 base 영상 통합(P1–P3)이 끝난 뒤의 별도 단계로 한다.** 위험을 나누기 위해서다.
- **[소유자 결정 O-2] 제품 encodedDomain overlay 변환식을 하나로 정한다.**
  - (a) 현재 Export 구조 R: sRGB 값을 709 R′G′B′로 직접 사용
  - (b) `SharedFrameCore`: sRGB EOTF → γ1.961 재인코딩
  - 지금 Export 자막은 (a)다. (b)로 바꾸면 기존 자막 색이 바뀔 수 있다. 이것은 D-046의 "기존 자막·Spectrum의 의도된 모습 유지"와 직접 관련된다.
- 래스터 함수는 바꾸지 않고, 합성 위치만 공유 경로로 옮긴다. 다만 **편집 중 상호작용은 CALayer를 유지해야 한다.** 드래그 중 위치 변경(`ContentView.swift:424-432`)과 Spectrum display link가 그 예다. 그래서 P4의 첫 형태는 "재생·정지 표시용 burn-in과 편집 중 layer"의 이중 구조가 될 수 있다. [열린 질문 O-5]
- 반드시 유지할 것:
  - 자막: 위치·크기·정렬·색·불투명도·효과, `[start, end)` 표시 구간, D-018 끝 +1프레임
  - Spectrum: 위치·크기·모양·반응 파라미터, 원본 오디오 시각 공식(`SpectrumAnalysis.swift:9-12, 187-189`), trim·split·move 동기화와 lineage
- 함께 다룰 것: 겹침, antialias 가장자리, 투명 화소, 순서, Preview 크기 변경, 출력 해상도 고정 1920×1080, 프레임 경계, 소리만·정지 이미지 배경.
- 새 overlay 기능이나 스타일은 추가하지 않는다.

## 13. 지켜야 할 기존 기능 [확인 + 제안]

**P1이 실제로 영향을 줄 수 있는 것(경계가 `item.videoComposition` 선택이므로):**
- 영상 프레임 표시와 색
- 재생·정지·재개, 자연 종료와 끝 프레임 표시(D-018)
- 빠른 상태 전환, scrub, 앞뒤 seek와 대체
- 편집이나 Undo/Redo 뒤 item 교체, 프로젝트 열기·교체
- 여러 영상 레인과 transform
- 드래그 정지 화면의 `isReadyForDisplay` 해제 시점
- Spectrum 재생 시각. video output의 `itemTime`과 PTS 일치를 쓰므로 합성기 지연이 영향을 줄 수 있다(`PlaybackSpectrumController.swift:116-204`)

**P1이 직접 바꾸지 않는 것:** 오디오(audioMix 그대로), 저장 형식, 원본 보호, Export, 정지 이미지(Release 불가), 소리만 있는 프로젝트(적격 아님), 가져오기 검사. 이 목록은 영향이 없다는 검증이 아니라 범위 판단이다.

**기존 자동 시험(소스 목록 기준, 실행 안 함):**
- 엔진: `ExportEndToEndTests`, `SubtitleExportTests`, `SubtitlePumpExportTests`, `LaneExportTests`, `AudioMixExportTests`, `InputCompatibilityTests`, `CompositionEdgeCoverageTests`, `PreviewDiagnosticsTests`, `SourceTimeOriginTests`, `TimelineTests`, `SourceColorNormalizerTests`(6개, fixture는 환경 변수로 gate), Spectrum·이미지 시험들.
- **FrameCore와 SourceNormalizedComposition을 직접 다루는 엔진 시험은 없다.**
- 앱 DEBUG self-test: `PreviewSelfTest`(편집 뒤 갱신), `SpectrumPlaybackSelfTest`·`SpectrumPlaybackEndSelfTest`, `SharedFrameProofSelfTest`, `SharedPlaybackProofSelfTest`, `FullPreviewParitySelfTest`, `PreviewOutputParityL1`, `SpectrumParitySelfTest`, `ProjectSelfTest`, `EditFixSelfTest`, `CopyPasteSelfTest`, `LaneSelfTest`.
- Undo/Redo의 정확한 범위는 확인하지 않았다.

소스 검토만으로 기존 기능이 검증됐다고 말하지 않는다.

## 14. Preview/Export parity 검증 [제안]

| 층 | 무엇을 비교 | 언제 |
| --- | --- | --- |
| 1 공유 입력 | 같은 `PlannedComposition`과 snapshot | P1 |
| 2·3 정규화와 공유 프레임 | 공유 경로 Preview 획득 = 같은 composition의 Reader(V3 개념) | P1–P2 |
| 4 overlay | 실제 자막·Spectrum의 burn-in 결과 = Export 발자국 결과 | P4 |
| 5 Preview 획득과 표시 | video output 획득 대 실제 보이는 Preview(화면). 물리 화면은 R-50 범위 | P6 |
| 6 Export 프레임 전달 | 공유 프레임 = 인코딩 전 Export 프레임 | P5(Export 어댑터 승인 뒤) |
| 7·8 인코더와 메타데이터 | 디코딩한 최종 Export, 709 표기 | P5–P6 |
| 9 외부 플레이어 | D2 조건 | P6 |
| A/V·overlay 시각 | 오디오 동기, 자막·Spectrum 시각 | P3–P4 |

- 기존 색 허용 오차와 기하 기준(G0 계약 v3, 지문 `22521502dd4ea3e1`, thresholds v1)을 그대로 쓴다. 새 허용 오차는 만들지 않는다. 필요해지면 소유자 결정으로 올린다.
- **V3.2 검증기는 fixture 전용이다.** 제품 미디어와 타임라인용 확장은 따로 설계하고 승인받는다. 재사용할 개념은 정확 유리수 시각, 획득 무결성, 생명주기 구간, STALE/AHEAD 검출, 비교 증거 구분(hash/직접 바이트/ROI), trace 완전성, 출처 한계다. 과거 V3.2 산출물은 바꾸지 않는다.

## 15. 단계별 구현 계획 [제안]

| 단계 | 목표 | 선행 조건 | 소스 범위 | 바뀌면 안 되는 것 | 수락 기준(제안) | 자동 검증 | Mac 수동 | 되돌리기 | 소유자 결정 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **P1** | 내부 플래그 뒤 Preview base 영상을 공유 경로로 | O-1·O-3·O-4·O-6 승인 | 새 엔진 파일 1개(Release 합성기, 진단 없음, 약 200–300줄 예상), `ProjectStore.swift` item 선택 1곳과 경로 상태, 엔진 단위 시험 1개 파일 | 플래그가 꺼지면 지금과 바이트 단위로 같은 계획. Export 무변경 | 플래그 꺼짐: 기존 시험 통과. 켜짐: 적격 fixture에서 Preview 획득 = Reader(V3 방식), fallback 사유 기록 | 엔진 시험(적격성, 거부, 명령 복사, 취소 분기), 기존 Export 시험 | 플래그로 재생, seek, 편집 확인 | 플래그와 새 파일 제거(앱 변경 1곳) | O-1, O-3, O-4, O-6 |
| **P2** | 생명주기와 generation 안전성 증거 | P1 | DEBUG 시험 하네스만 | P1 동작 | 편집·Undo·프로젝트 교체·item 분리 뒤 늦은 완료가 화면·상태에 반영되지 않음. L-3·L-4 측정 | V3식 시나리오 확장(별도 승인 설계) | 빠른 편집 | 하네스 제거 | 계측 범위 |
| **P3** | base 미디어·타임라인 회귀 | P2 | 시험만 | 모든 기존 기능 | 기존 시험 통과, 여러 레인·transform·cut 비교 | 기존 엔진·앱 시험 | §17 | — | — |
| **P4** | 실제 자막·Spectrum을 공유 프레임에 | P3, O-2, O-5 | overlay 합성 연결 | 래스터 함수, 스타일, 시각 공식 | 자막·Spectrum burn-in = Export 발자국(기존 허용 오차) | 엔진 시험 | 편집 상호작용 | overlay 경로 플래그 | O-2, O-5 |
| **P5** | Export에 같은 어댑터 적용 | P4, O-7 | Export 리더·세션 연결 | 출력 보호, 진행률, 취소 | 공유 프레임 = 인코딩 전 Export, 디코딩 결과 | Export 시험 | 내보낸 파일 비교 | 어댑터 선택 되돌림 | O-7(Export 동작 변경) |
| **P6** | 색·기하·화면 독립·호환성 | P5 | 시험·문서 | — | R-50 A–I, D2 조건, D6 fixture, Cp13·x59 정리 | — | 여러 화면 | — | D2·D6 최종 |
| **P7** | 남은 제품 gate | P6 | 문서·결정 | — | E4-d·C7·공개 Export 판단 | — | 소유자 수락 | — | 모든 gate |

**자원:**
- P1은 새 소스가 작고, 큰 DEBUG 단위(`SharedPlaybackProofSelfTest.swift` 등)를 키우지 않는다. task 155의 컴파일러 RSS 표본 최대 1236.1 MiB / 1280 MiB(남은 폭 43.9 MiB)는 그 큰 DEBUG 파일을 포함한 값이다. 새 엔진 파일의 컴파일 RSS는 측정되지 않았다. [가정: 작은 파일은 그보다 낮다]
- guarded 빌드마다 컴파일러·색인 프로세스 사전 점검을 한다. 0.5초 표본 간격과 README의 50 ms 차이는 계속 해결되지 않은 상태다. 빌드 한 번에 약 0.44 GiB(task 155 측정).

## 16. 자동 검증 계획 [제안, 실행 안 함]
- **엔진 단위 시험:**
  - 적격성 판정: 표기 709, 표기 없음, full range, 601, ramp, 소리만, 정지 이미지
  - 명령 복사: transform과 구간 동일
  - 렌더 전·후 generation 분기, 모든 분기에서 `finish*` 정확히 1회(모의 요청)
- 플래그가 꺼졌을 때 `PlannedComposition`이 지금과 같은지 확인하는 시험.
- 기존 Export와 회귀 시험 전체. 실행할 때는 README 자원 절차를 따른다.
- V3 방식 DEBUG 시나리오의 제품 경로 판: 설계와 승인을 따로 받는다.

## 17. Mac 수동 검증 계획 [제안]
- 플래그를 켜고 끈 상태로 비교: 재생, 정지, 재개, 끝 프레임, scrub, seek, 편집(trim·split·move·copy·paste·delete), Undo/Redo, 저장 → 다시 열기, 프로젝트 교체, 창 닫기.
- 자막과 Spectrum의 위치와 시각이 변하지 않았는지 확인한다(P1에서 overlay는 그대로여야 한다).
- 내장·외장 화면, HiDPI 여부(R-50 A–I는 P6에서 정식으로 확인).
- 판정은 자동 검사, 코드 리뷰, 소유자 관찰로 나누어 보고한다.

## 18. 실제 미디어 검증 계획 [제안]
- **지정 미디어:** [AGENT-WORKFLOW 소유자 데이터](AGENT-WORKFLOW.md#소유자-데이터와-수동-시험)에 지정된 원본(오디오 1개, 이미지 1개)과 격리 사본 규칙을 따른다.
- **"Thumbnail1", "05 Reading Light.wav", "05 Reading Light.mp4"는 저장소 문서에 지정되어 있지 않다.** 쓰려면 소유자가 먼저 지정해야 한다(O-8). 있는지 확인하지 않았고, 개인 폴더도 열지 않았다.
- **행렬(현재 제품 범위 안):**
  - 영상 + 연결 오디오(H.264, 1080p 이하, 30 fps 타임라인)
  - 정지 이미지 + 오디오(이미지 gate가 Release에서 열릴 때만)
  - Spectrum 반응과 동기, 자막 시각
  - trim·split 뒤 재생, seek와 재개, 자연 종료
  - Preview와 Export의 겉보기 비교, 원본 색 표기 종류별 경로 기록
- **4K:** 현재 가져오기가 1080p를 넘는 원본을 거부한다(`Media.swift:208`). 4K는 지원 목표일 뿐이므로(CLAUDE.md, PRODUCT T-02) 이 계획의 범위 밖이다. 새 형식 지원을 선언하지 않는다.
- **메모리와 반응성:** 재생 중 RSS, 편집 직후 item 교체 시간, L-3·L-4를 측정한다. v1.0 메모리 누수·긴 길이 안정성 점검 gate(DECISIONS.md:1709, Instruments)는 그대로다.
- 원본을 쓰거나 지우지 않는다. 출력은 별도 폴더에 둔다.

## 19. 자원 영향
- P1의 소스 증가는 작다. 대형 DEBUG 파일은 키우지 않는다.
- 런타임: item마다 CIContext와 normalizer가 생기고, 프레임마다 Core Image 렌더가 일어난다. CPU·GPU·메모리 비용은 측정되지 않았다(L-4).
- 저장: 빌드 한 번에 약 0.44 GiB(task 155 측정). 관리 예산 39.25 GiB의 조기 중지선은 그대로다.

## 20. 되돌리기 전략
- P1: 기본값이 기존 경로이므로 플래그를 끄면 즉시 지금 동작이다. 코드를 되돌리려면 새 엔진 파일과 `ProjectStore` 선택 1곳을 제거한다.
- P4·P5: 단계마다 별도 선택 지점을 두고, 하나씩 되돌릴 수 있게 한다.
- 저장 형식을 바꾸지 않으므로 프로젝트 파일 호환성 위험은 없다. [소스 근거: P1은 persistence를 건드리지 않는다]

## 21. 남은 gate와 차단 요소

| gate | 현재 기록 | 해소에 필요한 증거 | 통합과의 관계 | 막는 단계 |
| --- | --- | --- | --- | --- |
| S2B legacy C7 FAIL | task 134·136·139 기하 FAIL(HANDOFF) | 기하 계약 결정과 재검증 | P5–P6 | 제품 수락, 공개 |
| E4-d production NO-GO | DECISIONS.md:1814-1818, :2504 | P5 parity와 소유자 수락 | 전체 | 제품 수락 |
| 공개 Spectrum Export 차단 | `ProjectStore.swift:3208-3214`, `ExportService.swift:231` | v1.0 기본 Spectrum Export 통합(PRODUCT:45)과 별도 승인 | P4–P5 | 공개 |
| G0와 parity 계약 | DEBUG parity 관문(DECISIONS.md:2005, :2069, v3 지문 `22521502dd4ea3e1`) | 해당 단계 증거 | P5 | 제품 수락 |
| 별도 "Export gate" 정의 | **정본 정의를 찾지 못함(MISSING).** 코드의 차단 조건은 §4 표에 있다 | 소유자 정의 필요 | — | — |
| D-018 | 끝 프레임 유지 | P1–P3에서 실제 표시 확인 | P1 | 구현 수락 |
| D-041~D-050 | 확정 기록 | 변경 없음 | — | — |
| R-50 / D-043 | 화면 독립성 필수, A–I | P6 | P6 | 제품 수락 |
| Cp13(COLOR-F) | 색차 잔차, 원인 미확정 | 원인 조사 범위 결정 | P6 | 제품 수락 |
| x59(GEO-G) | 경계 모델 불완전 가설 | 조사 또는 제외 결정 | P6 | 제품 수락 |
| D2 조건부 | 외부 플레이어, 메타데이터, R-50, Cp13 | P6 | P1(내부)은 막지 않음, 기본 전환은 막음 | 기본 전환 |
| D3 encodedDomain | 방향 확정, 실제 overlay 미검증 | P4 | P4 | P4 수락 |
| D6 최종 OPEN | 잠정 보수 거부만 | 전용 fixture와 호환성 평가 | 적격성·fallback | 사용자 정책 |
| 실제 overlay 통합 | 미검증 | P4 | P4 | 제품 수락 |
| task 155 REVIEW | `V3_REVIEW_REQUIRED` 유지, D-050 | P2에서 제품 경로 생명주기 증거(진단 hook 없는 합성기) | P2 | 설계는 막지 않음 |

## 22. 소유자 결정 묶음

| ID | 결정 | 권고 |
| --- | --- | --- |
| O-1 | 통합 경계 B2(엔진 어댑터)와 P1 범위(Preview만, base 영상, 내부 플래그, 기본값은 기존 경로) 승인 | 승인 권고 |
| O-2 | 제품 encodedDomain overlay 변환식: (a) 현재 구조 R(sRGB 값을 709 R′G′B′로) 대 (b) SharedFrameCore(sRGB EOTF → γ1.961). P4 전에 필요 | 정보 제공. P4 전에 측정 비교를 제안 |
| O-3 | DEBUG 합성기와 encodedDomain base 경로 일부를 **진단 없이** Release 엔진 파일로 옮기는 것(기존 DEBUG 파일과 증거는 보존) | 승인 권고 |
| O-4 | P1의 적격성과 fallback 원칙(§11). 내부 플래그 범위에 한정하며, 사용자 정책이 아니다 | 승인 권고 |
| O-5 | P4의 편집 중 layer와 burn-in 이중 구조 허용 여부 | P3 뒤에 결정 |
| O-6 | P1 플래그 형태: DEBUG 실행 인수만 / Release 내부 설정 | DEBUG 실행 인수만 권고 |
| O-7 | Export에 같은 어댑터를 쓰는 것(Export 동작 변경, gate와 연결) | P4 뒤에 결정 |
| O-8 | 실제 미디어 지정: Thumbnail1, 05 Reading Light(wav/mp4)의 사용 승인과 격리 사본 위치 | 필요 시 지정 |
| O-9 | P1 구현·빌드·실행 승인(각각 별도, README 자원 절차) | — |
