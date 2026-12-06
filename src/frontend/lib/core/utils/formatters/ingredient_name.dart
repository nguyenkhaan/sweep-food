final _trailingAlias = RegExp(r'\s+\([^()]+\)$');

/// Display only. Never compare ingredient identities using this label.
String formatIngredientName(String name) {
  final short = name.replaceFirst(_trailingAlias, '').trim();
  return short.toLowerCase() == 'măng chua, măng tre' ? 'Măng chua' : short;
}

/// Presentation group shared by the recipe checklist and its Home summary.
bool isAromaticHerb(String name) => const {
  'rau ngổ', 'ngò om', 'rau mùi tàu', 'mùi tàu', 'ngò gai',
}.contains(formatIngredientName(name).toLowerCase());
