/// Design A: public representation constructors with no validation.
///
/// Extension types erase to their representation at runtime, so `as` / `is`
/// and collection casts operate on `int` / `String`, not on these names.
extension type NaiveUserId(int value) {}

extension type NaiveOrderId(int value) {}

/// Primary constructor performs no email validation.
extension type NaiveEmail(String value) {}

void acceptNaiveUserId(NaiveUserId id) {}
