import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/data/repository_provider.dart';
import '../../core/models/mock_models.dart';
import '../../core/supabase/supabase_service.dart';
import '../../theme/colors.dart';
import '../../widgets/campus_scaffold.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/hero_card.dart';
import '../../widgets/input_field.dart';
import '../../widgets/primary_button.dart';

class DirectMessagePage extends StatefulWidget {
  const DirectMessagePage({super.key});

  @override
  State<DirectMessagePage> createState() => _DirectMessagePageState();
}

class _DirectMessagePageState extends State<DirectMessagePage> {
  final TextEditingController messageController = TextEditingController();
  String? selectedStudentNumber;
  bool isSending = false;
  bool _loadingStudents = true;

  @override
  void initState() {
    super.initState();
    unawaited(_ensureStudentsLoaded());
  }

  Future<void> _ensureStudentsLoaded() async {
    await SupabaseService.ensureStudentsDataLoaded();
    if (!mounted) return;
    setState(() => _loadingStudents = false);
  }

  @override
  void dispose() {
    messageController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (isSending) return;
    if (_loadingStudents) return;
    if (selectedStudentNumber == null ||
        messageController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bir kişi sec ve mesaj yaz.')),
      );
      return;
    }

    setState(() => isSending = true);
    try {
      final selected = appRepository.students
          .where((student) => student.number == selectedStudentNumber)
          .firstOrNull;
      if (selected == null) {
        throw Exception('Seçilen kullanıcı bulunamadı. Listeyi yenileyin.');
      }

      await SupabaseService.createDirectMessage(
        target: selected,
        initialMessage: messageController.text.trim(),
      );

      final dm = appRepository.groups.firstWhere(
        (group) => group.name == selected.name,
        orElse: () => GroupItem(
          name: selected.name,
          memberCount: 'Direkt mesaj',
          muted: false,
          color: AppColors.teal,
          avatarIndex: 0,
          isDirect: true,
        ),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Mesaj ${selected.name} kişisine gönderildi.')),
      );
      Navigator.of(context).pop(dm);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Mesaj gönderilemedi: $error')));
    } finally {
      if (mounted) setState(() => isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final students = appRepository.students
        .where(
          (student) =>
              student.number != appRepository.student.number ||
              student.name != appRepository.student.name,
        )
        .toList();

    return CampusScaffold(
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(0, 28, 0, 40),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const HeroCard(
                  title: 'Direkt Mesaj Baslat',
                  subtitle:
                      'Kişi secip ilk mesaji ayni ekrandan gönderebilirsin.',
                  badges: [HeroCardBadge(label: 'Hizli DM')],
                ),
                const SizedBox(height: 18),
                if (_loadingStudents && students.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: GlassCard(
                      child: Row(
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 10),
                          Expanded(child: Text('Kişiler yükleniyor...')),
                        ],
                      ),
                    ),
                  )
                else if (students.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: GlassCard(
                      child: Text(
                        'Mesaj gönderebileceğin başka kullanıcı bulunamadı.',
                      ),
                    ),
                  )
                else
                  ...students.map(
                    (student) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GestureDetector(
                        onTap: () => setState(
                          () => selectedStudentNumber = student.number,
                        ),
                        child: GlassCard(
                          child: Row(
                            children: [
                              const Icon(CupertinoIcons.person_crop_circle),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  '${student.name} • ${student.role}',
                                ),
                              ),
                              IgnorePointer(
                                child: Checkbox(
                                  value:
                                      selectedStudentNumber == student.number,
                                  onChanged: (_) {},
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                GlassCard(
                  child: InputField(
                    hint: 'Mesaj',
                    icon: CupertinoIcons.chat_bubble_text_fill,
                    controller: messageController,
                    maxLines: 4,
                  ),
                ),
                const SizedBox(height: 12),
                PrimaryButton(
                  label: 'Gönder',
                  onTap: _loadingStudents ? null : _send,
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
