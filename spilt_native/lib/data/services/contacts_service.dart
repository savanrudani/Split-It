import 'package:flutter_contacts/flutter_contacts.dart';
import '../../core/utils/formatters.dart';
import '../models/user_model.dart';
import 'firestore_service.dart';

class DeviceContactUser {
  final UserModel user;
  final String contactName;

  DeviceContactUser({required this.user, required this.contactName});
}

class ContactsService {
  static final ContactsService instance = ContactsService._();
  ContactsService._();

  Future<List<DeviceContactUser>> fetchContactUsers(String myUid, String myPhone) async {
    final hasPermission = await FlutterContacts.requestPermission(readonly: true);
    if (!hasPermission) return [];

    try {
      final contacts = await FlutterContacts.getContacts(withProperties: true);
      final myNormPhone = Formatters.normalizePhone(myPhone);

      final Map<String, String> phoneToName = {};
      for (final contact in contacts) {
        for (final phone in contact.phones) {
          final norm = Formatters.normalizePhone(phone.number);
          if (norm.length == 10 && norm != myNormPhone) {
            phoneToName[norm] = contact.displayName;
          }
        }
      }

      final List<DeviceContactUser> matchedUsers = [];
      // Look up contacts in Firestore
      for (final entry in phoneToName.entries) {
        final users = await FirestoreService.instance.searchUsersByPhone(entry.key);
        for (final u in users) {
          if (u.uid != myUid) {
            matchedUsers.add(DeviceContactUser(user: u, contactName: entry.value));
          }
        }
      }

      // Deduplicate by uid
      final Map<String, DeviceContactUser> byUid = {};
      for (final match in matchedUsers) {
        byUid[match.user.uid] = match;
      }
      return byUid.values.toList();
    } catch (_) {
      return [];
    }
  }
}
