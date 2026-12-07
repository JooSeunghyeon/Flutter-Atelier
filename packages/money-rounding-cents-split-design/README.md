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
- `rounding_rule.dart`: 반올림 규칙 enum (설계 D)
- `percentage_calculator.dart`: 규칙 명시 비율 계산 (설계 D)
- `split_allocator.dart`: 나머지 분배로 합계 보존 (설계 E)
- `money_rounding_demo.dart`: 각 현상과 설계를 보여주는 데모

### test/

- `money_rounding_test.dart`: 재현과 5가지 설계의 성공/실패/경계 테스트 44개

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
- `1.005`: toStringAsFixed → 100 cents, round → 100 cents (둘 다 같지만 반올림 방식이 다름)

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
| D. 규칙 명시 비율 | ✓ 규칙대로 동작 | △ 규칙 선택에 의존 | ✓ 4가지 규칙 명시 | 오버플로 가능 (큰 값) |
| E. 나머지 분배 | ✓ 항상 합계 일치 | ✓ 최대잔여 방식 | ✓ 분배 알고리즘 명시 | parts 커지면 불균등 커짐 |

## 설계 상세

### 설계 C: 정수 센트 Money 값 타입

불변 `Money` 클래스가 센트를 정수로 들고, 문자열 파싱과 연산을 제공한다.

- `Money.parse("19.99")` → 1999 cents
- `Money.parse("-0.05")` → -5 cents
- `Money.parse("-0.00")` → 0 cents (정규화)
- `+`, `-`, `-()` 연산자
- `toString()` → "19.99", `toStringWithCommas()` → "1,234,567.89"
- `operator ==`, `hashCode`

예외:

- 빈 문자열, 부호만, "NaN", "Infinity" → `FormatException`
- 소수 셋째 자리 이상 → `FormatException`

### 설계 D: 규칙 명시 비율 계산

`percentOf(Money base, int numerator, int denominator, RoundingRule rule)`

4가지 규칙:

1. `halfAwayFromZero`: 정확히 반이면 0에서 먼 쪽 (상업 반올림)
2. `halfEven`: 정확히 반이면 짝수 쪽 (은행원 반올림)
3. `floor`: 항상 내림
4. `ceil`: 항상 올림

예시 (5 cents의 1/2 = 정확히 2.5 cents):

- halfAwayFromZero: 3 cents
- halfEven: 2 cents (2가 짝수)
- floor: 2 cents
- ceil: 3 cents

음수도 지원. 분모 0은 `ArgumentError`.

### 설계 E: 나머지 분배

#### `splitEvenly(Money total, int parts)`

total을 parts로 나누되 나머지를 앞쪽부터 1센트씩 분배. 항상 합계 = total.

- `10.00`을 3등분: [3.34, 3.33, 3.33] (합 10.00)
- `0.10`을 3등분: [4, 3, 3] cents (합 10)
- 독립 반올림 3.33 × 3 = 9.99와 대비

#### `allocate(Money total, List<int> weights)`

가중치 비율로 분배하고 최대잔여 방식(가장 큰 나머지부터 1센트씩)으로 나머지 할당. 항상 합계 = total.

- `1.00`을 [1, 2, 3] 가중치로: [17, 33, 50] cents (합 100)

예외:

- parts ≤ 0, 빈 weights, 음수 weights, 가중치 합 0 → `ArgumentError`

## 헷갈리는 점

### toStringAsFixed와 round가 다른 값을 낸다

- `2.675`를 100배하면 267.5가 아니라 약간 덜한 값이 되어, `toStringAsFixed(2)`는 "2.67"을 내지만 `(2.675 * 100).round()`는 268을 낸다.
- 같은 입력이라도 어느 함수를 쓰느냐에 따라 센트가 달라지므로, 혼용하면 불일치가 생긴다.

### "-0.00" 문자열

- `(-0.001).toStringAsFixed(2)`는 "-0.00" 문자열을 낸다.
- 단순 파싱으로 dollars = 0, cents = 0으로 읽으면 음수를 놓치므로, 원본 문자열의 부호를 별도로 확인해야 한다.
- `Money.parse`는 "-0.00"을 0으로 정규화한다.

### 독립 반올림 vs 나머지 분배

- 10.00을 3등분하면 각 항목을 3.33으로 반올림하면 3.33 × 3 = 9.99가 되어 합이 0.01 모자란다.
- `splitEvenly`는 나머지 1센트를 첫 항목에 배정해 [3.34, 3.33, 3.33]으로 만들어 합계를 10.00으로 유지한다.

### 정수 나눗셈의 음수 처리

- Dart에서 `-10 ~/ 3` = -3, `-10 % 3` = 2이다.
- 나머지를 계산할 때 `total - (baseAmount * parts)`를 써야 음수에서도 올바른 나머지를 얻는다.

### 반올림 규칙 선택

- 상업 환경에서는 보통 `halfAwayFromZero`를 쓴다.
- 금융에서는 편향을 줄이기 위해 `halfEven`을 쓰기도 한다.
- 규칙을 명시하지 않으면 혼란이 생긴다.

### 오버플로와 큰 값

- 정수 센트로 100억 원(1조 센트)도 Dart VM int 64비트 범위 내지만, 비율 계산 중 `base.cents * numerator`에서 오버플로 가능성이 있다.
- 웹에서는 int가 53비트 정밀도로 제한되므로 더 주의해야 한다. (본 패키지는 웹 환경을 별도 테스트하지 않았다.)

## 확인한 Dart 버전

- Dart SDK version: 3.13.7 (stable): 테스트 44개 모두 통과

## 한계

- 통화 소수 자릿수가 0(원), 3(디나르) 등인 통화는 다루지 않는다. 2자리 센트만 가정한다.
- intl 패키지를 사용한 통화 포맷, Decimal 패키지를 사용한 임의 정밀도 계산, 환율 변환, 통화 코드 처리는 범위 밖이다.
- 성능 측정은 하지 않았다.
- 웹 환경의 int 정밀도 차이를 테스트로 확인하지 않았다.
- BigInt를 사용하지 않으므로 매우 큰 금액에서 오버플로 가능성이 있다.
