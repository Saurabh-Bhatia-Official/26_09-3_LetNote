abstract class SecurityRepository {
  Future<bool> hasPinSet();
  Future<void> setPin(String pin);
  Future<bool> verifyPin(String pin);
  Future<void> removePin();


  Future<int> getAutoLockTimeoutMinutes();
  Future<void> setAutoLockTimeoutMinutes(int minutes);

  /// Name of the persisted plan tier (`free` or `premium`).
  Future<String?> getPlanTier();
  Future<void> setPlanTier(String tier);
}
