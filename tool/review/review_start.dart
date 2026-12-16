// Pouze pro samostatné zkušební balíčky. CI spouští test po úpravě
// jednorázové kopie, stejným způsobem i ve zdrojích původní verze 346.
import 'package:shared_preferences/shared_preferences.dart';

import '../tool/review/seed_check.dart';

void main() {
  checkSeed(() async {
    SharedPreferences.setMockInitialValues({});
    return SharedPreferences.getInstance();
  });
}
