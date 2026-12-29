import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../account/account.dart';
import '../auth/auth.dart';
import '../diary/diary.dart';
import '../kernel/local_date.dart';
import '../l10n/app_localizations.dart';
import '../products/products.dart';
import '../reminders/reminders.dart';
import '../settings/settings.dart';
import '../summary/summary.dart';
import '../sync/sync.dart';
import 'local_user_data.dart';
import 'manual_sign_out.dart';
import 'product_adapters.dart';
import 'providers.dart';
import 'route_guard.dart';
import 'shell_scaffold.dart';
import 'start_screen.dart';

/// The router. The guard is the pure [redirectFor]; it is re-run whenever the auth status or the
/// goals status changes (PRD UF-001, BP-006).
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref
    ..onDispose(refresh.dispose)
    ..listen(authStatusProvider, (_, _) => refresh.value++)
    ..listen(goalsStatusProvider, (_, _) => refresh.value++);

  return GoRouter(
    initialLocation: Routes.start,
    refreshListenable: refresh,
    redirect: (context, state) => redirectFor(
      auth: ref.read(authStatusProvider).value ?? AuthStatus.loading,
      goals: ref.read(goalsStatusProvider),
      location: state.uri.path,
    ),
    routes: [
      GoRoute(path: Routes.start, builder: (_, _) => const StartScreen()),
      GoRoute(
        path: Routes.login,
        builder: (context, _) => LoginScreen(
          onForgotPassword: () => context.go(Routes.forgotPassword),
          onSignUp: () => context.go(Routes.signUp),
        ),
      ),
      GoRoute(
        path: Routes.signUp,
        builder: (context, _) =>
            SignUpScreen(onBack: () => context.go(Routes.login)),
      ),
      GoRoute(
        path: Routes.checkEmail,
        builder: (_, _) => const CheckEmailScreen(),
      ),
      GoRoute(
        path: Routes.forgotPassword,
        builder: (context, _) =>
            ForgotPasswordScreen(onBack: () => context.go(Routes.login)),
      ),
      GoRoute(
        path: Routes.newPassword,
        builder: (_, _) => const NewPasswordScreen(),
      ),
      GoRoute(path: Routes.goals, builder: (_, _) => const GoalsScreen()),
      // The custom-scheme link also reaches go_router, as "/" or "/auth-callback"; the auth
      // gateway exchanges the code on its own, and the guard picks the screen once the session is known.
      GoRoute(path: '/', redirect: (_, _) => Routes.start),
      GoRoute(path: Routes.authCallback, redirect: (_, _) => Routes.start),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => ShellScaffold(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.diary,
                builder: (context, _) => DiaryScreen(
                  onOpenMeal: (meal, date) => context.go(
                    '${Routes.diaryMeal}/${Uri.encodeComponent(meal.id)}?date=${date.toIso()}',
                  ),
                  onAddEntry: (meal, date) => context.go(
                    '${Routes.diaryAdd}?${_mealDateQuery(meal, date)}',
                  ),
                ),
                routes: [
                  // Unknown meal or date values go back to the Diary (untrusted boundary).
                  GoRoute(
                    path: 'meal/:meal',
                    redirect: (_, state) =>
                        _mealAndDate(state) == null ? Routes.diary : null,
                    builder: (context, state) {
                      final params = _mealAndDate(state);
                      if (params == null) return const SizedBox.shrink();
                      final (:meal, :date) = params;
                      return MealDetailsScreen(
                        meal: meal,
                        date: date,
                        onAddProduct: () => context.go(
                          '${Routes.diaryAdd}?${_mealDateQuery(meal, date)}',
                        ),
                        onOpenEntry: (id) =>
                            context.go('${Routes.diaryEntry}/$id'),
                        onCopy: () => context.go(
                          '${Routes.diaryMeal}/${Uri.encodeComponent(meal.id)}/copy?date=${date.toIso()}',
                        ),
                      );
                    },
                    routes: [
                      // The copy screen pops back to the meal on success (Q12).
                      GoRoute(
                        path: 'copy',
                        redirect: _redirectWithoutMealAndDate,
                        builder: (_, state) {
                          final params = _mealAndDate(state);
                          if (params == null) return const SizedBox.shrink();
                          return CopyMealScreen(
                            meal: params.meal,
                            date: params.date,
                          );
                        },
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'add',
                    redirect: (_, state) =>
                        _mealAndDate(state) == null ? Routes.diary : null,
                    builder: (context, state) {
                      final params = _mealAndDate(state);
                      if (params == null) return const SizedBox.shrink();
                      final (:meal, :date) = params;
                      final query = _mealDateQuery(meal, date);
                      final l10n = AppLocalizations.of(context);
                      return AddProductScreen(
                        title: l10n.addTo(
                          DiaryFormat(l10n).mealName(
                            meal,
                            ref.read(mealsProvider).value ?? const [],
                          ),
                        ),
                        onPick: (product) => context.go(
                          '${Routes.diaryAddQuantity}?$query',
                          extra: snapshotOfProduct(product),
                        ),
                        // A recent opens the form with the quantity and unit it was last used with (BP-003).
                        onPickRecent: (recent) => context.go(
                          '${Routes.diaryAddQuantity}?$query'
                          '&quantity=${recent.quantity}&unit=${recent.unit.name}',
                          extra: snapshotOfProduct(recent.product),
                        ),
                        onScan: () =>
                            context.go('${Routes.diaryAddScan}?$query'),
                        onCreateOwn: () =>
                            context.go('${Routes.diaryAddNew}?$query'),
                        onEdit: (product) => context.go(
                          '${Routes.diaryAddEdit}/${product.id}?$query',
                        ),
                      );
                    },
                    routes: [
                      GoRoute(
                        path: 'scan',
                        redirect: _redirectWithoutMealAndDate,
                        builder: (context, state) {
                          final params = _mealAndDate(state);
                          if (params == null) return const SizedBox.shrink();
                          final query = _mealDateQuery(
                            params.meal,
                            params.date,
                          );
                          return ScanScreen(
                            onPick: (product) => context.go(
                              '${Routes.diaryAddQuantity}?$query',
                              extra: snapshotOfProduct(product),
                            ),
                            onCreateOwn: (barcode) => context.go(
                              '${Routes.diaryAddNew}?$query&barcode=$barcode',
                            ),
                            onSearchByName: () =>
                                context.go('${Routes.diaryAdd}?$query'),
                          );
                        },
                      ),
                      GoRoute(
                        path: 'new',
                        redirect: _redirectWithoutMealAndDate,
                        builder: (context, state) {
                          final params = _mealAndDate(state);
                          if (params == null) return const SizedBox.shrink();
                          final query = _mealDateQuery(
                            params.meal,
                            params.date,
                          );
                          return ProductFormScreen.create(
                            // The barcode comes from a scan; the form validates it like typed text.
                            initialBarcode:
                                state.uri.queryParameters['barcode'],
                            onSaved: (product) => context.go(
                              '${Routes.diaryAddQuantity}?$query',
                              extra: snapshotOfProduct(product),
                            ),
                            // "Save as a product" off: the values are logged once, nothing is stored.
                            onValues: (values) => context.go(
                              '${Routes.diaryAddQuantity}?$query',
                              extra: snapshotOfValues(values),
                            ),
                          );
                        },
                      ),
                      GoRoute(
                        path: 'edit/:id',
                        redirect: _redirectWithoutMealAndDate,
                        builder: (context, state) {
                          final params = _mealAndDate(state);
                          if (params == null) return const SizedBox.shrink();
                          final back =
                              '${Routes.diaryAdd}?${_mealDateQuery(params.meal, params.date)}';
                          return EditProductScreen(
                            productId: state.pathParameters['id'] ?? '',
                            onSaved: (_) => context.go(back),
                            onDeleted: () => context.go(back),
                          );
                        },
                      ),
                      GoRoute(
                        path: 'quantity',
                        redirect: (_, state) =>
                            _mealAndDate(state) == null ||
                                state.extra is! ProductSnapshot
                            ? Routes.diary
                            : null,
                        builder: (context, state) {
                          final params = _mealAndDate(state);
                          final product = state.extra;
                          if (params == null || product is! ProductSnapshot) {
                            return const SizedBox.shrink();
                          }
                          // The last quantity and unit of a recent come as text: untrusted until checked.
                          final query = state.uri.queryParameters;
                          final quantity = double.tryParse(
                            query['quantity'] ?? '',
                          );
                          return EntryFormScreen.create(
                            snapshot: product,
                            meal: params.meal,
                            date: params.date,
                            initialQuantity:
                                quantity != null &&
                                    quantity.isFinite &&
                                    quantity > 0
                                ? quantity
                                : null,
                            initialUnit: EntryUnit.values
                                .asNameMap()[query['unit']],
                            favoriteStar: favoriteStarFor,
                            // A saved entry brings the user back to the Diary, not to the add screen.
                            onAdded: () => context.go(Routes.diary),
                          );
                        },
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'entry/:id',
                    builder: (context, state) {
                      final entryId = state.pathParameters['id'] ?? '';
                      return EntryFormScreen.edit(
                        entryId: entryId,
                        favoriteStar: favoriteStarFor,
                        onEditProduct: (productId) =>
                            context.push<ProductSnapshot>(
                              '${Routes.diaryEntry}/$entryId/product/$productId',
                            ),
                        productDeleted: (productId) => ref
                            .read(localProductsProvider)
                            .isDeletedOwn(productId),
                        ownProductExists: (productId) async =>
                            await ref
                                .read(localProductsProvider)
                                .findOwn(productId) !=
                            null,
                        onEditValues: (current) =>
                            context.push<ProductSnapshot>(
                              '${Routes.diaryEntry}/$entryId/values',
                              extra: current,
                            ),
                      );
                    },
                    routes: [
                      // The values of an entry typed in by hand: the form hands the new snapshot back.
                      GoRoute(
                        path: 'values',
                        redirect: (_, state) => state.extra is! ProductSnapshot
                            ? Routes.diary
                            : null,
                        builder: (context, state) {
                          final current = state.extra;
                          if (current is! ProductSnapshot) {
                            return const SizedBox.shrink();
                          }
                          return ProductFormScreen.entryValues(
                            initialValues: valuesOfSnapshot(current),
                            onValues: (values) =>
                                context.pop(snapshotOfValues(values)),
                            // Saved as a product: the entry now points at it.
                            onSaved: (product) =>
                                context.pop(snapshotOfProduct(product)),
                          );
                        },
                      ),
                      // The product editor of an entry; the entry takes the saved values when it is saved (BR-007).
                      GoRoute(
                        path: 'product/:productId',
                        builder: (context, state) => EditProductScreen(
                          productId: state.pathParameters['productId'] ?? '',
                          // The entry takes the saved values of the product (see EntryFormScreen).
                          onSaved: (product) =>
                              context.pop(snapshotOfProduct(product)),
                          onDeleted: () => context.pop(),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.summary,
                builder: (_, _) => const SummaryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.settings,
                builder: (context, _) => SettingsScreen(
                  onEditGoals: () => context.go(Routes.editGoals),
                  onOpenAbout: () => context.go(Routes.about),
                  onEditMeals: () => context.go(Routes.editMeals),
                  onSignOut: () => manualSignOut(
                    prepare: ref.read(prepareSignOutProvider).call,
                    confirm: (unsent) =>
                        showUnsentChangesDialog(context, count: unsent),
                    // Sign-out forgets the reminders and the product cache too: the next user of the phone
                    // starts clean (FR-012).
                    wipe: () => ref.read(clearLocalUserDataProvider)(),
                    signOut: () async {
                      await ref.read(signOutProvider)();
                    },
                  ),
                  syncSection: const SyncSettingsSection(),
                  remindersSection: const RemindersSection(),
                  onDeleteAccount: () {
                    showDeleteAccountDialog(context);
                  },
                ),
                routes: [
                  GoRoute(
                    path: 'goals',
                    builder: (context, _) => EditGoalsScreen(
                      onDone: () => context.go(Routes.settings),
                    ),
                  ),
                  GoRoute(
                    path: 'meals',
                    builder: (_, _) => const MealsScreen(),
                  ),
                  GoRoute(
                    path: 'about',
                    builder: (_, _) => const AboutScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

/// Query string that carries the meal and the day through the add-product screens.
String _mealDateQuery(Meal meal, LocalDate date) =>
    'meal=${Uri.encodeQueryComponent(meal.id)}&date=${date.toIso()}';

/// Sends a route without a valid meal and day back to the Diary (untrusted boundary).
String? _redirectWithoutMealAndDate(BuildContext _, GoRouterState state) =>
    _mealAndDate(state) == null ? Routes.diary : null;

/// The `meal` (path or query) and `date` (query) of a Diary child route, or null when either is not a
/// valid value. A redirect sends such a route to the Diary, so a builder only sees valid ones.
({Meal meal, LocalDate date})? _mealAndDate(GoRouterState state) {
  final id =
      state.pathParameters['meal'] ?? state.uri.queryParameters['meal'] ?? '';
  final meal = Meal.tryParse(id);
  final date = LocalDate.parseIso(state.uri.queryParameters['date'] ?? '');
  if (meal == null || date == null) return null;
  return (meal: meal, date: date);
}
