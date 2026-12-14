import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/favorites/data/repositories/favorite_repository_impl.dart';
import 'package:sweepfood/features/favorites/domain/entities/favorite_menu.dart';

part 'favorite_menus_controller.g.dart';

@riverpod
class FavoriteMenusController extends _$FavoriteMenusController {
  @override
  Future<List<FavoriteMenu>> build() async {
    final repo = ref.watch(favoriteRepositoryProvider);
    final res = await repo.fetchFavoriteMenus();
    return res.valueOrThrow;
  }

  Future<FavoriteMenu> createMenu({
    required String name,
    String? description,
  }) async {
    final link = ref.keepAlive();
    try {
      final repo = ref.read(favoriteRepositoryProvider);
      final res = await repo.createFavoriteMenu(
        name: name,
        description: description,
      );
      final created = res.fold((f) => throw f, (menu) {
        if (ref.mounted) {
          ref.invalidateSelf();
        }
        return menu;
      });
      return created;
    } finally {
      link.close();
    }
  }

  Future<void> updateMenu(
    String menuId, {
    String? name,
    String? description,
  }) async {
    final link = ref.keepAlive();
    try {
      final repo = ref.read(favoriteRepositoryProvider);
      final res = await repo.updateFavoriteMenu(
        menuId,
        name: name,
        description: description,
      );
      res.fold((f) => throw f, (_) {
        if (ref.mounted) {
          ref.invalidateSelf();
          ref.invalidate(favoriteMenuDetailControllerProvider(menuId));
        }
      });
    } finally {
      link.close();
    }
  }

  Future<void> deleteMenu(String menuId) async {
    final link = ref.keepAlive();
    try {
      final repo = ref.read(favoriteRepositoryProvider);
      final res = await repo.deleteFavoriteMenu(menuId);
      res.fold((f) => throw f, (_) {
        if (ref.mounted) {
          ref.invalidateSelf();
        }
      });
    } finally {
      link.close();
    }
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }
}

@riverpod
class FavoriteMenuDetailController extends _$FavoriteMenuDetailController {
  @override
  Future<FavoriteMenuDetail> build(String menuId) async {
    final repo = ref.watch(favoriteRepositoryProvider);
    final res = await repo.fetchFavoriteMenuDetail(menuId);
    return res.valueOrThrow;
  }

  Future<void> addRecipe(String recipeId) async {
    final link = ref.keepAlive();
    try {
      final repo = ref.read(favoriteRepositoryProvider);
      final res = await repo.addMenuItem(menuId, recipeId);
      res.fold((f) => throw f, (_) {
        if (ref.mounted) {
          ref.invalidateSelf();
          ref.invalidate(favoriteMenusControllerProvider);
        }
      });
    } finally {
      link.close();
    }
  }

  Future<void> removeRecipe(String itemId) async {
    final link = ref.keepAlive();
    try {
      final repo = ref.read(favoriteRepositoryProvider);
      final res = await repo.removeMenuItem(menuId, itemId);
      res.fold((f) => throw f, (_) {
        if (ref.mounted) {
          ref.invalidateSelf();
          ref.invalidate(favoriteMenusControllerProvider);
        }
      });
    } finally {
      link.close();
    }
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }
}
