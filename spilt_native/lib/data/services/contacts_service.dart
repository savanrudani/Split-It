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

  List<DeviceContactUser>? _cache;
  String? _cachedForUid;

  void clearCache() {
    _cache = null;
    _cachedForUid = null;
  }

  Future<List<DeviceContactUser>> fetchContactUsers(String myUid, String myPhone) async {
    if (_cache != null && _cachedForUid == myUid && _cache!.isNotEmpty) {
      return _cache!;
    }

    final hasPermission = await FlutterContacts.requestPermission(readonly: true);
    if (!hasPermission) return [];

    try {
      final contacts = await FlutterContacts.getContacts(withProperties: true);
      final myNormPhone = Formatters.normalizePhone(myPhone);

      final Map<String, String> phoneToName = {};
      for (final contact in contacts) {
        for (final phone in contact.phones) {
          final norm = Formatters.normalizePhone(phone.number);
          if (norm.length == 10 && (myNormPhone.isEmpty || norm != myNormPhone)) {
            phoneToName[norm] = contact.displayName;
          }
        }
      }

      final List<String> allPhones = phoneToName.keys.toList();
      final users = await FirestoreService.instance.searchUsersByPhonesBatch(allPhones);

      final List<DeviceContactUser> matchedUsers = [];
      for (final u in users) {
        final norm = Formatters.normalizePhone(u.phone);
        final isSelf = u.uid == myUid || (myNormPhone.isNotEmpty && norm == myNormPhone);
        if (!isSelf) {
          final cName = phoneToName[norm] ?? u.name;
          matchedUsers.add(DeviceContactUser(user: u, contactName: cName));
        }
      }

      // Deduplicate by uid
      final Map<String, DeviceContactUser> byUid = {};
      for (final match in matchedUsers) {
        byUid[match.user.uid] = match;
      }
      final result = byUid.values.toList();
      _cachedForUid = myUid;
      _cache = result;
      return result;
    } catch (_) {
      return [];
    }
  }

  DeviceContactUser? getContactByUid(String uid) {
    if (_cache == null) return null;
    for (final c in _cache!) {
      if (c.user.uid == uid) return c;
    }
    return null;
  }

  DeviceContactUser? getContactByPhone(String phone) {
    if (_cache == null) return null;
    final norm = Formatters.normalizePhone(phone);
    if (norm.isEmpty) return null;
    for (final c in _cache!) {
      final cNorm = Formatters.normalizePhone(c.user.phone);
      if (cNorm.isNotEmpty && (cNorm.endsWith(norm) || norm.endsWith(cNorm))) {
        return c;
      }
    }
    return null;
  }
}
