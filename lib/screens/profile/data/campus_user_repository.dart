import '../../../services/user_api_service.dart';
import 'campus_users_data.dart';

class CampusUserRepository {
  const CampusUserRepository();

  static const CampusUserRepository instance = CampusUserRepository();

  Future<List<CampusUserItem>> search(String query) =>
      UserApiService.searchUsers(query);

  Future<UserLookupResult> lookup(String username) =>
      UserApiService.getUserByUsername(username);

  Future<CampusUserItem> fetch(String username) =>
      UserApiService.fetchUser(username);
}
