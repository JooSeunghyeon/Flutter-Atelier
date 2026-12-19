# Single-Flight 요청 병합·SWR 캐시 설계 비교

같은 키에 대한 동시 비동기 로드가 캐시 확인과 `await` 사이에 끼어들면 N번 백엔드를 치는 cache stampede가 난다. in-flight `Future`를 맵에 넣고 성공 `.then`에서만 지우면 실패가 맵에 남아 이후 호출이 영원히 같은 에러를 받는다. 이 패키지는 그 지점을 재현하고, `Future.sync` + `whenComplete`식 정리의 Single-Flight, 호출자별 타임아웃 격리, TTL + Stale-While-Revalidate 설계를 비교한다.

## 실행 방법

```bash
# 테스트 실행
dart run test/single_flight_test.dart

# 데모 실행
dart run src/single_flight_demo.dart

# 성능 비교 (비결정적 출력)
dart run src/single_flight_benchmark.dart
```

## 파일 구성

### src/

- `naive_async_cache.dart`: 재현 A. `containsKey` 후 `await loader` 하는 naive 캐시 스탬피드
- `poisoned_inflight_cache.dart`: 재현 B. 성공 `.then`에서만 제거하는 poisoned in-flight 맵과 동기 throw 우회
- `single_flight_group.dart`: 설계 C. `Future.sync` + 완료 시 정리, 성공만 캐시하는 옵션, 메트릭
- `isolated_timeout_single_flight.dart`: 설계 D. 호출자별 타임아웃 격리와 늦은 공유 실패의 Zone 누수 차단
- `swr_single_flight_cache.dart`: 설계 E. 주입 시계 TTL + SWR + Single-Flight 백그라운드 갱신
- `single_flight_demo.dart`: 각 현상·설계를 한국어 한 줄로 출력하는 데모
- `single_flight_benchmark.dart`: A/C/E 동시 버스트 백엔드 호출 수·시간 측정

### test/

- `single_flight_test.dart`: 재현과 설계의 성공/실패/경계 테스트 44개

## 재현 결과

### Naive cache stampede

- 같은 키에 대한 동시 cold-miss N회는 첫 `await` 전에 모두 미스라서 백엔드 호출이 N이 된다.
- 한 번 채워진 뒤에는 hit로 loader를 건너뛴다.

### Poisoned in-flight map

- 비동기 실패 후 실패한 `Future`가 맵에 남고, 이후 호출은 loader를 다시 부르지 않은 채 같은 에러를 받는다.
- `loader(key)`를 `Future.sync` 없이 직접 호출하면 동기 예외가 Future 파이프라인을 우회하고 in-flight에도 등록되지 않는다.

### Single-Flight

- 같은 키 동시 호출은 leader 1 + coalesced N-1로 합쳐지고 백엔드도 1회다.
- 다른 키는 동시에 진행된다.
- 실패 후 in-flight가 비워져 바로 재시도할 수 있다.
- 성공 전용 캐시 모드에서는 실패를 저장하지 않는다.

### Per-caller timeout

- 짧은 타임아웃 호출자는 `TimeoutException`을 받고, 긴(또는 없는) 타임아웃 호출자는 공유 로드 결과를 받는다.
- 모든 호출자가 타임아웃으로 떠난 뒤 공유 Future가 실패해도 `runZonedGuarded` 기준 미처리 에러는 0이다.
- `onAllAbandoned`는 전원 타임아웃일 때만 호출된다.

### SWR

- Fresh(`age < freshMs`): 캐시 즉시 반환, 백엔드 0.
- Stale(`freshMs <= age < freshMs + staleMs`): stale 즉시 반환 + 백그라운드 갱신 최대 1회.
- Expired(`age >= freshMs + staleMs`) / cold miss: Single-Flight 로드를 await.
- 백그라운드 갱신 실패 시 stale 값은 유지되고 `onBackgroundError`만 호출된다.

## 설계 비교

| 설계 | 동시 미스 | 실패 후 재시도 | 호출자 타임아웃 | 신선도 | Zone 누수 |
|------|-----------|----------------|-----------------|--------|-----------|
| A. NaiveAsyncCache | N회 스탬피드 | 가능(값 캐시) | 없음 | 무기한 | 해당 없음 |
| B. PoisonedInflight | 병합되나 독성 | 불가(에러 잔류) | 없음 | 없음 | then 미처리 주의 |
| C. SingleFlightGroup | 1회 병합 | 가능 | 없음 | 선택적 성공 캐시 | sync+정리로 차단 |
| D. IsolatedTimeout | 1회 병합 | 가능 | 호출자별 격리 | 없음 | 늦은 실패 흡수 |
| E. SwrSingleFlightCache | 1회 병합 | 가능 | 없음 | fresh/stale/expired | 백그라운드 실패 흡수 |

## 데모 출력 예시

```
=== 재현 A: Naive async cache stampede ===

동시 cold-miss 5회 → 백엔드 호출: 5회 (스탬피드)

=== 재현 B: Poisoned in-flight map ===

비동기 실패 후 inFlight 잔류: true, 재호출 동일 에러: true
동기 throw는 Future 파이프라인 우회: true, inFlight 미등록: true

=== 설계 C: Single-Flight group ===

동시 8회 → 리더/병합/백엔드: 1/7/1
서로 다른 키 2개는 동시 진행: 백엔드 2회

=== 설계 D: Per-caller timeout isolation ===

짧은 타임아웃은 TimeoutException, 긴 호출은 결과 수신: true / shared

=== 설계 E: SWR + Single-Flight ===

cold=v1, fresh-hit=v1(호출유지=1), stale-즉시=v1 → 백그라운드 후 peek=v3 (총호출=2)
```

## 벤치마크 (대략)

측정 환경: Linux x86_64, Dart SDK 3.14.4 (stable) VM. 동시 요청 500개 / 키 5개, 인위 지연 5ms, 워밍업 후 중앙값.

- A NaiveAsyncCache: 대략 8ms, 백엔드 호출 500회 (키당 스탬피드)
- C SingleFlightGroup: 대략 6ms, 백엔드 호출 5회 (키당 1회)
- E SwrSingleFlightCache (cold burst): 대략 6ms, 백엔드 호출 5회 (Single-Flight와 동일)

수치는 실행마다 달라질 수 있으므로 대략 값만 적는다. 웹(dart2js) 결과는 다루지 않는다.

## 헷갈리는 점

### containsKey와 await 사이

`async` 함수는 첫 `await`까지 동기로 진행된다. 그 전에 여러 호출이 캐시를 보면 모두 미스로 들어간다.

### `.then`만으로 지우기

성공 콜백만 있는 `.then`은 실패 시 제거하지 않는다. 정리와 에러 흡수는 성공/실패 모두 다루는 리스너(또는 `whenComplete` + 에러 처리)가 필요하다.

### Future.timeout의 늦은 에러

공유 Future에 직접 `.timeout`을 걸면 타임아웃 이후 도착한 원본 에러가 Zone으로 샐 수 있다. 호출자별 `Completer` + `Timer` 레이스가 격리를 안전하게 만든다.

### SWR 경계

`age == freshMs`는 stale, `age == freshMs + staleMs`는 expired다. `staleMs == 0`이면 fresh 경계에서 바로 expired로 본다.

## 확인한 Dart 버전

- Dart SDK version: 3.14.4 (stable): 테스트 44개 모두 통과, 데모·벤치마크 실행
