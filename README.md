# Flutter Atelier

화면이랑 상태를 만져 본 코드를 남겨 둔다. 설명은 폴더 안 README에 있다.

## 목록

- [dart-required-named-default](packages/dart-required-named-default/README.md): Dart 명명된 매개변수에 required와 기본값을 함께 썼을 때 누락 호출의 컴파일 결과와 기본값 적용 방식을 코드로 확인한다.
- [dart-factory-instance-cache](packages/dart-factory-instance-cache/README.md): factory 생성자와 private _internal 생성자로 키별 인스턴스 캐시를 만들고, 같은 키 호출이 identical로 같은 객체를 돌려주는지 확인한다.
- [mixin-on-constraint-class-hierarchy](packages/mixin-on-constraint-class-hierarchy/README.md): Dart mixin의 on 제약으로 State 서브클래스에만 mixin을 적용하고, 조건을 어기는 클래스에서 컴파일 오류가 나는지 확인한다.
- [riverpod-family-same-args-identical](packages/riverpod-family-same-args-identical/README.md): Riverpod 3 family provider에 같은 인자를 두 번 넘겼을 때 두 watch가 같은 인스턴스를 공유하는지 identical로 확인한다.
- [stream-error-cancel-on-error-ondone](packages/stream-error-cancel-on-error-ondone/README.md): StreamSubscription에서 cancelOnError 옵션에 따른 에러 이벤트 처리와 구독 취소 순서, handleError 필터링, close 후 add/addError의 StateError를 실행으로 검증한다.
- [late-final-initializer-retry-reentrancy](packages/late-final-initializer-retry-reentrancy/README.md): Dart late final 필드와 최상위 final 지연 초기화의 실패·재진입·순환 동작을 검증하고, 실패 시 재시도 정책을 명시적으로 가진 캐시 설계와 비교한다.
- [listener-notify-concurrent-modification](packages/listener-notify-concurrent-modification/README.md): 리스너 알림 중 ConcurrentModificationError와 Flutter ChangeNotifier의 지연 제거 방식을 4가지 구현으로 비교한다.
- [async-search-stale-response-race](packages/async-search-stale-response-race/README.md): 검색 입력 중 늦게 도착한 비동기 응답이 최신 결과를 덮어쓰는 문제를 재현하고, 시퀀스 토큰·구독 취소·디바운스 설계로 해결하는 방법을 실행과 테스트로 비교한다.
- [iterable-lazy-reevaluation-snapshot-memoize](packages/iterable-lazy-reevaluation-snapshot-memoize/README.md): Dart Iterable의 지연 평가와 순회마다 재실행되는 동작을 확인하고, 지연 Iterable 그대로·toList 스냅샷·메모이즈 구현의 콜백 호출 횟수·예외 시점·원본 변경 반영을 비교한다.
- [async-generator-cancel-cleanup](packages/async-generator-cancel-cleanup/README.md): async* 스트림 취소 시 finally 정리가 언제 실행되는지, cancel Future가 정리 완료를 기다리는지를 테스트로 고정하고, try/finally·onCancel async·onCancel fire-forget·루프 뒤 정리의 4가지 설계를 비교한다.
- [hash-key-mutation-lookup-miss-design](packages/hash-key-mutation-lookup-miss-design/README.md): hashCode를 올바르게 구현한 가변 클래스를 Set/Map 키로 쓴 뒤 hashCode 필드를 변경하면 조회가 실패하는 현상을 재현하고, 불변 키·제거 후 변경 재삽입·안정 ID 키·identity 기반의 4가지 설계로 해결하는 방법을 비교한다.
- [money-rounding-cents-split-design](packages/money-rounding-cents-split-design/README.md): 금액을 double로 들고 toInt/toStringAsFixed/round로 센트를 만들 때 값이 틀어지는 현상을 재현하고, 정수 센트 값 타입·floor 나눗셈 기반 비율 계산·정수 연산 나머지 분배의 5가지 설계로 정확성과 합계 보존을 비교한다. 테스트 52개.
- [isolate-message-copy-transfer-design](packages/isolate-message-copy-transfer-design/README.md): Isolate.run과 Isolate.spawn으로 다른 isolate에 일을 맡길 때 캡처한 가변 데이터·최상위 변수·객체 그래프가 호출자와 어떻게 분리되고, 어떤 객체가 전송에 실패하며, TransferableTypedData 소유권 이전과 오류 전달이 어떻게 동작하는지 확인한다. 테스트 35개.
- [collection-field-equality-deep-hash-design](packages/collection-field-equality-deep-hash-design/README.md): 값 클래스의 List/Set/Map 필드를 ==와 hashCode에서 identity로 비교하면 내용이 같아도 Set/Map이 실패하고 const 테스트가 우연히 통과하는 현상을 재현하며, 문자열 키·깊은 동등성·방어 복사 설계를 비교한다. 테스트 51개.
- [single-flight-request-coalescing-design](packages/single-flight-request-coalescing-design/README.md): 같은 키 동시 비동기 로드의 cache stampede와 poisoned in-flight 에러 잔류를 재현하고, Future.sync Single-Flight·호출자별 타임아웃 격리·TTL SWR 캐시 설계를 비교한다. 테스트 44개.
- [state-machine-transition-guard-design](packages/state-machine-transition-guard-design/README.md): 주문/결제/업로드 워크플로에서 naive enum+switch 상태 머신의 무효 전이 무시·훅 예외 부분 커밋·재진입 순서 역전을 재현하고, 가드 테이블·원자 beforeCommit+FIFO 큐·sealed TransitionOutcome 설계를 비교한다. 테스트 45개.
- [extension-type-id-validation-bypass-design](packages/extension-type-id-validation-bypass-design/README.md): extension type ID/Email의 런타임 소거로 as·is·컬렉션·jsonDecode가 검증과 타입 구분을 우회하는 현상을 재현하고, 검증 factory extension type과 final class 래퍼 설계를 비교한다. 테스트 28개.
- [business-day-calendar-counting-design](packages/business-day-calendar-counting-design/README.md): 주말·호출자 공급 공휴일을 제외한 영업일 일수와 N영업일 뒤 날짜를 구하는 문제를 재현하고, NaiveCount·DailyScan·WeeklyFormula·IndexedCalendar 설계를 실행과 테스트로 비교한다. 테스트 30개.
