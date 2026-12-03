class TagData {
  String name;

  TagData(this.name);

  @override
  String toString() => 'TagData($name)';
}

class StableIdTagStore {
  final Map<int, TagData> _store = {};
  int _nextId = 1;

  int add(String name) {
    if (findByName(name) != null) {
      throw StateError('Name "$name" already exists');
    }
    final id = _nextId++;
    _store[id] = TagData(name);
    return id;
  }

  TagData? get(int id) {
    return _store[id];
  }

  bool rename(int id, String newName) {
    final data = _store[id];
    if (data == null) {
      return false;
    }
    final existingId = findByName(newName);
    if (existingId != null && existingId != id) {
      throw StateError('Name "$newName" already exists');
    }
    data.name = newName;
    return true;
  }

  bool remove(int id) {
    return _store.remove(id) != null;
  }

  int? findByName(String name) {
    for (final entry in _store.entries) {
      if (entry.value.name == name) {
        return entry.key;
      }
    }
    return null;
  }

  List<int> get ids => _store.keys.toList();

  int get length => _store.length;

  bool containsId(int id) => _store.containsKey(id);
}
