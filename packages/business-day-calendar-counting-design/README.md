# 영업일 달력 카운팅 설계 비교

배송 예정일처럼 **주말과 호출자가 넘긴 공휴일을 제외한 영업일**을 세거나, N영업일 뒤 날짜를 구할 때 흔히 쓰는 네 가지 설계를 실행·테스트로 비교한다. 국가별 공휴일 DB는 포함하지 않으며, 휴일은 호출자가 공급한다.

공유 값 타입 `CivilDate`는 `YYYY-MM-DD`를 엄격 파싱하고, `DateTime.utc`가 조용히 정규화하는 불가능한 날짜(`2026-02-29`, `2026-13-01`, `2026-04-31`)를 거절한다. 지원 연도는 **1900..2100**.

## 실행 방법

패키지 디렉터리에서:

```bash
cd packages/business-day-calendar-counting-design
dart --version
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze
dart test
dart run example/business_day_calendar_demo.dart
```

저장소 루트에서:

```bash
dart pub get --directory=packages/business-day-calendar-counting-design
dart analyze packages/business-day-calendar-counting-design
(cd packages/business-day-calendar-counting-design && dart test)
dart run packages/business-day-calendar-counting-design/example/business_day_calendar_demo.dart
```

## 파일 구성

### lib/

- `civil_date.dart`: 검증된 `CivilDate`, epoch day, 요일, `addDays`
- `calendar_errors.dart`: `CalendarErrorCode` + `CalendarException`
- `naive_count.dart`: 설계 A. 폐쇄 구간 + 주 2일 차감 + 휴일 단순 차감
- `daily_scan_calendar.dart`: 설계 B. `[start, end)` 일별 스캔
- `weekly_formula_calendar.dart`: 설계 C. O(1) 평일 공식 + 휴일 리스트 스캔
- `indexed_calendar.dart`: 설계 D. 정렬 인덱스·이진 탐색·`addBusinessDays`·`addHoliday`
- `business_day_benchmark.dart`: B/C/D 마이크로벤치 (인덱스 구축 비용 분리)

### example/

- `business_day_calendar_demo.dart`: 결정적 비교 출력 + 벤치마크

### test/

- `business_day_calendar_test.dart`: 정상·실패·경계 테스트 30개

## 재현 결과 (관측값)

### A. NaiveCount

구간 `[2026-01-01, 2026-01-08]`(양끝 포함) 기준:

| 입력 | 관측값 |
|------|--------|
| B 진리반 `[2026-01-01, 2026-01-08)` (휴일 없음) | **5** |
| A 양끝 포함 (휴일 없음) | **6** (반개구간 대비 +1 과대) |
| A + 주말 휴일 `2026-01-03`(토) | **5** (주말인데도 한 번 더 차감) |
| A + 월요 휴일 중복 2회 | **4** (중복 반복 차감) |

### B / C / D 합의

휴일 입력: `2026-01-01`, `2026-01-03`(토), 중복 `2026-01-01`, `2025-12-25`.

`[2025-12-29, 2026-01-10)` → B=C=D=**9**. Indexed는 평일 유일 휴일만 보관: `[2025-12-25, 2026-01-01]`.

소규모 날짜 교차곱·시드 의사난수 구간에서도 B/C/D가 일치한다.

### D. addBusinessDays

휴일 `2026-01-01`, `2026-01-02`일 때 시작 `2025-12-26`(금):

| 호출 | 관측 결과 |
|------|-----------|
| `add(+0)` on 토 `2025-12-27` | `2025-12-27` (그대로) |
| `add(+1)` | `2025-12-29` |
| `add(+3)` | `2025-12-31` |
| `add(+4)` (새해 연휴 건너뜀) | `2026-01-05` |
| `add(-1)` from `2026-01-05` | `2025-12-31` |

`n != 0`이면 시작일은 세지 않는다. 지원 범위 밖 결과·과도한 offset은 typed `CalendarException`.

## 설계 비교

| 설계 | 정확성 | 복잡도(조회) | 휴일 처리 | 상태/`addBusinessDays` |
|------|--------|--------------|-----------|-------------------------|
| A. NaiveCount | ✗ 양끝·주말휴일·중복 | O(H) | 무검증 차감 | 없음 |
| B. DailyScan | ✓ 반개구간 일별 | O(D) | Set 조회 | 없음 |
| C. WeeklyFormula | ✓ B와 합의 | O(1)+O(H) | 유일 평일 휴일만 | 없음 |
| D. Indexed | ✓ B/C와 합의 | O(log H) 휴일 | 방어 복사·정렬·주말 제거 | `addHoliday`, 이진 탐색 오프셋 |

## 벤치마크 (대략)

측정 환경: Linux x86_64, Dart SDK **3.13.7** (stable) VM. queryPairs=200, repeats=40 (8000 count ops). 짧은 워밍업 후 wall-clock.

| 항목 | 관측 |
|------|------|
| D 인덱스 구축 | ~211 us (1회) |
| B DailyScan count | ~1.82 us/op |
| C WeeklyFormula count | ~0.44 us/op |
| D Indexed count | ~0.37 us/op |
| D addBusinessDays(+5) | ~0.96 us/op |

수치는 환경 의존이다. 테스트는 시간을 assert하지 않는다.

## 헷갈리는 점

### 반개구간 `[start, end)`

같은 날짜는 0. `end`는 포함하지 않는다. 양끝을 넣으면 영업일이 하루 더 잡힌다(A의 실패).

### 주말 위의 휴일

B/C/D는 주말 휴일을 영업일에서 빼지 않는다(이미 주말). A는 뺀다.

### DateTime.utc 정규화

`DateTime.utc(2026, 2, 29)` → `2026-03-01`. `CivilDate`는 `invalidCivilDate`로 거절한다.

## 확인한 Dart 버전

- Dart SDK version: 3.13.7 (stable): 테스트 30개 모두 통과, analyze 0 issue, 데모·벤치마크 실행
