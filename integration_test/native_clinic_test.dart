import 'package:integration_test/integration_test.dart';
import '../test/native_clinic_test.dart' as clinics;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  clinics.main();
}
