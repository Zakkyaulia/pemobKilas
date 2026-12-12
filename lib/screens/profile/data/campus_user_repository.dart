import '../../../services/user_api_service.dart';
import 'campus_users_data.dart';

/// Sumber data akun mahasiswa lain: pencarian (FR-B4) dan QR Profil (FR-B5).
class CampusUserRepository {
  const CampusUserRepository();

  static const CampusUserRepository instance = CampusUserRepository();

  /// Akun yang cocok dengan [query] (username, nama, atau jurusan).
  /// Melempar [UserApiException] jika pencarian gagal.
  Future<List<CampusUserItem>> search(String query) =>
      UserApiService.searchUsers(query);

  /// Memeriksa satu username; hasilnya membedakan tidak ditemukan dan offline.
  Future<UserLookupResult> lookup(String username) =>
      UserApiService.getUserByUsername(username);

  /// Profil publik [username]. Melempar [UserApiException] jika gagal.
  Future<CampusUserItem> fetch(String username) =>
      UserApiService.fetchUser(username);
}
