String? findStringByKeys(dynamic input, Set<String> keys) {
  if (input is Map) {
    for (final entry in input.entries) {
      final key = entry.key.toString().toLowerCase();
      final value = entry.value;
      if (keys.contains(key) && value is String && value.isNotEmpty) {
        return value;
      }
    }

    for (final value in input.values) {
      final nested = findStringByKeys(value, keys);
      if (nested != null) {
        return nested;
      }
    }
  }

  if (input is List) {
    for (final item in input) {
      final nested = findStringByKeys(item, keys);
      if (nested != null) {
        return nested;
      }
    }
  }

  return null;
}

List<dynamic> findFirstList(dynamic input) {
  if (input is List) {
    return input;
  }

  if (input is Map) {
    const preferredKeys = {
      'data',
      'items',
      'results',
      'rows',
      'events',
      'records',
    };

    for (final entry in input.entries) {
      final key = entry.key.toString().toLowerCase();
      final value = entry.value;
      if (preferredKeys.contains(key) && value is List) {
        return value;
      }
    }

    for (final value in input.values) {
      final nested = findFirstList(value);
      if (nested.isNotEmpty) {
        return nested;
      }
    }
  }

  return const [];
}

Map<String, dynamic> findFirstMap(dynamic input) {
  if (input is Map<String, dynamic>) {
    return input;
  }

  if (input is Map) {
    return Map<String, dynamic>.from(input);
  }

  if (input is List) {
    for (final item in input) {
      final nested = findFirstMap(item);
      if (nested.isNotEmpty) {
        return nested;
      }
    }
  }

  return <String, dynamic>{};
}

String? findMessage(dynamic input) {
  if (input is Map) {
    final value = input['message'];
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
    for (final nested in input.values) {
      final message = findMessage(nested);
      if (message != null && message.isNotEmpty) {
        return message;
      }
    }
  }
  if (input is List) {
    for (final item in input) {
      final message = findMessage(item);
      if (message != null && message.isNotEmpty) {
        return message;
      }
    }
  }
  return null;
}

Set<String> findStringSetByKeys(dynamic input, Set<String> keys) {
  final result = <String>{};

  void visit(dynamic value) {
    if (value is Map) {
      for (final entry in value.entries) {
        final key = entry.key.toString().toLowerCase();
        final currentValue = entry.value;
        if (keys.contains(key) && currentValue is List) {
          result.addAll(
            currentValue
                .whereType<String>()
                .map((item) => item.trim().toUpperCase())
                .where((item) => item.isNotEmpty),
          );
        }
        visit(currentValue);
      }
      return;
    }

    if (value is List) {
      for (final item in value) {
        visit(item);
      }
    }
  }

  visit(input);
  return result;
}