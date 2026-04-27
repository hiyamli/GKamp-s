import 'package:flutter/foundation.dart';

class ActiveConversationService {
  static final ValueNotifier<String?> activeConversationName =
      ValueNotifier<String?>(null);

  static void setActive(String? groupName) {
    activeConversationName.value = groupName;
  }
}
