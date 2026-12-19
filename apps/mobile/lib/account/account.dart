/// Public entry of the account module: deleting the account with all its data (FR-016, BR-016). The
/// module keeps its own ports; `app/` plugs in the adapters. `app/` reaches the module only through this
/// file (ARCHITECTURE: module boundaries).
library;

export 'application/delete_account.dart';
export 'application/finish_account_deletion.dart';
export 'application/ports.dart';
export 'domain/account_result.dart';
export 'infrastructure/api_account.dart';
export 'presentation/account_providers.dart';
export 'presentation/delete_account_dialog.dart';
