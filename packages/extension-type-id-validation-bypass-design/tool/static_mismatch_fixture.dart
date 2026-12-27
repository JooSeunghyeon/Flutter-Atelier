// Intentionally invalid: used only with `dart analyze tool/static_mismatch_fixture.dart`
// to document that the static checker rejects OrderId where UserId is expected.
// Excluded from package-wide analysis via analysis_options.yaml.
import 'package:extension_type_id_validation_bypass_design/naive_extension_type_ids.dart';

void main() {
  acceptNaiveUserId(NaiveOrderId(1));
}
