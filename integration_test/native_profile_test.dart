import 'package:integration_test/integration_test.dart';
import '../test/native_profile_test.dart' as profiles;

// The same synthetic wire/UI journeys run on Android and iOS runtimes.
// No credentials, real accounts, emails or production writes are involved.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  profiles.main();
}
