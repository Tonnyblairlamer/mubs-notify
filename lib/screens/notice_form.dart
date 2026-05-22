import 'package:flutter/material.dart';
import '../models/notice.dart';
import '../services/notice_service.dart';
import '../utils/categories.dart';

class NoticeFormScreen extends StatefulWidget {
  /// Pass an existing [notice] to edit it; leave null to create a new one.
  final Notice? notice;

  const NoticeFormScreen({super.key, this.notice});

  @override
  State<NoticeFormScreen> createState() => _NoticeFormScreenState();
}

class _NoticeFormScreenState extends State<NoticeFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _service = NoticeService();
  late final TextEditingController _title;
  late final TextEditingController _body;
  late String _category;
  bool _loading = false;

  bool get _isEditing => widget.notice != null;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.notice?.title ?? '');
    _body = TextEditingController(text: widget.notice?.body ?? '');
    _category =
        widget.notice?.category ?? NoticeCategories.defaultCategory;
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      if (_isEditing) {
        final updated = widget.notice!.copyWith(
          title: _title.text.trim(),
          body: _body.text.trim(),
          category: _category,
        );
        await _service.updateNotice(updated);
      } else {
        await _service.createNotice(
          title: _title.text.trim(),
          body: _body.text.trim(),
          category: _category,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Notice' : 'Create Notice'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: _title,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Title is required' : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  border: OutlineInputBorder(),
                ),
                items: NoticeCategories.all
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => setState(
                    () => _category = v ?? NoticeCategories.defaultCategory),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _body,
                maxLines: 8,
                decoration: const InputDecoration(
                  labelText: 'Body',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Body is required' : null,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _loading ? null : _save,
                icon: _loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save),
                label: Text(_loading
                    ? 'Saving...'
                    : _isEditing
                        ? 'Update Notice'
                        : 'Create Notice'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
