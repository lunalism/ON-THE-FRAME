# shared-playback-v3 — 공유 재생 검증 계약과 오프라인 검증기

> 작업: SP-EXPORT-E4D-SHARED-PLAYBACK-V3-OFFLINE-VALIDATOR-151 (2026-11-30).
>
> **확정(소유자 승인 2026-11-30 KST):**
> - 이 문서의 계약 `shared-playback-v3` ([D-044](../DECISIONS.md#1-확정-결정))
> - 통제 검증에서 증명된 STALE의 허용 오차 0
>
> 관련 승인은 D2 조건부([D-045](../DECISIONS.md#1-확정-결정)), D3 방향([D-046](../DECISIONS.md#1-확정-결정)), D6 잠정 정책([D-047](../DECISIONS.md#1-확정-결정))이다.
>
> **이 문서가 승인하지 않는 것:**
> - 제품 통합·제품 렌더링 변경
> - 커밋·push
> - 출시 gate 제거
> - DEBUG 런타임 실행. 앱 빌드·실행을 포함하며, 별도 승인이 필요하다.
>
> **구분:**
> - 승인된 설계: §1–§6
> - 구현한 오프라인 도구: §7
> - 실행한 오프라인 검증: §8
> - 과거 증거 재연: §9
> - 향후 런타임 검증: §10
>
> 제품 수락은 없다.
>
> **v3.2 런타임 전 수정(소유자 승인 2026-11-30 KST, SP-EXPORT-E4D-V3-STORAGE-RECOVERY-AND-RUNTIME-HARDENING-154):** S05 대체 판정의 계약 불일치를 고쳤고, 요구된 대체가 실제로 일어나지 않으면 INCOMPLETE로 판정하도록 했다. 종료 뒤 관측 증거와 시나리오 체크포인트도 추가했다. 내용은 §13이다. 새 런타임 증거를 보기 전에 한 수정이다.
>
> **v3.1 정교화(소유자 승인 2026-11-30 KST, SP-EXPORT-E4D-SHARED-PLAYBACK-V3-FINALIZATION-AND-RUNTIME-PREP-152):** 시작 프레임 이월 조건, `END_BOUNDARY_UNRESOLVED`, host 시각 역행 분류. 내용은 §12, 런타임 시나리오 계획은 §12.8이다. §1–§11의 원문은 task 151 기록으로 그대로 두고, 바뀐 해석은 §12에 적는다.

## 1. 범위와 가정

- **검증 대상:** 통제된 조건에서 **획득한 video-output 증거**.
- **증명하지 않는 것:**
  - 실제 화면 표시
  - 제품 재생의 정확성
  - 화면 간 색 정확성(R-50)
  - 내보내기 수락
  - 성능
  - 출시 준비
- **지원 범위:** 명시적으로 지원하는 **고정 프레임레이트(CFR)** 검증 fixture만 다룬다. 가변 프레임레이트는 지원하지 않는다.
- **매개변수:** 프레임레이트 p/q(유리수), 프레임 수, 길이(= 프레임 수 × q/p), 그리고 fixture별 신원 규칙·형식·첨부·ROI 기준.
  - 현재 fixture(task 117 SD709 ×3)의 값은 30/1 fps, 90프레임, 길이 90/30, 신원 (0xE2, k mod 30)이다.
  - 이 값들은 **fixture 전용**이며 제품 요구사항이 아니다.

## 2. 시각 의미

- **정확한 유리수 연산만 쓴다.** 프레임 구간 판정에 부동소수를 쓰지 않는다.
- **입력 시각:** `"n/d"`, `{value, timescale}`, `[n, d]`. 정수만 허용한다.
  - 0 < d ≤ int32, |n| ≤ int64 (CMTime 범위)
  - float, bool, 0 이하 timescale, 범위 밖 값은 **입력 오류**다. 고쳐서 받아들이지 않는다.
  - host 시각 간격(예: maxPollGap)은 CMTime이 아니라서 범위 제한을 적용하지 않는다.
  - Python 정수라서 overflow가 없다.
- **프레임 구간:** frameStart(k) = k·q/p, frameEnd(k) = (k+1)·q/p.
  - 유효 구간은 **반열린 구간** [frameStart(k), frameEnd(k))이다.
  - 정확히 frameEnd(k)인 요청은 k+1에 속한다.
  - 반환 시각은 프레임 격자 위에 있어야 하며, 아니면 FAULT다.
- **시각 종류:**

  | 시각 | 판정에서의 쓰임 |
  | --- | --- |
  | host 시각 | 순서와 진단에만 씀. 요청 시각을 대신하지 않음 |
  | 현재 item 시각 | 기록만 함 |
  | 요청 item 시각 (`itemTime(forHostTime:)`) | 판정에 씀 |
  | 반환 표시 시각 (`itemTimeForDisplay`) | 판정에 씀 |
  | 실제 화면 표시 | 관측하지 않음 |

- **item 끝(현재 fixture):** 유효 프레임은 0–89이고, 마지막 프레임은 89/30에 시작한다. 길이는 90/30이다.
  - 마지막 프레임의 시작은 자연 완료 경계가 **아니다**. 반환 시각 ≥ 길이는 FAULT다.
- **자연 완료**에 필요한 것:
  - 마지막 프레임 증거
  - 권위 있는 end-of-item 이벤트
  - 그 이벤트의 item 시각 = 길이
  - 그 뒤 관측된 rate 0
- 마지막 프레임 시작 시각에 rate 0인 것만으로는 부족하다. 권위 있는 증거가 없으면 INCOMPLETE이고, 요구를 완화하지 않는다.
- **END_HOLD:** end-of-item 뒤의 별도 종료 상태다.
  - 마지막 프레임만 허용한다.
  - 내용·신원·메타데이터가 일치해야 한다.
  - 범위 밖 시각을 만들면 안 된다.
  - 활성 PLAY에서는 적용하지 않는다. end-of-item 전에 요청 ≥ frameEnd(89)이면 STALE이다.
  - 종료 polling(hasNew=false, 버퍼 획득 없음)은 기록만 한다.
  - 종료 획득 수가 시험별 한도(`terminalAcquisitionLimit`, 기본 1)를 넘으면 REVIEW다. 수만으로 결함을 추정하지 않는다.
- [D-018](../DECISIONS.md#1-확정-결정)(끝 위치에서 마지막 유효 프레임 유지)과 충돌하지 않는다.

## 3. 생명주기 모델

**이벤트 종류:**
- 하네스 명령: `seekRequested{id, target, supersedes?}`, `playCommand`, `pauseCommand{itemTime?}`
- 프레임워크 callback: `seekCompleted{id, finished}`, `endOfItem{itemTime}`
- 관측 상태: `observedState{rate}`
- 하네스 표시: `pausedTargetWaitEnd`, `info`

**구간(segment):** 이벤트를 seq 순서로 따라가며 나눈다.

| 구간 | 시작 조건 |
| --- | --- |
| IDLE | 처음 |
| TRANSIENT | seek 대기 중 |
| PAUSED_SEEK | 일시정지 중 seek 완료 |
| PLAY | 시작 프레임 = seek 대상 또는 일시정지 위치 |
| PAUSED | — |
| ENDED | end-of-item |

이벤트가 하나도 없으면 생명주기를 **만들어 내지 않는다**. 이때 구간은 UNSEGMENTED이고 C·A는 INCOMPLETE다.

**seek 규칙:**
- seek 완료 callback은 대상 프레임 렌더보다 먼저 올 수 있다(task 149 관측). 그래서 callback을 화소 준비 완료로 간주하지 않는다.
- **일시정지 seek:**
  - 대상이 아닌 획득은 `PRE_TARGET`으로 기록만 하고 성공으로 세지 않는다.
  - 대상 획득이 필요하다.
  - 대상 획득 뒤 다른 프레임이 오면 FAULT다.
  - 제한 대기가 끝났다는 증거(`pausedTargetWaitEnd`)가 있는데 다른 프레임으로 끝나면 FAULT(잘못된 대상)다.
  - 그 증거가 없으면 INCOMPLETE(관측 부족)다.
  - 획득 없이 바로 재생하면, 뒤따르는 PLAY 구간의 시작 프레임으로 검증한다.
- **취소·대체:**
  - 예상하지 않은 `finished=false`는 FAULT다.
  - 의도적 대체(`supersedes`로 미리 선언)는 FAULT가 아니다. 단, 대체한 seek가 `finished=true`로 끝나고 최종 대상이 맞아야 한다. 완료 callback이 없으면 INCOMPLETE다.
- **예상하지 않은 이벤트(FAULT):**
  - 재생 중 다시 재생 명령
  - end-of-item 뒤 seek 없이 재생 명령(재시작에는 seek가 필요)
  - 재생 중이 아닐 때 end-of-item
  - 요청 없는 seek 완료
  - 범위 밖이거나 격자 밖인 seek 대상

## 4. 영역 A–E

**A. 고유 프레임 연속성·완전성** (구간마다)
- 타임라인 프레임은 **반환 시각**으로 식별한다. 내용 해시나 원본 신원으로 식별하지 않는다. 그래서 원본이 반복돼 화소가 같아도 다른 시각이면 다른 프레임이다.
- 기대 범위는 시작 프레임 s부터 e까지다.
  - e = 마지막 프레임: end-of-item으로 닫힌 구간, 또는 완료가 필요한 시험의 마지막 PLAY 구간
  - 그 밖에는 e = 관측된 최대 프레임
- **누락의 구분:**

  | 분류 | 조건 | 판정 |
  | --- | --- | --- |
  | 증명된 누락 `PROVEN_MISSING_FRAME` | 완전한 렌더 trace에 그 프레임 렌더가 없음 | FAULT |
  | 통제 획득 범위 결함 `CONTROLLED_COVERAGE_FAULT` | trace가 완전하고 polling 최대 간격 < 1프레임인데 획득되지 않음 | FAULT. 검증 계약상의 결함이며 **증명된 제품 렌더링 결함이 아님** |
  | polling 범위 공백 `POLLING_COVERAGE_GAP` | 범위가 입증되지 않음 | INCOMPLETE |

- 구간 안 역행(이전 프레임으로 돌아감)은 `TIMESTAMP_REGRESSION` FAULT다. 승인된 seek로 새 구간이 생긴 경우는 역행이 아니다.
- **시작 프레임 이월** `START_FRAME_CARRIED_OVER`: PLAY 시작 프레임이 구간 직전의 가장 최근 획득과 같은 프레임이고 그 사이에 seek가 없으면, 덮인 것으로 본다.
  - 적용 예: 일시정지 seek로 대상을 이미 획득한 경우, hasNew 의미상 재생에서 다시 오지 않을 수 있다.
  - 그 프레임의 신원·내용 검사는 그대로 적용한다.
  - 이 해석은 계약 문구를 구체화한 것이라 소유자 검토가 필요하다(§11).

**B. 획득 무결성과 반복 획득**
- 모든 원시 이벤트를 보존한다. 순서와 원래 값도 그대로 둔다.
- **필수 필드:** 요청·반환 시각, hasNew, 신원, 형식·크기, 첨부, ROI 해시, ROI. 반복에는 전체 프레임 해시도 필요하다.
- **trace 무결성:** 완전성이 선언되지 않았거나, 레코드가 유실됐거나, host 시각이 seq 순서와 반대이면 INCOMPLETE다.
- PLAY에서 hasNew=false인 획득은 INCOMPLETE(수집 규약 위반)다.
- **반복 분류:**

  | 분류 | 조건 | 판정 |
  | --- | --- | --- |
  | `TRANSITION_REPEAT_COMPATIBLE` | 같은 구간, 연속, 구간 첫 프레임(= 전환 직후 첫 구간 I_s), 두 요청 모두 그 프레임 구간 안, 요청 역행 없음, 신원·ROI·전체 해시 일치, 추가 1회 | OK, 기록 |
  | `MIDSTREAM_REPEAT_COMPATIBLE` | 위 시각·내용 조건은 만족하지만 전환 반복이 아님 | REVIEW |
  | `EXCESS_TRANSITION_REPEAT_COMPATIBLE` | 전환 구간에서 추가 2회 이상, 모두 호환 | REVIEW (횟수만으로 FAULT 아님) |
  | `STALE` | 요청 ≥ frameEnd(k) | FAULT, **허용 오차 0** |
  | `AHEAD` | 요청 < frameStart(k) | FAULT |
  | `CONFLICTING_REPEAT` | 같은 검증 맥락에서 같은 타임라인 프레임인데 신원·메타데이터·ROI 해시·전체 해시가 다름 | FAULT. 색 모드가 다른 맥락끼리는 비교하지 않음 |
  | `NONCONSECUTIVE_REPEAT` | 구간 안에서 나중 프레임 뒤에 이전 프레임 | FAULT (`TIMESTAMP_REGRESSION`) |
  | `INSUFFICIENT_EVIDENCE` | 필수 증거 누락 | INCOMPLETE. 값을 추정하지 않음 |

- 구간 안 요청 시각이 역행하면 `REQUEST_REGRESSION` FAULT다.
- IOSurface ID나 버퍼 주소가 같다는 것은 정확성의 증거도, 인과 관계의 증거도 아니다.

**C. 생명주기·구간 전환:** §3과 자연 완료(§2).

**D. 시각·화소·신원·메타데이터 일치** (task 146 요구 유지)
- 신원(fixture: (0xE2, k mod 30), 원본 반복 경계 포함), 형식, 크기, 첨부 정보
- ROI: 균일하고, 사전 기준과의 차이 ≤ 0.5. 허용 오차를 약하게 하지 않는다.
- seek 반환 시각이 정확해야 한다.
- compositor 실패와 하네스 오류는 FAULT다.
- **seek Preview/Reader 비교:** 덤프 파일이 있으면 **직접 바이트 비교**(`BYTES_EQUAL_DIRECT`), 없으면 **기록된 SHA-256 비교**(`RECORDED_SHA256_EQUAL`). 해시만 비교한 것을 바이트 비교라고 부르지 않는다. 덤프와 기록 해시가 다르면 INCOMPLETE(증거 무결성)다.
- **재생 Preview/Reader 표본(새 요구):** 표본 계획은 새 런타임 증거를 보기 전에 정했다. 현재 fixture는 다음과 같다.
  - 시작: 0
  - 내부: 15, 45
  - 원본 반복 경계: 29/30, 59/60
  - 마지막: 89
- 각 표본에는 Preview 재생 전체 해시와 Reader 해시가 필요하다. 없으면 INCOMPLETE이고, 없는 Reader 해시를 만들어 내지 않는다.

**E. 관측성·출처:** OBSERVED / INFERRED / NOT_OBSERVABLE로 따로 보고한다.
- AVFoundation 내부의 렌더→획득 인과 증명을 요구하지 않는다.
- A–D 판정을 올리거나 내리지 않는다.
- 관측 불가한 출처는 A–D의 필수 증거 누락과 다르다.
- 화면 표시를 검증했다고 주장하지 않는다.
- 비공개 API 조사나 추가 출처 추적은 승인되지 않았다.

## 5. 종합 판정

우선순위 순서:

| 판정 | 조건 |
| --- | --- |
| `V3_INPUT_INVALID` | 형식이 깨졌거나 지원하지 않는 증거. 실패로 닫으며, 재생 결함이 아님 |
| `V3_FAULT` | A–D에서 독립적으로 확립된 결함 |
| `V3_INCONCLUSIVE` | 결함은 없지만 필수 증거·범위가 불완전 |
| `V3_REVIEW_REQUIRED` | 호환되지만 검토가 필요한 이벤트 |
| `V3_NO_FAULT_OBSERVED` | 선언한 범위의 필수 요구를 모두 충족 |

- 영역별 결과와 모든 finding은 상위 판정과 관계없이 보고한다.
- `V3_NO_FAULT_OBSERVED`는 제품·화면·화면 간·내보내기·성능 수락이나 출시 준비를 뜻하지 않는다.
- 맥락(색 모드)마다 판정하고, 종합은 가장 나쁜 맥락을 따른다.

## 6. 증거 형식 `shared-playback-v3-evidence/1`

```
{schema, scope{frameRate, frameCount, duration?, identity?, format, width, height, attachments, roiTolerance,
               paritySamplePlan, completionRequired, terminalAcquisitionLimit, pausedSeekTargetRequired},
 contexts[{id, mode, roiReferences, trace{complete, dropped, maxPollGap?, renderTraceComplete?, events[], acquisitions[], polls[], renders[]},
           seekParity[{target, preview{returned, sha256, file?, obs?}, reader{...}}], readerSamples[{frame, sha256, file?}], compositor{}, errors[]}]}
```

모든 레코드에는 고유 정수 `seq`와 유한한 host 시각 `t`가 있다.

## 7. 오프라인 검증기 (구현)

`app/diagnostics/SharedPlaybackV3/`에 있다. Python 표준 라이브러리만 쓰고, 결정적이다. AVFoundation·앱·Swift·Xcode 산출물·실시간 polling에 의존하지 않는다.

| 파일 | 역할 |
| --- | --- |
| `shared_playback_v3.py` | ① 입력 검증 ② 정확한 유리수 시각 ③ 생명주기 구간 ④ A–E 평가 ⑤ 종합 판정 ⑥ JSON·Markdown 보고 |
| `adapters.py` | task 146·149 결과 JSON → v3 증거. 명시적이고 읽기 전용. 매핑·사용 불가 필드·유도 내역을 기록하고, 필수 증거와 생명주기를 만들어 내지 않음 |
| `replay.py` | 읽기 전용 재연. 출력 폴더가 증거 폴더 안이면 거부. 검증기 소스 해시·입력 해시·명령을 `run-info.json`에 기록 |
| `test_shared_playback_v3.py` | 합성 시험(unittest) |

```
python3 -I -B app/diagnostics/SharedPlaybackV3/test_shared_playback_v3.py -v
python3 -I -B app/diagnostics/SharedPlaybackV3/replay.py --task146 <146 dir> --task149 <149 dir> --refs <145 predeclared-references.json> --out <새 폴더>
```

## 8. 실행한 오프라인 검증 (2026-11-30)

- **결과 폴더:** `/Volumes/Data/ON-THE-FRAME-Builds/Results/SpExportE4d-PlaybackV3-20261130-01/` (`manifest.sha256`)
- **합성 시험: 104개 실행, 104 통과.** 다루는 범주:
  - 시각·입력 14
  - 연속성·반복 23
  - 생명주기 21
  - item 끝 17
  - 화소·일치 17
  - 관측성·종합 10
  - adapter 2
- 기대값은 모두 시험 안에 손으로 썼다.
- **mutation 점검 9/9 탐지.** 규칙을 하나씩 끈 사본(STALE, AHEAD, 전환 반복 한도, 재생 도중 반복 REVIEW, 반열린 경계, 완료 요구, 내용 충돌, seek를 넘는 이월, 대체 요구)에 대해 같은 시험이 모두 실패했다.
  - 이 점검 중 시험 공백 1개를 찾아 시험을 추가했다(seek를 넘는 이월). 기존 기대값은 바꾸지 않았다.

## 9. 과거 증거 재연 (오프라인 재해석이며 새 런타임 시험 아님)

| 재연 | 모드 | A | B | C | D | 판정 |
| --- | --- | --- | --- | --- | --- | --- |
| TASK146_V3_OFFLINE_REPLAY | linearLight / encodedDomain | INCOMPLETE | INCOMPLETE | INCOMPLETE | INCOMPLETE | **V3_INCONCLUSIVE** |
| TASK149_V3_OFFLINE_REPLAY | linearLight / encodedDomain | OK | OK | INCOMPLETE | INCOMPLETE | **V3_INCONCLUSIVE** |

**task 146** (두 모드 공통):
- 획득 91회, 고유 90개.
- 생명주기 이벤트·요청 시각·hasNew·해시·완전성 선언이 없다.
- frame 0 반복은 INSUFFICIENT_EVIDENCE다.
- seek 5개는 Preview와 Reader가 직접 바이트 비교로 같다.
- 재생 표본은 없다.

**task 149** (두 모드 공통):
- 획득 96회(재생 91, 일시정지 seek 5), 고유 90개.
- frame 0 반복은 `TRANSITION_REPEAT_COMPATIBLE`이다.
- 연속성 0–89, STALE·AHEAD 0건.
- seek 5개는 직접 바이트 비교로 같다.
- INCOMPLETE 원인은 두 가지다.
  - 권위 있는 end-of-item 이벤트가 기록되지 않음(루프 종료 표시는 end-of-item으로 바꾸지 않음)
  - 재생 Preview/Reader 표본 8개가 없음

재연 결과는 과거 판정을 **대체하지 않는다**:

| 작업 | 판정 |
| --- | --- |
| task 145 | SHARED_CORE_PROOF_PASS (프레임 1개) |
| task 146 | PLAYBACK_TIMING_OR_PIXEL_FAIL |
| task 147 | V2_INCONCLUSIVE |
| task 149 | DIAG149_NO_FAULT_OBSERVED_REPEAT_RECORDED |

## 10. 향후 런타임 검증 (미실행, 별도 승인 필요)

현재 증거로 채울 수 없는 것:
- 권위 있는 end-of-item 이벤트(`AVPlayerItemDidPlayToEndTime`)와 종료 상태
- 일시정지 위치의 item 시각
- 재생 Preview/Reader 표본(§4 D 계획)
- 재개 재생, 빠른 전환, 의도적 seek 대체
- END_HOLD와 끝난 뒤 재시작
- 완전한 poll 목록 또는 polling 범위 증거

## 11. 계약 해석상의 모호점 (소유자 검토)

1. **시작 프레임 이월**(§4 A): 일시정지 seek로 대상을 획득한 뒤 재생할 때 같은 프레임이 다시 오지 않는 것을 누락으로 보지 않는다. seek를 넘어서는 적용하지 않는다.
2. **PLAY 중 끝 경계 경합:** end-of-item 알림 전에 요청 ≥ 길이로 마지막 프레임을 받으면 STALE FAULT다. 실제 런타임에서 알림이 늦게 오는 경합이 생기면 결함으로 보일 수 있다. 허용 오차 0 승인에 따라 그대로 두고, 관측되면 보고한다.
3. **host 시각 비단조**는 재생 결함이 아니라 trace 무결성 문제로 보고 INCOMPLETE로 분류했다.

> **§11 해소 상태(2026-11-30, task 152):** 1·2·3은 소유자 승인 A·B·C로 정해졌다(§12.1–§12.3). 아래 4·5는 task 152 준비 중 새로 확인한 열린 질문이며, 소유자 결정 전까지 규칙을 바꾸지 않는다.

4. **재생 중 seek 뒤의 이전 버퍼(S06):** seek 완료 callback은 대상 렌더보다 먼저 올 수 있다(task 149 관측). 재생 중 seek 뒤에 이전 위치의 버퍼가 PLAY 구간에서 획득되면, 동결된 규칙은 AHEAD 또는 TIMESTAMP_REGRESSION FAULT로 판정한다. 일시정지 seek의 `PRE_TARGET` 같은 허용은 재생 중 seek에는 **없다**. 런타임에서 관측되면 그대로 보고하고 판정 규칙 변경은 별도 승인을 받는다.
5. **S01 재생 표본 frame 0:** 이월된 시작 프레임은 재생 표본이 아니다(§12.1). 하네스가 PLAY 중에 frame 0을 새로 획득하지 못하면 표본 0은 MISSING이고 S01은 INCONCLUSIVE다.

## 12. v3.1 소유자 승인 정교화 (2026-11-30 KST, SP-EXPORT-E4D-SHARED-PLAYBACK-V3-FINALIZATION-AND-RUNTIME-PREP-152)

소유자는 task 151 보고를 검토한 뒤 세 가지 해석을 승인했다(A·B·C). D-044의 다른 내용은 바뀌지 않는다. 기록은 [D-048](../DECISIONS.md#1-확정-결정)이다.

### 12.1 시작 프레임 이월(조건부, 승인 A)

일시정지 중에 이미 획득한 프레임이 다음 PLAY 구간의 첫 연속성 요구를 채울 수 있다. **아래 조건이 모두 성립할 때만** 인정한다. 하나라도 성립하지 않으면 인정하지 않고, 누락은 기존 연속성·완전성 규칙(§4 A)으로 분류한다.

1. 후보는 그 PLAY 구간 직전의 가장 최근 획득이고, 필수 필드와 전체 해시가 있다.
2. 반환 시각이 새 구간의 예상 시작 프레임이다.
3. 구간 시작 위치(seek 대상 또는 기록된 일시정지 item 시각)와 후보의 요청 시각이 그 프레임의 반열린 구간 안이다.
4. 같은 렌더 맥락이다(`renderContext`가 기록되면 일치해야 한다).
5. 후보 뒤에 seek, `contextInvalidated`(item 교체·미디어 변경·편집·렌더 설정 변경)가 없다. 후보를 만든 앞선 seek는 결격이 아니다.
6. 생명주기 관계가 명시적 증거로 뒷받침된다. 일시정지 seek 완료 뒤 재생이거나, 일시정지 item 시각이 기록된 재개여야 한다.
7. 신원·ROI·메타데이터가 유효하고, 같은 프레임의 다른 획득과 내용이 충돌하지 않는다.
8. 결정을 `carryForward` 기록으로 남긴다: 출처 seq·구간, 도착 구간, 인정 여부, 불인정 이유.

- 시나리오 사이에서는 이월하지 않는다. 시나리오는 별도 맥락이고, 다른 시나리오·렌더 맥락으로 표시된 레코드는 제외하며 `SCENARIO_ISOLATION`(INCOMPLETE)으로 보고한다.
- host 시각 순서를 믿을 수 없는 범위(§12.3)에 걸치면 이월을 인정하지 않는다.
- 획득을 만들어 내지 않는다. 다음 수를 따로 보고한다: 실제 PLAY 획득 수, PLAY 고유 프레임 수, 이월로 채운 시작 프레임 수, 구간별 유효 범위(`counts`, `coverage`).
- **이월된 프레임은 실제 PLAY 획득이 아니며 재생 Preview/Reader 표본을 채우지 않는다.** 일시정지 획득을 PLAY 획득으로 표시하지 않는다.
- 결과 코드는 task 151과 같은 `START_FRAME_CARRIED_OVER`(OK)를 유지한다.

### 12.2 끝 경계 경합 `END_BOUNDARY_UNRESOLVED`(승인 B)

- 일반 활성 PLAY에서 증명된 STALE·AHEAD는 계속 **허용 오차 0으로 FAULT**다. 시각 epsilon이나 유예 시간을 두지 않는다.
- 마지막 프레임 시작(fixture 89/30)과 item 길이(90/30)는 다른 경계다. 마지막 프레임 시작은 완료가 아니다.
- end-of-item 알림이 관측되기 전에 요청 ≥ item 길이로 받은 획득을 END_HOLD로 보지 않는다.
- **`END_BOUNDARY_UNRESOLVED`(B INCOMPLETE)** 는 다음이 모두 성립할 때만 적용한다.
  - 요청 시각 ≥ 선언된 item 길이
  - 반환 프레임이 마지막 유효 프레임이고 반환 시각이 격자 위·범위 안
  - hasNew=true, 요청 역행 없음
  - 필수 필드·전체 해시가 있고 신원·ROI·메타데이터가 유효하며, 마지막 프레임의 다른 획득과 내용이 같음
  - 기록이 일반 활성 PLAY를 확립하지 않음. 획득 시점의 item 현재 시각이 마지막 프레임 시작보다 앞서면 일반 활성 PLAY가 확립된 것이고, 기존 STALE 규칙을 쓴다.
  - 그 PLAY 구간에서 아직 end-of-item이 관측되지 않음(종료 순서 모호)
- finding에는 뒷받침 증거와 빠진 증거를 함께 적는다.
- 나중에 end-of-item 알림이 와도 **자동으로 해소하지 않는다.** 미해결 종료 경합을 자동 수락하는 규칙은 없다.
- 계속 FAULT인 경우:
  - item 정상 구간 안의 STALE
  - AHEAD
  - 끝 경계의 마지막이 아닌 버퍼
  - 마지막 프레임 내용·신원 불일치(`CONFLICTING_REPEAT` 등)
  - 격자 밖 반환 시각
  - 범위 밖 반환 시각
  - 그 밖의 독립 결함
- 구분하는 상태:
  - 새 버퍼 없는 poll(기록만 함)
  - 새 버퍼 획득
  - 유효한 END_HOLD(end-of-item 뒤)
  - `END_BOUNDARY_UNRESOLVED`
  - 증명된 잘못된 활성 PLAY 획득
- 자연 완료 요구(§2)와 D-018은 그대로다. rate 0만으로 완료를 추정하지 않는다.

### 12.3 host 시각 역행(승인 C)

- 기록된 host 시각이 seq 순서와 반대로 가는 것은 **증거 무결성 문제**다(B INCOMPLETE `TRACE_INTEGRITY`). 그 자체를 재생 시각 역행의 증거로 쓰지 않는다.
- 영향 범위(창)를 seq 구간으로 보고하고, 원래 seq·host 시각을 그대로 함께 적는다(`hostClock.windows`). 레코드를 다시 정렬하거나 고치지 않는다.
- 순서에 의존하는 FAULT가 창 안에 있으면 증명된 것으로 보지 않고 INCOMPLETE로 낮춘다(`orderingUntrusted`, `ORDERING_UNTRUSTED`).
  - 획득 순서 의존: `REQUEST_REGRESSION`, `TIMESTAMP_REGRESSION`
  - 구간 소속 의존: STALE, AHEAD, 구간 시작 전 프레임, 대상 안정성, 생명주기 이벤트, 종료 프레임, 범위 결함. 창 안에 생명주기 이벤트가 있을 때만 낮춘다.
- 창 밖에서 증명된 요청·반환 시각 역행, 신원·내용 결함처럼 순서와 무관한 결함은 FAULT를 유지하며, 기존 우선순위로 종합 판정을 정할 수 있다.
- 승인된 seek(뒤로 가는 seek 포함)는 새 구간을 만들며 역행이 아니다.
- host 시각이 숫자가 아니거나 유한하지 않은 **형식 오류**는 계속 `V3_INPUT_INVALID`다. 형식이 맞는 역행은 INCOMPLETE다.

### 12.4 검증기 v3.1 변경(오프라인)

- `VERSION = "shared-playback-v3.1"`. 스키마 이름은 `shared-playback-v3-evidence/1` 그대로이며, 선택 필드만 추가했다(§12.7). task 151 증거와 adapter는 바뀌지 않았다.
- **원시 증거 보존 결함 수정:** task 151 검증기는 호출자의 증거 객체에 `_comparison`·`_paritySamples` 키를 써 넣었다. 그 결과 task 151 재연의 `*.evidence.json`에 이 두 키가 들어 있다(판정 영향 없음). v3.1은 맥락을 복사해서 평가하며 입력을 바꾸지 않는다.
- seek 방향은 seek 요청 시점에 기록된 item 시각으로만 정한다(BACKWARD/FORWARD/SAME_POSITION/UNKNOWN). 대상 이름으로 추정하지 않는다.
- 대체가 선언된 seek가 `finished=true`로 끝나면 `SUPERSESSION_NOT_EXERCISED`(OK, 기록)이고 `cancellationObserved: false`다. 취소가 실제로 관측된 경우와 구분한다. 결과 위치는 대체한 seek가 정한다.
- 완료 요구는 end-of-item으로 닫힌 구간에 적용한다. 그 뒤의 재시작 구간은 방문한 범위의 연속성만 본다. 맥락 안에 end-of-item이 전혀 없을 때만 마지막 PLAY 구간에 완료를 요구한다.
- 런타임 구동기 `validate_runtime.py`를 추가했다. 앱이 선언한 범위·시나리오 요구가 동결 계획(§12.8)과 다르면 `V3_INPUT_INVALID`(RUNTIME_PLAN_MISMATCH)다. ROI 기준은 앱이 아니라 task 145 사전 기준 파일에서 넣는다. 빠진 시나리오는 `SCENARIO_MISSING`이며 판정은 INCONCLUSIVE 이상이다.

### 12.5 바뀐 기존 시험 기대값(1건)

| 시험 | 이전 기대(task 151) | 새 기대(task 152) | 근거 |
| --- | --- | --- | --- |
| `EndOfItem.test_end_hold_during_active_play_is_stale` | `V3_FAULT`, `STALE`, END_HOLD 아님 | `V3_INCONCLUSIVE`, `END_BOUNDARY_UNRESOLVED`(INCOMPLETE), END_HOLD 아님, STALE 아님 | 소유자 승인 B, §12.2. 기록이 일반 활성 PLAY를 확립하지 않는 마지막 프레임·요청 ≥ 길이 획득이다. 일반 활성 PLAY의 STALE은 새 시험 `test_end_boundary_active_play_stale_remains_fault`가 지킨다 |

다른 기존 시험 103개의 기대값은 바뀌지 않았다.

### 12.6 실행한 오프라인 검증 (2026-11-30, task 152)

- **결과 폴더:** `/Volumes/Data/ON-THE-FRAME-Builds/Results/SpExportE4d-RuntimePrep-20261130-01/`
- **합성 시험: 163개 실행, 163 통과.** 기존 범주는 104개다(§8). 새 범주는 다음과 같다.

  | 범주 | 시험 수 |
  | --- | --- |
  | 시작 프레임 이월 | 16 |
  | 끝 경계 | 15 |
  | host 시각 | 10 |
  | 시나리오 요구·seek | 12 |
  | 런타임 구동기 | 6 |

- **mutation 점검 16/16 탐지.** 기존 9개에 7개를 더했다: 이월 자격 검사, 이월 맥락 무효화, 실제 PLAY 표본 구분, 종료 마지막 프레임 요구, 일반 PLAY STALE 보호, 종료 모호성 제한, host 시각 순서 무효화.
  - 기존 `carry_over_crosses_seek` 하나만 끈 사본은 v3.1에서 살아남았다. 같은 규칙을 두 곳(TRANSIENT 경계, 사이 이벤트 검사)에서 지키기 때문이다(`mutation-check-dryrun.log`). 그래서 이 mutation은 두 곳을 함께 끄도록 바꿨다.
- **과거 재연:** task 146·149 모두 **V3_INCONCLUSIVE**이고, finding은 task 151 재연과 같다. 이월은 인정되지 않았고(149: 시작 전 일시정지 획득 없음), host 시각은 단조, `END_BOUNDARY_UNRESOLVED`는 없다. 149의 frame 0 반복은 계속 `TRANSITION_REPEAT_COMPATIBLE`이다.

### 12.7 증거 형식 v3.1 선택 필드 (스키마 이름 그대로)

- 맥락: `scenario`, `renderContext`, `requirements{fullPlayback, completionRequired, paritySamplePlan, terminalAcquisitionLimit, pausedSeekTargetRequired, backwardSeekRequired, restartRequired, requiredPlayTransitions[afterPausedSeek|resume|seekWhilePlaying], supersessionRequired, seekParityTargets}`
  - `fullPlayback: true`이면 필수 표본 집합(범위 수준)과 완료 요구를 뺄 수 없다. 빼면 입력 오류다.
- 이벤트: `contextInvalidated{reason: itemReplaced|mediaChanged|edit|renderConfigChanged|other}`. `seekRequested.itemTime`은 방향 판정에 쓴다.
- 레코드: `scenario`, `renderContext`. 획득의 `itemCurrentTime`은 끝 경계 판정에 쓴다.

### 12.8 동결 런타임 시나리오 계획 (task 152 선언, 런타임 증거 생성 전)

맥락 id는 `<mode>/<Sxx>`이고, 두 모드 × 7개 = 14개다. 요구는 `validate_runtime.py`의 `SCENARIOS`와 같다.

| 시나리오 | 내용 | 완료 요구 | 재생 표본 | 그 밖의 선언 요구 |
| --- | --- | --- | --- | --- |
| S01 전체 재생·완료 | seek 0 → 재생 → 자연 완료 → END_HOLD polling 0.5 s → seek 0 → 재시작 → frame ≥ 15 획득 뒤 일시정지 | 예 | 0, 15, 29, 30, 45, 59, 60, 89 (`fullPlayback`) | 종료 획득 한도 1, `restartRequired`, 전환 afterPausedSeek ×2 |
| S02 일시정지·재개 | seek 0 → 재생 → frame ≥ 40 획득 뒤 일시정지(위치 기록) → 0.3 s → 재개 → 자연 완료 | 예 | 없음 | 전환 afterPausedSeek, resume |
| S03 일시정지 seek 뒤 재생 | seek 10(일시정지, 대상 획득) → 재생 → 자연 완료 | 예 | 없음 | 전환 afterPausedSeek |
| S04 빠른 전환 | seek 0 → 재생 → PLAY 획득 2개 뒤 일시정지 → seek 5(대상 획득) → 재생 → 2개 뒤 일시정지 → 재생 → 자연 완료 | 예 | 없음 | 전환 afterPausedSeek ×2, resume |
| S05 의도적 seek 대체 | 대체 의도 선언 → seek 20 → 즉시 seek 40(`supersedes`) → 두 callback → 대상 40 획득 | 아니오 | 없음 | `supersessionRequired` |
| S06 재생 중 뒤로 seek | seek 0 → 재생 → frame ≥ 30 획득 → 현재 item 시각을 기록하고 seek 20 → 재생 계속 → 자연 완료 | 예 | 없음 | `backwardSeekRequired`, 전환 afterPausedSeek, seekWhilePlaying |
| S07 기존 일시정지 seek 비교 | 3, 15, 29, 31, 75 일시정지 seek, Preview·Reader 직접 바이트 비교 | 아니오 | 없음 | `seekParityTargets` 3, 15, 29, 31, 75 |

- 모든 시나리오에서 일시정지 seek는 대상 획득이 필요하다(`pausedSeekTargetRequired`).
- 재생 표본은 S01의 **실제 PLAY 획득**만 쓴다. 표본은 Preview 전체 해시와 Reader 해시의 기록 비교(`RECORDED_SHA256_EQUAL`)다.
  - 해시 대상 바이트: 420v의 보이는 행만. Y 평면 1080행 × 1920바이트, 이어서 CbCr 평면 540행 × 1920바이트. 행 padding은 제외한다.
  - Preview와 Reader가 같은 정의를 쓴다. task 149 `hashes(full:)`, `dumpPlanes`와 같다.
- S07은 Preview와 Reader 덤프 파일을 직접 바이트로 비교한다(`BYTES_EQUAL_DIRECT`).
- 부분 시나리오는 방문하지 않은 프레임을 요구하지 않는다. 그래도 전체 재생의 필수 표본 집합은 약해지지 않는다.

## 13. v3.2 런타임 전 수정 (2026-11-30 KST, SP-EXPORT-E4D-V3-STORAGE-RECOVERY-AND-RUNTIME-HARDENING-154)

새 런타임 증거는 아직 없다. 아래 수정은 모두 이미 승인된 계약에 맞추기 위한 것이며, 판정 결과를 보고 규칙을 바꾼 것이 아니다. 기록은 [D-049](../DECISIONS.md#1-확정-결정)이다. V3.1 구현과 동결 기록(커밋 `3c019cf`, `Results/SpExportE4d-RuntimePrep-20261130-01/FROZEN-V3.*`)은 그대로 보존한다.

### 13.1 S05 대체 판정 (근본 원인과 수정)

- **근본 원인:** V3.1 검증기(`shared_playback_v3.py` 238–239행)는 `supersedes`가 pending이 아닌 seek를 가리키면 무조건 `UNEXPECTED_LIFECYCLE_EVENT` FAULT로 판정했다.
  - 이 규칙은 계약 §3에 없었다.
  - task 152 지시("첫 seek가 대체보다 먼저 끝날 수 있다. 실제 결과를 기록하라")와도 맞지 않았다.
  - 이 순서를 다루는 시험도 없었다(task 153에서 확인).
- **수정한 판정** (기록된 순서로만 판정하고, 순서를 바꾸거나 pending 상태를 만들어 내지 않는다):

  | 경우 | 순서 | 결과 |
  | --- | --- | --- |
  | A 실제 대체 | A 요청 → B 요청(대체 선언) → A `finished=false` → B 성공 | `SEEK_SUPERSEDED_AS_INTENDED`(OK), 취소 관측됨 |
  | B 겹친 요청, 둘 다 성공 | A 요청 → B 요청 → A 성공 → B 성공 | `SUPERSESSION_NOT_EXERCISED`(OK), 취소 관측 안 됨 |
  | C 대체 요청 전에 A 완료 | A 요청 → A 성공 → B 요청(A 대체 선언) → B 성공 | `SUPERSESSION_NOT_EXERCISED`(OK), 순차 완료(`sequential: true`) |

- C는 A의 성공 완료와 B 요청 사이에 다른 생명주기 이벤트(재생·일시정지·end-of-item·맥락 무효화·다른 seek)가 없을 때만 인정한다.
- **계속 FAULT인 경우:**
  - 알 수 없는 seek 참조(`UNEXPECTED_LIFECYCLE_EVENT`)
  - 자기 자신 참조, 다른 item의 seek 참조, 이미 실패한 seek 참조, 다른 이벤트가 끼인 뒤의 소급 대체 주장(`INVALID_SUPERSESSION_REFERENCE`)
  - 선언 없는 `finished=false`
  - 대체한 seek의 실패
  - 중복 완료 callback
  - 잘못된 최종 대상
- 다른 시나리오로 표시된 레코드는 계속 제외된다(`SCENARIO_ISOLATION`). 그래서 그 seek를 참조하면 알 수 없는 참조로 FAULT다.
- 완료 callback이 없으면 계속 INCOMPLETE다.
- **요구된 대체(S05 `supersessionRequired`)는 실제 취소(경우 A)가 있어야만 충족된다.**
  - 경우 B·C는 `SCENARIO_PRECONDITION_NOT_MET`(C INCOMPLETE)이고 종합 판정은 V3_INCONCLUSIVE다.
  - 독립적으로 증명된 FAULT는 기존 우선순위대로 판정을 정한다.
  - V3.1은 경우 B를 요구 충족으로 잘못 셌다(그 순서를 다루는 시험이 없었다). v3.2에서 고쳤다.

### 13.2 종료 뒤 관측 (`trace.afterClose`, 시나리오 요구 `afterCloseRequired`)

- **단계:**
  1. 활성 기록
  2. 기록 닫기(`closeSeq`, `closeT`)
  3. observer 해제와 item 분리(`observersRemoved`, `observersRemovedSeq`)
  4. 제한된 관측 창(`windowSeconds`, 하네스 0.5초, 획득 루프 밖)
  5. 최종 스냅샷(`finalSnapshotSeq`, `finalSnapshotT`, `finalized`)
- **레코드 처리:**
  - `closeSeq`보다 먼저 seq를 받은 레코드는 활성 기록 중에 관측된 것이므로 늦게 append되어도 저장한다.
  - `closeSeq` 뒤에 seq를 받은 레코드는 늦은 callback으로, 종류별로 세기만 하고 저장하지 않는다(`lateCallbackCount`, `lateByKind`).
- **0의 의미:** 창 안에서 관측되지 않았다는 뜻일 뿐이며, 나중에 올 수 없다는 증명이 아니다. 최종 스냅샷 뒤의 callback은 보고되지 않는다.
- **판정:**

  | 상황 | 판정 |
  | --- | --- |
  | 메타데이터 없음(요구될 때) | `AFTER_CLOSE_OBSERVATION_MISSING` B INCOMPLETE |
  | 완료되지 않음 | `AFTER_CLOSE_OBSERVATION_INCOMPLETE` B INCOMPLETE |
  | `closeSeq` 이후 seq가 저장됨 | `AFTER_CLOSE_INCONSISTENT` B INCOMPLETE |
  | 늦은 callback 있음 | `LATE_CALLBACKS_OBSERVED` B REVIEW (그 자체로 재생 결함이 아님) |
  | 없음 | `NO_LATE_CALLBACK_OBSERVED_WITHIN_WINDOW` OK (창 길이를 함께 적음) |
  | 형식 오류 | `V3_INPUT_INVALID` |

- 과거 증거(146·149)에는 이 요구가 적용되지 않는다.

### 13.3 시나리오 체크포인트와 부분 실행

- **앱이 쓰는 파일**(시나리오가 끝날 때마다, 다음 시나리오를 시작하기 전에):
  - `checkpoints/<mode>-<Sxx>.json` (schema `shared-playback-v3-checkpoint/1`): runId, 범위, 맥락 전체(원시 이벤트·획득·poll·비교·trace 완전성·종료 뒤 관측·요구), 상태(`completed`/`incomplete`).
    - `<name>.tmp`에 쓰고 fsync한 뒤 hard link로 확정한다. 이미 있으면 실패하고 덮어쓰지 않는다.
  - `run-index.json` (`.../run-index/1`): 기대 id 14개, 저장된 체크포인트(SHA-256·상태), 실패. 임시 파일과 rename으로 교체한다.
  - **체크포인트 저장에 실패하면** 실패를 기록하고 실행을 멈춘다.
- **실행 끝:**
  - 집계 증거를 새 파일로 쓴다.
  - 14개가 모두 저장되고 집계 파일도 써진 경우에만 앱이 `run-complete.json`을 쓴다. 이 파일은 index와 집계 파일의 SHA-256을 담는다.
  - 래퍼는 `run-outcome.json`(종료·timeout·guard 중지)만 쓰며, 완료 표식을 만들지 않는다.
- **구동기 `validate_runtime.py --run-dir`:**
  - 완료 표식이 index와 집계 파일을 인증할 때만 집계 파일을 쓴다.
  - 그렇지 않으면 index로 인증된 체크포인트만 복구하고 **PARTIAL**로 보고한다.
    - 부분 실행은 V3_NO_FAULT_OBSERVED나 REVIEW가 될 수 없고 V3_INCONCLUSIVE가 하한이다.
    - 복구한 시나리오에서 증명된 FAULT는 유지한다.
    - 빠진 시나리오·불완전 상태·실패 기록·무시한 임시 파일을 모두 나열한다.
  - index에 오른 증거의 무결성 오류는 재생 결함이 아니라 `V3_INPUT_INVALID`(RUN_EVIDENCE_INTEGRITY)다. 해당 오류: hash 불일치(잘림·변경), 스키마·runId·mode·render context·id 불일치, 중복.
- **한계:** 디렉터리 항목은 fsync하지 않는다. 그래서 전원 손실 때 마지막 link나 rename이 남는다는 보장은 없다.

### 13.4 동결 런타임 계획 변경

- 모든 시나리오 요구에 `afterCloseRequired: true`를 추가했다.
- 나머지 요구(§12.8)와 전체 재생 표본 0, 15, 29, 30, 45, 59, 60, 89는 그대로다.
- S06의 재생 중 seek 뒤 이전 버퍼에 대한 판정(§11 열린 질문 4)은 바꾸지 않았다.

### 13.5 오프라인 검증 (2026-11-30, task 154)

- **결과 폴더:** `Results/SpExportE4d-Hardening-T154-01/`
- **합성 시험: 209개 실행, 모두 통과.** 기존 163개에 추가한 범주:

  | 범주 | 시험 수 |
  | --- | --- |
  | S05 일관성 | 20 |
  | 종료 뒤 관측 | 7 |
  | 체크포인트·부분 실행 | 19 |

  - 기존 기대값은 바꾸지 않았다.
  - 구동기 시험용 합성 증거 생성기(`runtime_evidence`)에는 v3.2 계획에 따라 `afterClose`를 넣었다.
- **mutation 점검 28/28 탐지, 무효 0.**
  - 새 하네스는 변형하지 않은 사본이 같은 환경에서 먼저 통과해야 하고, 시험이 실제로 실행된 경우만 탐지로 센다.
- **정정(task 152 기록):**
  - task 152의 최종 `mutation-check.log`(16/16)는 무효였다. mutant 폴더에 `validate_runtime.py`가 복사되지 않아, 모든 mutant가 시험 실행 전에 import 오류로 "탐지"로 기록됐다.
  - 그 기록은 그대로 보존한다.
  - task 154에서 커밋 `3c019cf`의 V3.1 소스로 같은 16개를 올바른 하네스로 다시 돌렸고, 16/16 탐지(무효 0)로 확인했다(`mutation-v31-recheck.log`).
- **과거 재연:** task 146·149 모두 V3_INCONCLUSIVE다. finding, 영역, 개수, 반복, seek 비교, 증거 파일이 V3.1 재연과 같다.
