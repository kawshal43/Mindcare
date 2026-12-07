import 'package:flutter/material.dart';

import '../../app/admin_theme.dart';
import '../../shared/admin_models.dart';

/// Admin screen for viewing, adding, updating, and deleting support resources.
///
/// Firestore requires an admin claim for changes and exposes only published
/// resources to active students. Use resource fields for general guidance.
class SupportResourcesScreen extends StatefulWidget {
  const SupportResourcesScreen({
    super.key,
    required this.resources,
    required this.onAddResource,
    required this.onUpdateResource,
    required this.onDeleteResource,
    this.saving = false,
  });

  final List<SupportResource> resources;
  final bool saving;
  final void Function({
    required String title,
    required String category,
    required String description,
    required bool published,
    required String link,
  }) onAddResource;
  final ValueChanged<SupportResource> onUpdateResource;
  final ValueChanged<SupportResource> onDeleteResource;

  @override
  State<SupportResourcesScreen> createState() => _SupportResourcesScreenState();
}

class _SupportResourcesScreenState extends State<SupportResourcesScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<SupportResource> _getFilteredResources() {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) {
      return widget.resources;
    }

    final matches = <SupportResource>[];
    for (final resource in widget.resources) {
      final titleMatches = resource.title.toLowerCase().contains(query);
      final categoryMatches = resource.category.toLowerCase().contains(query);
      final descriptionMatches =
          resource.description.toLowerCase().contains(query);
      if (titleMatches || categoryMatches || descriptionMatches) {
        matches.add(resource);
      }
    }
    return matches;
  }

  Future<void> _openAddResourceDialog() async {
    final result = await showDialog<_ResourceFormResult>(
      context: context,
      builder: (context) => const _ResourceFormDialog(),
    );

    if (!mounted || result == null || widget.saving) {
      return;
    }

    widget.onAddResource(
      title: result.title,
      category: result.category,
      description: result.description,
      published: result.published,
      link: result.link,
    );
  }

  Future<void> _openEditResourceDialog(SupportResource resource) async {
    final result = await showDialog<_ResourceFormResult>(
      context: context,
      builder: (context) => _ResourceFormDialog(existingResource: resource),
    );

    if (!mounted || result == null || widget.saving) {
      return;
    }

    widget.onUpdateResource(
      resource.copyWith(
        title: result.title,
        category: result.category,
        description: result.description,
        published: result.published,
        link: result.link,
      ),
    );
  }

  Future<void> _confirmDeleteResource(SupportResource resource) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AdminTheme.surfaceWhite,
          title: const Text(
            'Delete Support Resource',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AdminTheme.textPrimary,
            ),
          ),
          content: Text(
            'Are you sure you want to delete "${resource.title}"?',
            style: const TextStyle(
              fontSize: 14,
              color: AdminTheme.textSecondary,
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AdminTheme.statusDisabled,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (mounted && shouldDelete == true && !widget.saving) {
      widget.onDeleteResource(resource);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredResources = _getFilteredResources();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 16,
          spacing: 16,
          children: [
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Support Resources',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AdminTheme.textPrimary,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Add, update, and remove mental health resources for students.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AdminTheme.textSecondary,
                  ),
                ),
              ],
            ),
            ElevatedButton.icon(
              onPressed: widget.saving ? null : _openAddResourceDialog,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Resource'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AdminTheme.surfaceWhite,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AdminTheme.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 14,
                spacing: 16,
                children: [
                  const Text(
                    'All resources',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AdminTheme.textPrimary,
                    ),
                  ),
                  SizedBox(
                    width: 320,
                    child: TextField(
                      controller: _searchController,
                      onChanged: (value) {
                        setState(() {
                          _searchQuery = value;
                        });
                      },
                      decoration: InputDecoration(
                        hintText: 'Search by title or category',
                        suffixIcon: _searchQuery.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {
                                    _searchQuery = '';
                                  });
                                },
                                icon: const Icon(Icons.close, size: 18),
                                tooltip: 'Clear search',
                              ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (filteredResources.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text(
                      widget.resources.isEmpty
                          ? 'No support resources yet. Choose Add Resource to create a draft.'
                          : 'No matching resources. Try a different title or category, or clear the search.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AdminTheme.textSecondary,
                      ),
                    ),
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final tableMinWidth = constraints.maxWidth > 760
                        ? constraints.maxWidth
                        : 760.0;
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minWidth: tableMinWidth),
                        child: DataTable(
                          headingRowHeight: 44,
                          dataRowMinHeight: 74,
                          dataRowMaxHeight: 88,
                          headingRowColor: WidgetStateProperty.all(
                            AdminTheme.subtleSurface,
                          ),
                          dividerThickness: 0.7,
                          columns: const [
                            DataColumn(
                              label: Text(
                                'Title / Description',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AdminTheme.textSecondary,
                                ),
                              ),
                            ),
                            DataColumn(
                              label: Text(
                                'Category',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AdminTheme.textSecondary,
                                ),
                              ),
                            ),
                            DataColumn(
                              label: Text(
                                'Updated',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AdminTheme.textSecondary,
                                ),
                              ),
                            ),
                            DataColumn(
                              label: Text(
                                'Actions',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AdminTheme.textSecondary,
                                ),
                              ),
                            ),
                          ],
                          rows: [
                            for (final resource in filteredResources)
                              DataRow(
                                cells: [
                                  DataCell(
                                    SizedBox(
                                      width: 340,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            resource.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: AdminTheme.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${resource.published ? 'Published' : 'Draft'} • ${resource.description}',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AdminTheme.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AdminTheme.subtleSurface,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Text(
                                        resource.category,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AdminTheme.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      resource.updatedDateLabel,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AdminTheme.textSecondary,
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        TextButton(
                                          onPressed: widget.saving
                                              ? null
                                              : () => _openEditResourceDialog(
                                                  resource),
                                          child: const Text(
                                            'Edit',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: AdminTheme.primaryBlue,
                                            ),
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: widget.saving
                                              ? null
                                              : () => _confirmDeleteResource(
                                                  resource),
                                          child: const Text(
                                            'Delete',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: AdminTheme.statusDisabled,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ResourceFormResult {
  const _ResourceFormResult({
    required this.title,
    required this.category,
    required this.description,
    required this.published,
    required this.link,
  });

  final String title;
  final String category;
  final String description;
  final bool published;
  final String link;
}

class _ResourceFormDialog extends StatefulWidget {
  const _ResourceFormDialog({
    this.existingResource,
  });

  final SupportResource? existingResource;

  @override
  State<_ResourceFormDialog> createState() => _ResourceFormDialogState();
}

class _ResourceFormDialogState extends State<_ResourceFormDialog> {
  static const _maxTitleLength = 120;
  static const _maxDescriptionLength = 5000;
  static const _maxLinkLength = 2048;
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late String _selectedCategory;
  late bool _published = widget.existingResource?.published ?? false;
  late final _link = TextEditingController(text: widget.existingResource?.link);

  bool get _isEditing => widget.existingResource != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingResource;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _descriptionController =
        TextEditingController(text: existing?.description ?? '');

    if (existing != null &&
        AdminMockData.resourceCategories.contains(existing.category)) {
      _selectedCategory = existing.category;
    } else {
      _selectedCategory = AdminMockData.resourceCategories.first;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _link.dispose();
    super.dispose();
  }

  String? _validateTitle(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) {
      return 'Please enter a resource title.';
    }
    if (text.length < 3) {
      return 'Title must be at least 3 characters.';
    }
    if (text.length > _maxTitleLength) {
      return 'Use 120 characters or fewer for the title.';
    }
    return null;
  }

  String? _validateDescription(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) {
      return 'Please enter a resource description.';
    }
    if (text.length < 10) {
      return 'Description must be at least 10 characters.';
    }
    if (text.length > _maxDescriptionLength) {
      return 'Use 5,000 characters or fewer for the description.';
    }
    return null;
  }

  String? _validateLink(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    if (text.length > _maxLinkLength) {
      return 'Use 2,048 characters or fewer for the link.';
    }
    final uri = Uri.tryParse(text);
    // Match the HTTPS format accepted by the Firestore rules.
    final linkPattern = RegExp(r'^https://[^/@ ]+([/?#][^ ]*)?$');
    if (uri == null || uri.host.isEmpty || !linkPattern.hasMatch(text)) {
      return 'Enter an HTTPS link, such as https://example.com.';
    }
    return null;
  }

  void _handleSave() {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }

    Navigator.of(context).pop(
      _ResourceFormResult(
        title: _titleController.text.trim(),
        category: _selectedCategory,
        description: _descriptionController.text.trim(),
        published: _published,
        link: _link.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AdminTheme.surfaceWhite,
      title: Text(
        _isEditing ? 'Update Support Resource' : 'Add Support Resource',
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AdminTheme.textPrimary,
        ),
      ),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Title',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AdminTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _titleController,
                  maxLength: _maxTitleLength,
                  textInputAction: TextInputAction.next,
                  validator: _validateTitle,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Managing Exam Stress',
                    helperText: 'Use at least 3 characters.',
                    errorMaxLines: 2,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Category',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AdminTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _selectedCategory,
                  items: [
                    for (final category in AdminMockData.resourceCategories)
                      DropdownMenuItem<String>(
                        value: category,
                        child: Text(category),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _selectedCategory = value;
                      });
                    }
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _link,
                  maxLength: _maxLinkLength,
                  decoration: const InputDecoration(
                    labelText: 'HTTPS link (optional)',
                    errorMaxLines: 2,
                  ),
                  validator: _validateLink,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_published ? 'Published' : 'Draft'),
                  subtitle: Text(_published
                      ? 'Visible to students.'
                      : 'Visible to admins only.'),
                  value: _published,
                  onChanged: (value) => setState(() => _published = value),
                ),
                TextFormField(
                  controller: _descriptionController,
                  maxLength: _maxDescriptionLength,
                  maxLines: 4,
                  validator: _validateDescription,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText: 'Write helpful details or guidance for students',
                    helperText: 'Use at least 10 characters.',
                    errorMaxLines: 2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _handleSave,
          child: Text(_isEditing ? 'Save Changes' : 'Add Resource'),
        ),
      ],
    );
  }
}
