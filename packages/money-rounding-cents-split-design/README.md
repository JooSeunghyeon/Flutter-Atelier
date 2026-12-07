# 금액 반올림 센트 분배 설계 비교

금액을 `double`로 들고 `toStringAsFixed`, `round`, `toInt`로 센트나 원 단위를 만들 때 어디서 값이 틀어지고, 어떤 설계가 합계를 지키는지 확인한다.

## 실행 방법

```bash
# 테스트 실행
dart run test/money_rounding_test.dart

# 데모 실행
dart run src/money_rounding_demo.dart
```

## 파일 구성

### src/

- `bad_design_a.dart`: double + toInt() 절삭 방식 (나쁜 설계 A)
- `bad_design_b.dart`: double + toStringAsFixed/round 혼용 (나쁜 설계 B)
- `money.dart`: 정수 센트 불변 값 타입 (설계 C)
- `rounding_rule.dart`: 반올림 규칙 enum과 floor 나눗셈 기반 적용 함수 (설계 D)
- `percentage_calculator.dart`: 규칙 명시 비율 계산 (설계 D)
- `split_allocator.dart`: 정수 연산 나머지 분배로 합계 보존 (설계 E)
- `money_rounding_demo.dart`: 각 현상과 설계를 보여주는 데모

### test/

- `money_rounding_test.dart`: 재현과 5가지 설계의 성공/실패/경계 테스트 52개

## 재현 결과

### double + toInt() 절삭 (나쁜 설계 A)

`double`을 100배한 뒤 `toInt()`로 절삭하면 부동소수점 오차로 센트 값이 틀린다.

- `19.99 * 100` = 1998.9999999999998 → `toInt()` = 1998 (실제 1999여야 함)
- `1.15 * 100` = 114.99999999999999 → `toInt()` = 114 (실제 115여야 함)

합계 순서에 따라 결과가 다르다:

- [10.10, 20.20, 30.30]을 더한 뒤 변환: 6059 cents
- 각각 변환한 뒤 더함: 6060 cents

### double + toStringAsFixed/round 혼용 (나쁜 설계 B)

같은 입력에 대해 `toStringAsFixed(2)`와 `round()`가 서로 다른 센트를 낸다.

- `2.675`: toStringAsFixed → 267 cents, round → 268 cents
- `1.005`: toStringAsFixed → 100 cents, round → 100 cents

특수 문자열:

- `(-0.001).toStringAsFixed(2)` = "-0.00" (파싱 시 주의)
- `(1e21).toStringAsFixed(2)` = "1e+21" (지수 표기)

NaN/Infinity:

- `double.nan.round()` → `UnsupportedError`
- `double.infinity.toInt()` → `UnsupportedError`

## 설계 비교

| 설계 | 정확성 | 합계 보존 | 규칙 명시 | 한계 |
|------|--------|-----------|-----------|------|
| A. double + toInt() | ✗ 부동소수점 오차로 센트 틀림 | ✗ 합계 순서마다 다름 | ✗ 절삭만 가능 | 실무 사용 불가 |
| B. toStringAsFixed/round | △ 방식마다 결과 다름 | ✗ 독립 반올림 시 합 어긋남 | ✗ 혼용 시 불명확 | 어느 방식을 쓸지 모호 |
| C. 정수 센트 값 타입 | ✓ 정수 연산으로 정확 | ✓ 덧셈/뺄셈 보존 | - | 반올림 규칙은 별도 필요 |
| D. 규칙 명시 비율 | ✓ floor 나눗셈 기준 일관 | △ 규칙 선택에 의존 | ✓ 4가지 규칙 명시 | 오버플로 가능 (큰 값) |
| E. 나머지 분배 | ✓ 항상 합계 일치 | ✓ 최대잔여 방식 | ✓ 분배 알고리즘 명시 | 가중치 0 항목은 센트 받지 않음 |

## 설계 상세

### 설계 C: 정수 센트 Money 값 타입

불변 `Money` 클래스가 센트를 정수로 들고, 문자열 파싱과 연산을 제공한다.

- `Money.parse("19.99")` → 1999 cents
- `Money.parse("-0.05")` → -5 cents
- `Money.parse("-0.00")` → 0 cents (0이 된다)
- `+`, `-`, `-()` 연산자
- `toString()` → "19.99", `toStringWithCommas()` → "1,234,567.89"
- `operator ==`, `hashCode`

파싱 형식: `^[+-]?\d+(\.\d{1,2})?$` (선행/후행 공백은 trim하여 허용, 소수 1~2자리)

예외:

- 빈 문자열, `1.-5`, `1.+5`, `5.`, `.5`, `1.5.0`, `1 .5`, `--1`, `+-1` → `FormatException`

### 설계 D: 규칙 명시 비율 계산

`percentOf(Money base, int numerator, int denominator, RoundingRule rule)`

4가지 규칙 (floor 나눗셈 기준):

1. `halfAwayFromZero`: 정확히 반이면 부호와 무관하게 0에서 먼 쪽 (상업 반올림)
2. `halfEven`: 정확히 반이면 짝수 몫 (은행원 반올림)
3. `floor`: -∞ 방향 (내림)
4. `ceil`: +∞ 방향 (올림)

예시 (5 cents의 1/2 = 정확히 2.5 cents):

- halfAwayFromZero: 3 cents (절댓값이 큰 쪽)
- halfEven: 2 cents (2가 짝수)
- floor: 2 cents
- ceil: 3 cents

음수 비정확 나눗셈 (-7 cents의 1/3 = -2.33...):

- floor: -3 cents (내림)
- halfAwayFromZero: -2 cents (반올림)
- ceil: -2 cents (올림)

음수 분모도 지원 (내부에서 양수로 정규화). 분모 0은 `ArgumentError`.

### 설계 E: 나머지 분배

#### `splitEvenly(Money total, int parts)`

total을 parts로 나누되 나머지를 앞쪽부터 1센트씩 분배. 항상 합계 = total.

- `10.00`을 3등분: [3.34, 3.33, 3.33] (합 10.00)
- `0.10`을 3등분: [4, 3, 3] cents (합 10)
- `-0.10`을 3등분: [-4, -3, -3] cents (합 -10, 앞쪽부터 -1센트)
- 독립 반올림 3.33 × 3 = 9.99와 대비

#### `allocate(Money total, List<int> weights)`

가중치 비율로 분배하고 최대잔여 방식(가장 큰 나머지부터 1센트씩)으로 나머지 할당. 항상 합계 = total. 정수 연산만 사용 (floor 나눗셈 기준). 동률이면 앞 인덱스 우선 (명시적 비교).

- `1.00`을 [1, 2, 3] 가중치로: [17, 33, 50] cents (합 100)
- `1.00`을 [1, 1, 1] 가중치로: [34, 33, 33] cents (동률이면 앞쪽 우선)
- `0.07`을  40개(모두 1) 가중치로: 앞 7개는 1 cent, 나머지 33개는 0 cents (큰 동률 케이스)

예외:

- parts ≤ 0, 빈 weights, 음수 weights, 가중치 합 0 → `ArgumentError`

## 헷갈리는 점

### toStringAsFixed와 round가 다른 값을 낸다

- `2.675 * 100 == 267.5`는 true이고, `(2.675 * 100).round()`는 268을 낸다 (halfAwayFromZero).
- `(2.675).toStringAsFixed(2)`는 "2.67"을 낸다. 이는 2.675의 실제 이진 값(2.67499999...)을 기준으로 한다.
- `1.005 * 100 = 100.49999999999999`이므로 `round()`는 100을 낸다.
- 같은 입력이라도 어느 함수를 쓰느냐에 따라 센트가 달라지므로, 혼용하면 불일치가 생긴다.

### "-0.00" 문자열

- `(-0.001).toStringAsFixed(2)`는 "-0.00" 문자열을 낸다.
- 단순 파싱으로 dollars = 0, cents = 0으로 읽으면 음수를 놓치므로, 원본 문자열의 부호를 별도로 확인해야 한다.
- `Money.parse`는 "-0.00"을 0으로 만든다 (정수 센트에는 음수 0이 없음).

### 독립 반올림 vs 나머지 분배

- 10.00을 3등분하면 각 항목을 3.33으로 반올림하면 3.33 × 3 = 9.99가 되어 합이 0.01 모자란다.
- `splitEvenly`는 나머지 1센트를 첫 항목에 배정해 [3.34, 3.33, 3.33]으로 만들어 합계를 10.00으로 유지한다.

### floor 나눗셈의 음수 처리

- Dart에서 `~/`는 0 방향 절삭이므로 `-7 ~/ 3 = -2`이다.
- floor 나눗셈은 -∞ 방향이므로 `-7`을 `3`으로 나눈 floor 몫은 `-3`이다 (floor(-2.33...) = -3).
- 나머지는 `num - floorQuotient * den`로 계산하므로 `-7 - (-3)*3 = 1` (0 이상).

### 반올림 규칙 선택

- 상업 환경에서는 보통 `halfAwayFromZero`를 쓴다.
- 금융에서는 편향을 줄이기 위해 `halfEven`을 쓰기도 한다.
- 규칙을 명시하지 않으면 혼란이 생긴다.

## 데모 출력

```
=== 나쁜 설계 A: double + toInt() 절삭 ===

19.99 * 100 toInt: 1998
1.15 * 100 toInt: 114
0.07 * 100 toInt: 7

합계 불일치:
  항목: 10.1, 20.2, 30.3
  합 뒤 변환: 6059.0
  변환 뒤 합: 6060.0

=== 나쁜 설계 B: double + toStringAsFixed/round 혼용 ===

2.675 toStringAsFixed(2) → cents: 267
2.675 round → cents: 268
1.005 toStringAsFixed(2) → cents: 100
1.005 round → cents: 100

특수 문자열:
  -0.001 toStringAsFixed(2) = "-0.00"
  -0.001 toStringAsFixed → cents: 0

NaN/Infinity:
  double.nan.round() 예외: Unsupported operation: Infinity or NaN toInt

=== 설계 C: 정수 센트 Money 값 타입 ===

파싱 결과:
  "19.99" → 1999 cents → 19.99
  "-0.05" → -5 cents → -0.05
  "100" → 10000 cents → 100.00
  "0.1" → 10 cents → 0.10

"-0.00" 정규화:
  Money.parse("-0.00").cents = 0
  Money.parse("-0.00").toString() = "0.00"

덧셈/뺄셈:
  19.99 + 0.1 = 20.09
  19.99 - 0.1 = 19.89

천 단위 쉼표:
  123456789 cents → 1,234,567.89

등가성:
  Money.parse("10.00") == Money(1000): true

=== 설계 D: 규칙 명시 비율 계산 ===

10000 cents (100.00)의 비율:
  1/3 halfAwayFromZero: 3333
  1/3 halfEven: 3333
  1/3 floor: 3333
  1/3 ceil: 3334

-500 cents (-5.00)의 1/2 (정확):
  halfAwayFromZero: -250
  halfEven: -250
  floor: -250
  ceil: -250

-7 cents의 1/3 (비정확, -2.33...):
  floor: -3
  halfAwayFromZero: -2
  ceil: -2

5 cents (0.05)의 1/2 (정확히 2.5 cents):
  halfAwayFromZero: 3
  halfEven: 2
  floor: 2
  ceil: 3

=== 설계 E: 나머지 분배 (합계 보존) ===

10.00을 3등분:
  결과: 3.34, 3.33, 3.33
  합계: 10.00
  독립 반올림: 3.33 × 3 = 9.99 (불일치 예시)

0.10을 3등분:
  결과: 4, 3, 3 cents
  합계: 10 cents

-0.10을 3등분 (음수):
  결과: -4, -3, -3 cents
  합계: -10 cents

1.00을 가중치 [1, 2, 3]로 분배:
  결과: 17, 33, 50 cents
  합계: 100 cents

1.00을 가중치 [1, 1, 1]로 분배 (동률):
  결과: 34, 33, 33 cents
  합계: 100 cents

0.07을 가중치 40개(모두 1)로 분배 (큰 동률):
  앞 7개: 1 cent, 나머지 33개: 0 cents
  실제: 1 cent 항목 7개, 합계 7 cents

경계: 0.01을 1등분:
  결과: 1 cents
  합계: 1 cents
```

## 확인한 Dart 버전

- Dart SDK version: 3.13.7 (stable): 테스트 52개 모두 통과

## 한계

- 통화 소수 자릿수가 0(원), 3(디나르) 등인 통화는 다루지 않는다. 2자리 센트만 가정한다.
- intl 패키지를 사용한 통화 포맷, Decimal 패키지를 사용한 임의 정밀도 계산, 환율 변환, 통화 코드 처리는 범위 밖이다.
- 성능 측정은 하지 않았다.
- 웹 환경의 동작은 확인하지 않았다.
- 64비트 VM int 범위를 넘으면 `percentOf`/`allocate`의 곱셈에서 오버플로 가능 (테스트로 확인하지 않음).
