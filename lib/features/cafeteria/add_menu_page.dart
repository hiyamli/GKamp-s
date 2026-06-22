import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../theme/colors.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/input_field.dart';
import '../../widgets/primary_button.dart';

/// Manuel menü ekleme sayfası
class AddMenuPage extends StatefulWidget {
  const AddMenuPage({super.key});

  @override
  State<AddMenuPage> createState() => _AddMenuPageState();
}

class _AddMenuPageState extends State<AddMenuPage> {
  final _dateController = TextEditingController();
  final _mealsControllers = <TextEditingController>[];
  bool _isLoading = false;
  String? _errorMessage;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _dateController.text = _formatDate(_selectedDate);
    // Başlangıçta 4 yemek alanı
    for (int i = 0; i < 4; i++) {
      _mealsControllers.add(TextEditingController());
    }
  }

  @override
  void dispose() {
    _dateController.dispose();
    for (var controller in _mealsControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  Future<void> _selectDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppColors.sunrise,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: AppColors.ink,
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedDate != null) {
      setState(() {
        _selectedDate = pickedDate;
        _dateController.text = _formatDate(pickedDate);
      });
    }
  }

  void _addMealField() {
    setState(() {
      _mealsControllers.add(TextEditingController());
    });
  }

  void _removeMealField(int index) {
    if (_mealsControllers.length > 1) {
      setState(() {
        _mealsControllers[index].dispose();
        _mealsControllers.removeAt(index);
      });
    }
  }

  Future<void> _saveMenu() async {
    // Validasyon
    final meals = _mealsControllers
        .map((c) => c.text.trim())
        .where((text) => text.isNotEmpty)
        .toList();

    if (meals.isEmpty) {
      setState(() {
        _errorMessage = 'En az bir yemek eklemelisiniz';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final supabase = Supabase.instance.client;
      final dateStr = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
      final title = meals.join(', ');

      // Önce aynı tarihli menüyü sil
      await supabase
          .from('menu_items')
          .delete()
          .eq('menu_date', dateStr);

      // Yeni menüyü ekle
      await supabase.from('menu_items').insert({
        'menu_date': dateStr,
        'title': title,
      });

      if (mounted) {
        // Başarılı mesajı göster
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Menü başarıyla kaydedildi'),
            backgroundColor: AppColors.teal,
            behavior: SnackBarBehavior.floating,
          ),
        );

        // Sayfayı kapat ve geri dön
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Hata: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lightTop,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Menü Ekle'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tarih Seçin',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: _selectDate,
                      child: AbsorbPointer(
                        child: InputField(
                          controller: _dateController,
                          hint: 'Tarih',
                          icon: CupertinoIcons.calendar,
                          enabled: false,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Yemekler',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        CupertinoButton(
                          padding: EdgeInsets.zero,
                          onPressed: _addMealField,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                CupertinoIcons.add_circled_solid,
                                color: AppColors.teal,
                                size: 20,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Ekle',
                                style: TextStyle(
                                  color: AppColors.teal,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ..._mealsControllers.asMap().entries.map((entry) {
                      final index = entry.key;
                      final controller = entry.value;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: InputField(
                                controller: controller,
                                hint: 'Yemek ${index + 1}',
                                icon: CupertinoIcons.square_favorites,
                              ),
                            ),
                            if (_mealsControllers.length > 1) ...[
                              const SizedBox(width: 8),
                              CupertinoButton(
                                padding: EdgeInsets.zero,
                                onPressed: () => _removeMealField(index),
                                child: Icon(
                                  CupertinoIcons.minus_circle_fill,
                                  color: AppColors.coral,
                                  size: 24,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                GlassCard(
                  child: Row(
                    children: [
                      Icon(
                        CupertinoIcons.exclamationmark_triangle_fill,
                        color: AppColors.coral,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: AppColors.coral,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              PrimaryButton(
                label: _isLoading ? 'Kaydediliyor...' : 'Menüyü Kaydet',
                onTap: _isLoading ? null : _saveMenu,
                icon: _isLoading ? null : CupertinoIcons.checkmark_alt,
              ),
              const SizedBox(height: 100),
            ],
          ),
        ),
      ),
    );
  }
}
