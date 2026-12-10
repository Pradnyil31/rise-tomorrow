import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';
import '../models/user_profile.dart';

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

/// Selected user type during onboarding (used at registration)
final selectedUserTypeProvider = StateProvider<UserType>((ref) => UserType.general);

/// Stream of Firebase auth state changes
final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges;
});

/// Currently loaded user profile
final userProfileProvider =
    StateNotifierProvider<UserProfileNotifier, AsyncValue<UserProfile?>>((ref) {
  return UserProfileNotifier(ref);
});

class UserProfileNotifier
    extends StateNotifier<AsyncValue<UserProfile?>> {
  final Ref _ref;

  UserProfileNotifier(this._ref) : super(const AsyncValue.loading()) {
    _ref.listen<AsyncValue<User?>>(authStateProvider, (prev, next) {
      next.when(
        data: (user) async {
          if (user == null) {
            state = const AsyncValue.data(null);
          } else {
            await _load(user);
          }
        },
        loading: () => state = const AsyncValue.loading(),
        error: (e, st) => state = AsyncValue.error(e, st),
      );
    }, fireImmediately: true);
  }

  Future<void> _load(User user) async {
    state = const AsyncValue.loading();
    try {
      var profile =
          await _ref.read(authServiceProvider).fetchUserProfile(user.uid);
      if (profile == null) {
        // Brief delay in case registration is still writing the Firestore profile
        await Future.delayed(const Duration(milliseconds: 800));
        profile =
            await _ref.read(authServiceProvider).fetchUserProfile(user.uid);
      }
      if (profile == null) {
        await user.reload();
        final freshUser = FirebaseAuth.instance.currentUser ?? user;
        final fallbackName = (freshUser.displayName != null && freshUser.displayName!.isNotEmpty)
            ? freshUser.displayName!
            : (freshUser.email != null && freshUser.email!.isNotEmpty)
                ? freshUser.email!.split('@').first
                : 'User';
        profile = UserProfile(
          uid: freshUser.uid,
          email: freshUser.email ?? '',
          displayName: fallbackName,
          userType: _ref.read(selectedUserTypeProvider),
          createdAt: DateTime.now(),
        );
        await _ref.read(authServiceProvider).updateUserProfile(profile);
      }
      state = AsyncValue.data(profile);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> update(UserProfile profile) async {
    await _ref.read(authServiceProvider).updateUserProfile(profile);
    state = AsyncValue.data(profile);
  }

  Future<void> signOut() async {
    await _ref.read(authServiceProvider).signOut();
    state = const AsyncValue.data(null);
  }
}
