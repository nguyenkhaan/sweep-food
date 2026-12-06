final _trailingAlias = RegExp(r'\s+\([^()]+\)$');

/// Display only. Never compare ingredient identities using this label.
String formatIngredientName(String name) {
  final short = name.replaceFirst(_trailingAlias, '').trim();
  return short.toLowerCase() == 'măng chua, măng tre' ? 'Măng chua' : short;
}
