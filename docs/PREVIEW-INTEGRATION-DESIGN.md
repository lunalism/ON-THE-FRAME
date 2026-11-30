# 제품 Preview 통합 설계 — encodedDomain 공유 프레임 경로

- **작업:** SP-EXPORT-E4D-V32-CHECKPOINT-AND-PRODUCTION-PREVIEW-DESIGN-157 (2026-11-30), 승인 반영 SP-EXPORT-E4D-P1-PRODUCTION-PREVIEW-MINIMAL-INTEGRATION-158
- **상태:** task 157 설계 초안에 task 158 소유자 결정(O-1~O-13, D-051)을 반영했다. **승인된 범위는 P1 구현(소스 작성)뿐이다.** 컴파일·빌드·시험 실행·앱 실행, 기본 경로 활성화, overlay·Export 통합은 승인되지 않았다. 아래 §0이 이 문서의 현행 승인 상태다. §1–§22는 task 157 설계 기록이며, §0과 충돌하면 §0이 우선한다.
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
  - 대신 대기 시간을 줄인다. 아직 시작하지 않은 요청은 렌더 전 generation 검사로 바로 취소 완료되므로, 기다림은 진행 중인 렌더 1회로 제한된다.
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
