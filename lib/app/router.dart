import 'package:go_router/go_router.dart';

import '../core/material.dart';
import '../features/ai/ai_chat_screen.dart';
import '../features/ai/ai_history_screen.dart';
import '../features/ai/draft_review_screen.dart';
import '../features/ai/import_screen.dart';
import '../features/ai/web_search_screen.dart';
import '../features/auth/auth_screen.dart';
import '../features/hinkulin/hinkulin_settings_screen.dart';
import '../features/home/home_screen.dart';
import '../features/more/temperatures_screen.dart';
import '../features/more/timer_screen.dart';
import '../features/more/converter_screen.dart';
import '../features/recipes/pantry_screen.dart';
import '../features/kitchen/offers_screen.dart';
import '../features/kitchen/sale_recipes_screen.dart';
import '../features/more/chatgpt_screen.dart';
import '../features/more/connection_screen.dart';
import '../features/more/kitchen_screen.dart';
import '../features/more/more_screen.dart';
import '../features/recipes/tags_screen.dart';
import '../features/more/trash_screen.dart';
import '../features/recipes/recipe_detail_screen.dart';
import '../features/recipes/recipe_edit_screen.dart';
import '../core/screen_wake.dart';
import '../features/cooking/cooking_screen.dart';
import '../features/kitchen/diary_entry_screen.dart';
import '../features/kitchen/diary_screen.dart';
import '../features/kitchen/plan_screen.dart';
import '../features/kitchen/wishes.dart' show WishesScreen;
import '../features/kitchen/best_buy_panel.dart' show ReceiptSheet;
import '../features/kitchen/shopping_lists_screen.dart';
import '../features/kitchen/shopping_screen.dart';
import '../features/more/family_screen.dart';
import '../features/photos/recipe_photos_screen.dart';
import '../features/recipes/recipes_screen.dart';
import '../features/shell/main_shell.dart';
import '../features/splash/splash_screen.dart';

/// Cesty v aplikaci.
abstract final class Routes {
  static const splash = '/';
  static const auth = '/auth';
  static const home = '/home';
  static const recipes = '/recipes';
  static const favorites = '/favorites';
  static const more = '/more';
  static const trash = '/more/trash';
  static const connection = '/more/connection';
  static const kitchen = '/more/kitchen';
  static const hinkulin = '/more/hinkulin';
  static const temperatures = '/more/temperatures';
  static const chatGpt = '/more/chatgpt';
  static const newRecipe = '/recipe/new';
  static const ai = '/ai';
  static const aiHistory = '/ai/history';
  static const webSearch = '/ai/search';
  static const importRecipe = '/ai/import';
  static const draft = '/ai/draft';
  static const shopping = '/shopping';
  static const plan = '/plan';
  static const tags = '/tags';
  static const diary = '/diary';
  static const family = '/more/family';
  static const timer = '/more/timer';
  static const converter = '/more/convert';
  static const pantry = '/more/pantry';
  static const saleRecipes = '/more/sales';
  static const offers = '/more/offers';
  static const wishes = '/more/wishes';

  /// Účtenka v PDF sdílená z jiné aplikace.
  static String receiptPdf(String path) =>
      Uri(path: '/receipt', queryParameters: {'pdf': path}).toString();

  static String diaryFor(String recipeId) =>
      Uri(path: diary, queryParameters: {'recipe': recipeId}).toString();
  static String diaryEntry(String id) => '/diary/$id';

  /// Režim Vaříme spolu, volitelně na jiný počet porcí / kusů.
  static String cook(String recipeId, {double? servings}) => Uri(
    path: '/cook/$recipeId',
    queryParameters: servings == null ? null : {'s': '$servings'},
  ).toString();

  /// Chat s AI: pokračování konverzace nebo rozhovor nad receptem.
  static String aiChat({
    String? conversationId,
    String? recipeId,
    String? draft,
  }) {
    final parameters = {
      'c': ?conversationId,
      'recipe': ?recipeId,
      'draft': ?draft,
    };
    return Uri(
      path: ai,
      queryParameters: parameters.isEmpty ? null : parameters,
    ).toString();
  }

  /// Hledání na internetu s předvyplněným dotazem nebo podle receptu.
  static String webSearchWith({String? query, String? similarRecipeId}) {
    final parameters = {
      if (query != null && query.isNotEmpty) 'q': query,
      'similar': ?similarRecipeId,
    };
    return Uri(
      path: webSearch,
      queryParameters: parameters.isEmpty ? null : parameters,
    ).toString();
  }

  static String recipe(String id) => '/recipe/$id';
  static String shoppingList(String id) => '/shopping/$id';
  static String editRecipe(String id) => '/recipe/$id/edit';
  static String recipePhotos(String id) => '/recipe/$id/photos';

  static String recipesWith({
    String? query,
    String? category,
    String? group,
    String? tag,
  }) {
    final parameters = {
      if (query != null && query.isNotEmpty) 'q': query,
      if (category != null && category.isNotEmpty) 'category': category,
      if (group != null && group.isNotEmpty) 'group': group,
      if (tag != null && tag.isNotEmpty) 'tag': tag,
    };
    return Uri(
      path: recipes,
      queryParameters: parameters.isEmpty ? null : parameters,
    ).toString();
  }

  static String newRecipeIn(String? category) => Uri(
    path: newRecipe,
    queryParameters: category == null || category.isEmpty
        ? null
        : {'category': category},
  ).toString();
}

GoRouter createRouter({String initialLocation = Routes.splash}) {
  final rootKey = GlobalKey<NavigatorState>();
  final branchKeys = List.generate(5, (_) => GlobalKey<NavigatorState>());

  Page<void> page(GoRouterState state, Widget child) =>
      MaterialPage<void>(key: state.pageKey, child: child);

  Page<void> tab(GoRouterState state, Widget child) =>
      NoTransitionPage<void>(key: state.pageKey, child: child);

  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: initialLocation,
    observers: [appRouteObserver],
    routes: [
      GoRoute(
        path: Routes.splash,
        pageBuilder: (context, state) => page(state, const SplashScreen()),
      ),
      GoRoute(
        path: Routes.auth,
        pageBuilder: (context, state) => page(state, const AuthScreen()),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) =>
            MainShell(shell: shell, branchKeys: branchKeys),
        branches: [
          StatefulShellBranch(
            navigatorKey: branchKeys[0],
            routes: [
              GoRoute(
                path: Routes.home,
                pageBuilder: (context, state) => tab(state, const HomeScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: branchKeys[1],
            routes: [
              GoRoute(
                path: Routes.recipes,
                pageBuilder: (context, state) => tab(
                  state,
                  RecipesScreen(
                    initialQuery: state.uri.queryParameters['q'] ?? '',
                    initialCategory: state.uri.queryParameters['category'],
                    initialGroup: state.uri.queryParameters['group'],
                    initialTag: state.uri.queryParameters['tag'],
                  ),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: branchKeys[2],
            routes: [
              GoRoute(
                path: Routes.shopping,
                pageBuilder: (context, state) =>
                    tab(state, const ShoppingListsScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: branchKeys[3],
            routes: [
              GoRoute(
                path: Routes.plan,
                pageBuilder: (context, state) => tab(state, const PlanScreen()),
              ),
            ],
          ),
          // Více: nabídka nástrojů. Nástroje (/more/…) se otevírají
          // nad aktuální záložkou, takže Zpět vrací tam, odkud přišly.
          StatefulShellBranch(
            navigatorKey: branchKeys[4],
            routes: [
              GoRoute(
                path: Routes.more,
                pageBuilder: (context, state) => tab(state, const MoreScreen()),
              ),
            ],
          ),
        ],
      ),
      // Oblíbené a Štítky: otevírají se z Receptů a z Domů, se šipkou zpět.
      GoRoute(
        path: Routes.favorites,
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) =>
            page(state, const RecipesScreen(favoritesOnly: true)),
      ),
      GoRoute(
        path: Routes.tags,
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) => page(state, const TagsScreen()),
      ),
      // Detail seznamu je mimo spodní lištu: otevírá se i z receptu nebo
      // plánu (tedy zvenku) a nesmí tím vzniknout druhá kopie hlavní obrazovky.
      GoRoute(
        path: '${Routes.shopping}/:id',
        pageBuilder: (context, state) =>
            page(state, ShoppingScreen(listId: state.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/receipt',
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) => page(
          state,
          Scaffold(
            appBar: AppBar(title: const Text('Účtenka')),
            body: SafeArea(
              child: ReceiptSheet(pdfPath: state.uri.queryParameters['pdf']),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/more/trash',
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) => page(state, const TrashScreen()),
      ),
      GoRoute(
        path: '/more/connection',
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) => page(state, const ConnectionScreen()),
      ),
      GoRoute(
        path: '/more/chatgpt',
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) => page(state, const ChatGptScreen()),
      ),
      GoRoute(
        path: '/more/wishes',
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) => page(state, const WishesScreen()),
      ),
      GoRoute(
        path: '/more/family',
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) => page(state, const FamilyScreen()),
      ),
      GoRoute(
        path: '/more/kitchen',
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) => page(state, const KitchenScreen()),
      ),
      GoRoute(
        path: '/more/hinkulin',
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) =>
            page(state, const HinkulinSettingsScreen()),
      ),
      GoRoute(
        path: '/more/temperatures',
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) =>
            page(state, const TemperaturesScreen()),
      ),
      GoRoute(
        path: '/more/timer',
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) => page(state, const TimerScreen()),
      ),
      GoRoute(
        path: '/more/convert',
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) => page(state, const ConverterScreen()),
      ),
      GoRoute(
        path: '/more/pantry',
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) => page(state, const PantryScreen()),
      ),
      GoRoute(
        path: '/more/offers',
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) => page(state, const OffersScreen()),
      ),
      GoRoute(
        path: '/more/sales',
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) => page(state, const SaleRecipesScreen()),
      ),
      GoRoute(
        path: Routes.ai,
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) => page(
          state,
          AiChatScreen(
            conversationId: state.uri.queryParameters['c'],
            recipeId: state.uri.queryParameters['recipe'],
            draft: state.uri.queryParameters['draft'],
          ),
        ),
        routes: [
          GoRoute(
            path: 'history',
            parentNavigatorKey: rootKey,
            pageBuilder: (context, state) =>
                page(state, const AiHistoryScreen()),
          ),
          GoRoute(
            path: 'search',
            parentNavigatorKey: rootKey,
            pageBuilder: (context, state) => page(
              state,
              WebSearchScreen(
                initialQuery: state.uri.queryParameters['q'] ?? '',
                similarRecipeId: state.uri.queryParameters['similar'],
              ),
            ),
          ),
          GoRoute(
            path: 'import',
            parentNavigatorKey: rootKey,
            pageBuilder: (context, state) => page(state, const ImportScreen()),
          ),
          GoRoute(
            path: 'draft',
            parentNavigatorKey: rootKey,
            pageBuilder: (context, state) {
              final extra = state.extra;
              return page(
                state,
                DraftReviewScreen(
                  args: extra is DraftReviewArgs ? extra : null,
                ),
              );
            },
          ),
        ],
      ),
      GoRoute(
        path: Routes.diary,
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) => page(
          state,
          DiaryScreen(recipeId: state.uri.queryParameters['recipe']),
        ),
        routes: [
          GoRoute(
            path: ':id',
            parentNavigatorKey: rootKey,
            pageBuilder: (context, state) => page(
              state,
              DiaryEntryScreen(sessionId: state.pathParameters['id']!),
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/cook/:id',
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) => page(
          state,
          CookingScreen(
            recipeId: state.pathParameters['id']!,
            servings: double.tryParse(state.uri.queryParameters['s'] ?? ''),
          ),
        ),
      ),
      GoRoute(
        path: Routes.newRecipe,
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) => page(
          state,
          RecipeEditScreen(
            initialCategory: state.uri.queryParameters['category'],
          ),
        ),
      ),
      GoRoute(
        path: '/recipe/:id',
        parentNavigatorKey: rootKey,
        pageBuilder: (context, state) => page(
          state,
          RecipeDetailScreen(recipeId: state.pathParameters['id']!),
        ),
        routes: [
          GoRoute(
            path: 'edit',
            parentNavigatorKey: rootKey,
            pageBuilder: (context, state) => page(
              state,
              RecipeEditScreen(recipeId: state.pathParameters['id']),
            ),
          ),
          GoRoute(
            path: 'photos',
            parentNavigatorKey: rootKey,
            pageBuilder: (context, state) => page(
              state,
              RecipePhotosScreen(recipeId: state.pathParameters['id']!),
            ),
          ),
        ],
      ),
    ],
  );
}
