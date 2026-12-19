import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/account/account.dart';

class _Api implements AccountApi {
  _Api(this.outcome);

  final ServerDeleteOutcome outcome;
  var calls = 0;

  @override
  Future<ServerDeleteOutcome> deleteAccount() async {
    calls++;
    return outcome;
  }
}

void main() {
  test('asks the server once and passes its answer on', () async {
    for (final outcome in ServerDeleteOutcome.values) {
      final api = _Api(outcome);

      final result = await FinishAccountDeletion(api)();

      expect(result, outcome);
      expect(api.calls, 1);
    }
  });
}
