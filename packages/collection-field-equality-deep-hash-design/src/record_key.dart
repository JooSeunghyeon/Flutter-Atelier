/// Record key helpers that expose List identity vs primitive value equality.
typedef PrimitiveRecordKey = (int, String);
typedef ListRecordKey = (String, List<String>);

/// Builds a primitive-only record used as a successful Set/Map key.
PrimitiveRecordKey createPrimitiveRecordKey(int id, String label) {
  return (id, label);
}

/// Builds a record that embeds a List field and therefore fails deep equality.
ListRecordKey createListRecordKey(String name, List<String> tags) {
  return (name, tags);
}

/// Returns whether two list-bearing records compare equal by record rules.
bool areListRecordKeysEqual(ListRecordKey left, ListRecordKey right) {
  return left == right;
}

/// Returns whether two primitive records compare equal by record rules.
bool arePrimitiveRecordKeysEqual(
  PrimitiveRecordKey left,
  PrimitiveRecordKey right,
) {
  return left == right;
}
