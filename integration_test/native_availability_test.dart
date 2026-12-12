import 'package:integration_test/integration_test.dart';
import '../test/native_availability_test.dart' as journeys;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  journeys.main();
}
